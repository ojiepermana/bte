"""Run two independent clients against private macOS files and one registry."""
from contextlib import closing
import json
import os
from pathlib import Path
import signal
import sqlite3
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def exercise(folder):
    binary = folder / "probe"
    subprocess.run(["swiftc", "-warnings-as-errors", *sorted((ROOT / "shared/macos").glob("*.swift")),
                    ROOT / "tests/macos/ReservationProbe.swift", "-o", binary], check=True, timeout=90)

    def run(*args, expected=0):
        env = dict(os.environ, CRASH_AFTER_COMMIT=str(int(expected == -signal.SIGKILL)))
        result = subprocess.run([binary, *args], cwd=folder, env=env, text=True,
                                capture_output=True, timeout=10)
        require(result.returncode == expected, (args, result.returncode, result.stdout, result.stderr))
        return result.stdout.strip()

    (folder / "shared").mkdir(mode=0o700)
    (folder / "tree").mkdir()
    source = folder / "tree/source"
    source.write_bytes(b"safe")
    os.link(source, folder / "alias")
    run("init")
    run("read", "a", "tree/source", expected=-signal.SIGKILL)
    run("read", "b", "tree/source")
    run("resume", "a")
    for name in ("tree/source", "tree", "alias"):
        run("write", "blocked", name, expected=2)
    run("release", "b")
    run("write", "blocked", "tree/source", expected=2)
    run("release", "a")
    run("write", "winner", "tree/source")
    run("release", "winner")
    print("AC-1 shared readers, SIGKILL, parent, hard link, release and retry")


    # AC-2. A failed receipt write rolls back all inserts.
    registry = folder / "shared/rights.sqlite"
    other = folder / "other"
    other.write_bytes(b"other")
    run("write", "a", "other", expected=2)
    run("read", "orphan", "tree/source")
    receipt = json.loads((folder / "orphan").read_text())
    for field, value in (("generation", 2), ("owner", json.loads((folder / "a").read_text())["owner"]),
                         ("rights", dict(list(receipt["rights"].items())[1:]))):
        (folder / "stale").write_text(json.dumps(dict(receipt, **{field: value})))
        run("release", "stale", expected=2)
    with closing(sqlite3.connect(registry)) as db:
        keys = list(db.execute("SELECT resource,owner,generation,access,format FROM marker"))
        require(len(keys) == len(receipt["rights"]) and all(len(k[0]) == 64 for k in keys),
                "unexpected marker data")
        # A marker unique to the source, never a common ancestor.
        run("read", "peer", "other")
        unique = db.execute("SELECT resource FROM marker WHERE owner=? EXCEPT "
                            "SELECT resource FROM marker WHERE owner!=?",
                            (receipt["owner"], receipt["owner"])).fetchone()
        run("release", "peer")
        db.execute("UPDATE marker SET format=2 WHERE resource=?", unique)
        db.commit()
        run("resume", "orphan", expected=2)
        run("release", "orphan", expected=2)
        run("write", "blocked", "tree/source", expected=2)
        run("write", "independent", "other")
        run("release", "independent")
        db.execute("UPDATE marker SET format=1")
        db.commit()
    run("write", "other-right", "other")
    run("release", "other-right")
    run("release", "orphan")
    writers = [subprocess.Popen([binary, "write", f"race{i}", "other"], cwd=folder,
                                stdout=subprocess.PIPE) for i in range(2)]
    codes = [child.wait(timeout=10) for child in writers]
    require(sorted(codes) == [0, 2], codes)
    run("release", f"race{codes.index(0)}")
    registry.rename(folder / "saved")
    run("write", "lost", "other", expected=2)
    (folder / "saved").rename(registry)
    print("AC-2 rollback, exact receipt, orphan, incompatible version, writer race, missing store")

    out = folder / "out"
    out.mkdir()
    (out / "CAFÉ.pdf").write_bytes(b"old")
    (out / "café (1).pdf").write_bytes(b"old")
    (folder / "part").write_bytes(b"safe")
    (folder / "second").write_bytes(b"safe")
    name = "cafe\u0301.pdf"
    # BUG-001: path components follow filesystem bytes, not graphemes.
    run("select", "bad-separator", "tree/source", "part", "out", "child/\u0301x", "keepBoth", expected=2)
    (out / "\u0301child").mkdir()
    run("read", "combining", "out/\u0301child")
    run("write", "blocked", "out", expected=2)
    run("release", "combining")
    # BUG-002: freeze before writing. Only the same partial may be filled.
    (folder / "empty").touch()
    run("select", "fill", "other", "empty", "out", "filled", "keepBoth", expected=-signal.SIGKILL)
    partial = folder / "empty"
    original = partial.stat().st_ino
    partial.write_bytes(b"OTHER")
    require(partial.stat().st_size == other.stat().st_size, "same size fixture")
    run("publish", "fill", "safe", expected=2)
    require(partial.stat().st_ino == original and partial.read_bytes() == b"OTHER"
            and not (out / "filled").exists() and not (folder / "fill.intent").exists(),
            "wrong contents must stop before intent")
    partial.write_bytes(other.read_bytes())
    run("publish", "fill", "safe")
    require((out / "filled").read_bytes() == other.read_bytes()
            and (out / "filled").stat().st_ino == original, "filled after restart")
    (folder / "swap").touch()
    run("select", "swap.job", "other", "swap", "out", "swapped", "keepBoth")
    (folder / "swap").rename(folder / "previous")
    (folder / "swap").write_bytes(other.read_bytes())
    run("publish", "swap.job", "safe", expected=2)
    require(not (out / "swapped").exists(), "partial identity changed")
    # BUG-003: both objects must permit a read, even through another name.
    os.link(out / "CAFÉ.pdf", folder / "target-link")
    for i, locked in enumerate(("alias", "target-link")):
        run("write", f"exclusive{i}", locked)
        require(run("select", "unused", "tree/source", "part", "out", "CAFÉ.pdf", "compare")
                == "hold", locked)
        run("release", f"exclusive{i}")
    for policy, answer in (("ask", "ask"), ("skip", "skip"), ("compare", "different"),
                           ("replace", "hold")):
        require(run("select", "unused", "tree/source", "part", "out", "CAFÉ.pdf", policy)
                == answer and not (folder / "unused").exists(), policy)
    run("select", "frozen", "tree/source", "part", "out", name, "keepBoth", expected=-signal.SIGKILL)
    chosen = json.loads((folder / "frozen").read_text())["name"]
    require(chosen == "cafe\u0301 (2).pdf", chosen)
    require(run("select", "next", "tree/source", "second", "out", name, "keepBoth")
            == "cafe\u0301 (3).pdf", "reserved candidate")
    run("write", "blocked", "part", expected=2)
    run("write", "blocked", "out", expected=2)
    (out / "café (1).pdf").unlink()
    run("publish", "frozen", "unsafe", expected=2)
    require(not (out / chosen).exists(), "unsafe publication")
    run("publish", "frozen", "safe")
    require((out / chosen).read_bytes() == b"safe" and (out / "CAFÉ.pdf").read_bytes() == b"old",
            "lost frozen name or original")
    print("AC-3 policies, case, Unicode, reserved slots and frozen suffix after SIGKILL")

    (folder / "tree/child").mkdir()
    os.link(source, out / "same")
    os.symlink("loop", out / "loop")
    os.symlink("out", folder / "shortcut")
    for src, dest, leaf in (("tree/source", "out", "same"), ("tree/source", "out", "loop"),
                            ("tree/source", "shortcut", "x"), ("tree/source", "../out", "x"),
                            ("tree/source", "out", "../x"), ("tree", "tree/child", "x")):
        run("select", "bad", src, "second", dest, leaf, "keepBoth", expected=2)
    for mode in ("race", "taken", "changed", "parent"):
        (folder / mode).write_bytes(b"other")
        run("select", mode + ".job", "other", mode, "out", mode, "keepBoth")
        if mode == "taken":
            (out / mode).write_bytes(b"rival")
        if mode == "changed":
            other.write_bytes(b"OTHER")
        if mode == "parent":
            out.rename(folder / "old")
            out.mkdir()
        run("publish", mode + ".job", mode, expected=2)
        require((folder / mode).read_bytes() == b"other", mode)
        if mode in ("race", "taken"):
            require((out / mode).read_bytes() == b"rival", mode)
            if mode == "race":
                (out / mode).unlink()
                run("publish", mode + ".job", "safe", expected=2)
        else:
            require(not (out / mode).exists(), mode)
            other.write_bytes(b"other")
    print("AC-4 alias, cycle, escape, subtree, revision, parent, stolen slot, atomic race and intent")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        exercise(Path(directory).resolve())
