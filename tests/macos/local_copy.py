"""Exercise the local adapter across independent macOS processes."""
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import signal
import sqlite3
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
MIB = 1 << 20


def require(value, detail):
    if not value:
        raise AssertionError(detail)


def exercise(root):
    binary = root / "probe"
    subprocess.run(["blood", "build", "probe.main", "-o", root / "policy"],
                   cwd=ROOT, check=True, timeout=180)
    subprocess.run(["swiftc", "-warnings-as-errors", *sorted((ROOT / "shared/macos").glob("*.swift")),
                    ROOT / "tests/macos/CopyProbe.swift", "-o", binary], check=True, timeout=90)
    for name in ("shared", "input", "output"):
        (root / name).mkdir(mode=0o700)

    def run(command, job, *names, code=0, stop="", space="", step=""):
        result = subprocess.run([binary, command, job, *names], cwd=root, capture_output=True,
                                text=True, timeout=30, env=dict(os.environ, STOP_AT=stop, SPACE=space, CLOCK_STEP=step))
        expected = -signal.SIGKILL if stop else code
        require(result.returncode == expected, (command, job, result.returncode, result.stderr))
        return result.stdout.strip()

    def start(job, data=b"sample", target=None):
        (root / job).mkdir(mode=0o700)
        source = root / "input" / job
        source.write_bytes(data)
        run("start", job, job, target or job)
        return source, root / job / "partial", root / "output" / (target or job)

    def record(job):
        return json.loads((root / job / "copy.json").read_text())

    run("init", "registry")
    for job, data in [("empty", b""), ("small", b"hello\x00")]:
        source, part, target = start(job, data)
        require(job in run("list", job).splitlines(), "listing")
        weak = json.loads(run("resume", job))
        require(weak["result"] == "unverified" and weak["method"] == "size"
                and "observed" not in weak, "no consent")
        stat = target.stat()
        proof = json.loads(run("verify", job))
        datetime.strptime(proof["utc"], "%Y-%m-%dT%H:%M:%SZ")
        require(proof["method"] == "readBack" and proof["algorithm"] == "SHA256"
                and proof["bytes"] == len(data) and proof["result"] == "verified"
                and proof["expected"] == proof["observed"] == hashlib.sha256(data).hexdigest()
                and proof["version"] == weak["version"] and proof["version"]["revision"]
                and proof["version"]["path"] == str(target.resolve())
                and target.stat().st_ino == stat.st_ino and target.stat().st_mtime_ns == stat.st_mtime_ns
                and source.read_bytes() == target.read_bytes() == data, "proof or retransmission")
    print("AC-1/3/4 list, empty, binary, consent, stable version and independent SHA256")

    # Measure only the worker. Keep the Python fixture and compiler out of RSS.
    job = "large"
    source, target = root / "input/large", root / "output/large"
    (root / job).mkdir(mode=0o700)
    size = (1 << 32) + 3 if os.environ.get("BTE_LARGE") == "1" else 128 * MIB
    with source.open("wb") as stream:
        stream.seek(size - 3)
        stream.write(b"end")
    run("start", job, job, job)
    timed = subprocess.run(["/usr/bin/time", "-l", binary, "verify", job], cwd=root, text=True,
                           capture_output=True, check=True, timeout=180)
    rss = next(int(line.split()[0]) for line in timed.stderr.splitlines()
               if "maximum resident set size" in line)
    require(rss < 96 * MIB and json.loads(timed.stdout)["bytes"] == size, ("RSS", rss))
    subprocess.run(["cmp", source, target], check=True, timeout=180)
    print("AC-1 cmp", size, "bytes, peak RSS", rss)

    payload = os.urandom(17 * MIB + 13)
    for stage, stop, step, expected in [
            ("written", "written", "", 0), ("flushed", "flushed", "", 0),
            ("checkpoint", "checkpoint", "0", 16 * MIB),
            ("timer", "checkpoint", "0.5", 4 * MIB)]:

        source, part, target = start(stage, payload)
        run("verify", stage, stop=stop, step=step)
        saved = record(stage)
        end = saved["end"]
        require(end == expected, (stage, end, expected))
        require(saved["prefix"] == hashlib.sha256(payload[:end]).hexdigest(), "prefix")
        with part.open("ab") as stream:
            stream.write(b"tentative")
        run("verify", stage, space=str(len(payload) - end - 1), code=2)
        require(part.stat().st_size == end and not target.exists(), "space hold")
        run("verify", stage, space=str(len(payload) - end))
        require(source.read_bytes() == target.read_bytes() == payload, stage)
        print("AC-2", stage, "resumed at", end, "of", len(payload))

    for job in ("short", "corrupt", "replace", "revision", "link", "lost"):
        source, part, target = start(job, payload)
        run("verify", job, stop="checkpoint")
        if job == "short":
            part.write_bytes(b"")
        elif job == "corrupt":
            with part.open("r+b") as stream:
                stream.write(bytes([payload[0] ^ 1]))
        elif job == "replace":
            replacement = root / "replacement"
            replacement.write_bytes(part.read_bytes())
            replacement.replace(part)
        elif job == "revision":
            source.write_bytes(b"X" + payload[1:])
        elif job == "link":
            os.link(part, root / "alias")
        else:
            db = sqlite3.connect(root / "shared/rights.sqlite")
            with db:
                db.execute("DELETE FROM marker WHERE owner=?", (record(job)["plan"]["claim"]["owner"],))
            db.close()
        before = part.read_bytes()
        run("verify", job, code=2)
        require(not target.exists() and part.read_bytes() == before and source.exists(), job)
    print("AC-2 held short, corrupt, replaced, revised, linked and unreserved jobs")

    source, part, target = start("intent")
    run("verify", "intent", stop="intent")
    run("verify", "intent", code=2)
    require(record("intent")["intent"] and part.exists() and not target.exists(), "intent replay")
    source, part, target = start("conflict")
    target.write_bytes(b"other")
    run("verify", "conflict", code=2)
    require(target.read_bytes() == b"other" and part.exists(), "slot overwritten")
    source, part, target = start("adopt", target="conflict")
    run("verify", "adopt", stop="renamed")
    final = root / "output/conflict (1)"
    inode = final.stat().st_ino
    run("resume", "adopt", code=2)
    first = json.loads(run("verify", "adopt"))
    require(first == json.loads(run("verify", "adopt")) == record("adopt")["evidence"]
            and first["result"] == "verified" and final.stat().st_ino == inode
            and not part.exists() and not (root / "output/conflict (2)").exists(), "duplicate")
    print("AC-2 frozen name, occupied slot, intent held, rename adopted once")

    for job in ("mismatch", "foreign", "changed"):
        source, part, target = start(job)
        if job == "changed":
            run("resume", job)
        else:
            run("verify", job, stop="renamed")
        if job == "foreign":
            replacement = root / "other"
            replacement.write_bytes(source.read_bytes())
            replacement.replace(target)
        else:
            target.write_bytes(b"samplE")
        for _ in range(2):
            run("verify", job, code=3 if job == "mismatch" else 2)
        if job == "mismatch":
            proof = record(job)["evidence"]
            require(proof["result"] == "isolated" and proof["observed"] != proof["expected"],
                    "mismatch not isolated")
        require(source.read_bytes() == b"sample" and target.exists(), "unexpected cleanup")
    print("AC-3/4 one byte isolated, foreign object and changed version held, source intact")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as folder:
        exercise(Path(folder).resolve())
