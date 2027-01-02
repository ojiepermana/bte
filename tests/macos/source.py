"""Private APFS acceptance and recovery for BTE-016. Run from the repository root."""
import json
import os
from pathlib import Path
import shutil
import signal
import sqlite3
import subprocess
import tempfile
import uuid

ROOT = Path(__file__).resolve().parents[2]


def build(directory):
    native = ROOT / "shared/macos"
    subprocess.run(["blood", "build", "probe.main", "-o", directory / "policy"], check=True)
    subprocess.run(["swiftc", "-warnings-as-errors", "-D", "BTE_LOCAL_QUALIFICATION",
                    native / "LocalPath.swift", native / "Reservations.swift", native / "SourceCleanup.swift",
                    ROOT / "tests/macos/SourceProbe.swift", "-o", directory / "cleanup"], check=True)


def plan(number=1, mode=2, duration=0, routes=None):
    return dict(id=number, mode=mode, duration=duration, released=False,
                routes=[dict(id=i, versioned=v, verified=0, veto=False)
                        for i, v in (routes or [(number, False)])])


class Fixture:
    def __init__(self, directory):
        self.root = Path(tempfile.mkdtemp(dir=directory)).resolve()
        (self.root / "shared").mkdir(mode=0o700)
        self.source = self.root / "source"
        self.source.write_bytes(os.urandom(65537))
        self.target = self.root / "target1"
        self.binary = directory / "cleanup"

    def launch(self, *args, **flags):
        return subprocess.Popen([self.binary, *map(str, args)], cwd=self.root, env=flags,
                                text=True, stdout=subprocess.PIPE, stdin=subprocess.PIPE)

    def run(self, *args, code=0, **flags):
        child = self.launch(*args, **flags)
        try:
            output = child.communicate(timeout=30)[0].strip()
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()
            raise
        assert child.returncode == code, (args, output, child.returncode)
        return output

    def ready(self, plans=None):
        self.run("init", json.dumps(plans or [plan()]))
        shutil.copyfile(self.source, self.target)
        assert self.run("record", 1, 10) == "2 open"


def exercise(directory):
    f = Fixture(directory)
    f.ready()
    backup = f.root / "backup"
    shutil.copyfile(f.root / "private.sqlite", backup)
    children = [f.launch("clean", 2, 10) for _ in range(2)]
    for child in children:
        assert child.communicate(timeout=15)[0].strip() == "3 deleted delete 1 1 10"
        assert child.returncode == 0
    assert not f.source.exists() and (f.root / "effect").exists()
    with sqlite3.connect(f.root / "private.sqlite") as db:
        assert [json.loads(r[0])["state"] for r in db.execute("SELECT entry FROM history ORDER BY rowid")] == [
            "open", "open", "intent", "deleted"]
    db.close()
    f.source.write_bytes(b"replacement")
    shutil.copyfile(backup, f.root / "private.sqlite")
    f.run("clean", 2, 10, code=2)
    assert f.source.read_bytes() == b"replacement"
    print("AC5 two processes, single intent and unlink, restored backup held", flush=True)

    for action in ("keep", "pause", "cancel", "veto"):
        f = Fixture(directory)
        f.ready([plan(mode=3, duration=100)])
        journal = f.root / "private.sqlite"
        backup = f.root / "backup"
        shutil.copyfile(journal, backup)
        f.run(action, 1 if action == "veto" else 2, 20)
        shutil.copyfile(backup, journal)
        assert f.run("status", code=2) == "held reconcile"
        assert f.run("clean", 2, 110, code=2) == "held reconcile"
        assert f.source.read_bytes() == f.target.read_bytes()
        assert not (f.root / "effect").exists()
    print("AC5 stale private journal after keep, pause, cancel or veto held", flush=True)

    f = Fixture(directory)
    f.ready([plan(mode=1), plan(2, 3, 17)])
    shutil.copyfile(f.source, f.root / "target2")
    f.run("record", 2, 12)
    assert f.run("clean", 3, 30) == "4 open keep 2 2 29"
    token = str(uuid.uuid4())
    assert f.run("release", 4, 20, COMMAND=token) == "5 open keep 2 2 29"
    assert f.run("release", 4, 20, COMMAND=token) == "5 open keep 2 2 29"
    f.run("clean", 4, 30, COMMAND=token, code=2)
    assert f.run("clean", 5, 28) == "6 open wait 2 2 29"
    f.run("keep", 6, 28)
    assert "kept" in f.run("clean", 7, 30) and f.source.exists()
    f = Fixture(directory)
    f.run("init", json.dumps([plan()]), FOREIGN="1", code=2)
    print("AC1/3 copy release, replay, retention cancelled, uncontrolled move held", flush=True)

    f = Fixture(directory)
    f.ready([plan(mode=3, duration=100)])
    commands = [f.launch(action, 2, 110) for action in ("clean", "keep")]
    states = [child.communicate(timeout=20)[0].split()[1] for child in commands]
    assert all(child.returncode == 0 for child in commands)
    assert states[0] == states[1] and states[0] in ("kept", "deleted")
    assert f.source.exists() == (states[0] == "kept")
    print("AC3 simultaneous cancellation and expiry serialize")

    for scenario in ("reader", "replace", "missing", "changed", "deny", "control", "late"):
        f = Fixture(directory)
        f.ready()
        if scenario == "reader":
            f.run("reader")
        if scenario == "replace":
            f.source.unlink()
            shutil.copyfile(f.target, f.source)
        if scenario == "missing":
            f.target.unlink()
        if scenario == "changed":
            f.target.write_bytes(bytes(65537))
        flags = {"deny": dict(DENY="1"), "control": dict(FOREIGN="1"), "late": dict(CHANGE="1")}
        before = f.source.read_bytes()
        out = f.run("clean", 2, 10, code=0 if scenario in ("missing", "changed", "control") else 2,
                    **flags.get(scenario, {}))
        assert "held" in out or "hold" in out
        assert f.source.read_bytes() == before
    print("AC4 reader, replacement, missing or changed target, revoked permission, lost control, late change held")

    for point in ("before", "failed", "after"):
        for action in ("cancel", "keep", "pause"):
            f = Fixture(directory)
            f.ready([plan(mode=3, duration=100)])
            if point == "failed":
                f.run("clean", 2, 110, code=2, FAIL="1")
                assert "failed" in f.run("status")
            else:
                f.run("clean", 2, 110, code=-signal.SIGKILL, CRASH=point)
                assert "intent" in f.run("status")
            journal = f.root / "private.sqlite"
            backup = f.root / "backup"
            shutil.copyfile(journal, backup)
            state = "uncertain" if point == "after" else ("kept" if action == "keep" else "open")
            assert f.run(action, 3, 111).split()[:2] == ["4", state]
            assert f.run("retry", 3, 112).split()[:2] == ["4", state]
            if point == "after":
                assert not f.source.exists() and f.target.exists()
                continue
            assert f.run("status") == "4 " + state
            expected = "4 kept" if action == "keep" else "5 open keep 1 1 110"
            assert f.run("clean", 4, 112) == expected
            assert f.source.read_bytes() == f.target.read_bytes()
            assert not (f.root / "effect").exists()
            shutil.copyfile(backup, journal)
            assert f.run("retry", 3, 112, code=2) == "held reconcile"
            assert f.source.read_bytes() == f.target.read_bytes()
    print("AC3/5 cancel, keep and pause after crash or failure, stale retry held, missing receipt uncertain", flush=True)

    f = Fixture(directory)
    f.ready()
    f.run("clean", 2, 10, code=-signal.SIGKILL, CRASH="before")
    f.source.unlink()
    shutil.copyfile(f.target, f.source)
    replacement = f.source.stat().st_ino
    f.run("cancel", 3, 11, code=2)
    f.run("retry", 3, 12, code=2)
    assert f.source.stat().st_ino == replacement and f.source.read_bytes() == f.target.read_bytes()
    print("AC4 replacement with matching bytes held during recovery")

    for point in ("before", "after", "failed"):
        f = Fixture(directory)
        f.ready()
        if point == "failed":
            f.run("clean", 2, 10, code=2, FAIL="1")
            assert "failed" in f.run("status")
        else:
            f.run("clean", 2, 10, code=-signal.SIGKILL, CRASH=point)
            assert "intent" in f.run("status")
        result = f.run("retry", 3, 11)
        assert ("uncertain" if point == "after" else "deleted") in result
        assert not f.source.exists() and f.target.exists()
    print("AC5 SIGKILL before and after unlink, absent without receipt uncertain, cleanup retry only")


if __name__ == "__main__":
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp).resolve()
        build(base)
        exercise(base)
