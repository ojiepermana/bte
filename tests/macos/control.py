"""Replay committed control operations through the Blood consumer."""
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo
import secrets
import os
import signal
import sys
from contextlib import closing
from pathlib import Path
import sqlite3
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def transact(folder, *event):
    with closing(sqlite3.connect(folder / "queue.db")) as db, db:
        db.execute("PRAGMA journal_mode=WAL")
        db.execute("PRAGMA synchronous=FULL")
        db.execute("BEGIN IMMEDIATE")
        db.execute("CREATE TABLE IF NOT EXISTS log(seq INTEGER PRIMARY KEY, payload TEXT NOT NULL)")
        rows = [row[0] for row in db.execute("SELECT payload FROM log ORDER BY seq")]
        if event:
            rows.append(" ".join(map(str, event)))
        result = subprocess.run([folder / "probe", "control"], input=" ".join(rows),
                                check=True, text=True, capture_output=True, timeout=10)
        fields = result.stdout.split()
        if event and fields[0] == "1":
            db.execute("INSERT INTO log(payload) VALUES(?)", (rows[-1],))
        return fields


def exercise(folder):
    pause = (2, 1, 90, 1, 0)
    assert transact(folder, *pause)[:3] == ["1", "2", "true"]
    assert transact(folder, *pause)[:3] == ["2", "2", "true"]
    assert transact(folder, 3, 2, 90, 1, 0)[0] == "3"
    assert transact(folder, 3, 2, 91, 0, 0)[0] == "4"
    assert transact(folder, 3, 1, 91, 1, 0)[:3] == ["5", "2", "true"]
    print("PASS replay, conflicting ID, denied, stale, paused after reopen")


def publication(folder, outcome):
    source, part, other, final = [folder / name for name in ("source", "part", "other", "final")]
    source.write_bytes(os.urandom(4))
    part.write_bytes(source.read_bytes())
    identity = part.stat().st_ino
    other.write_bytes(b"keep")
    for op in [(1, 1, 1, 1, 0), (10, 2, 100, 1, 100), (11, 3, 101, 9, 0), (12, 4, 102, 19, 0)]:
        assert transact(folder, *op)[0] == "1"
    if outcome in ("late_cancel", "requeue"):
        assert transact(folder, 14, 5, 103, 19, 0)[0] == "1"
        if outcome == "late_cancel":
            assert transact(folder, 4, 6, 2, 1, 0)[5:7] == ["true", "false"]
        else:
            assert transact(folder, 10, 6, 104, 1, 100)[0] == "1"
            assert transact(folder, 12, 7, 105, 19, 0)[0] == "6"
            assert transact(folder, 12, 7, 105, 20, 0)[0] == "1"
        print("PASS definitive absence before", outcome)
        return
    if outcome == "published":
        part.rename(final)
    elif outcome == "conflict":
        final.write_bytes(b"else")
    killed = subprocess.run([sys.executable, __file__, "cancel", folder], timeout=15)
    assert killed.returncode == -signal.SIGKILL
    assert transact(folder)[1:7] == ["6", "false", "true", "true", "false", "false"]
    assert transact(folder, 3, 6, 3, 1, 0)[0] == "6"
    assert transact(folder, 5, 6, 4, 1, 0)[0] == "6"
    assert transact(folder, 18, 6, 103, 2, 0)[0] == "1"
    if final.exists() and final.stat().st_ino == identity and final.read_bytes() == source.read_bytes():
        result = transact(folder, 15, 7, 104, 19, identity)
        assert result[5:8] == ["false", "false", str(identity)]
    elif not final.exists() and part.stat().st_ino == identity:
        result = transact(folder, 14, 7, 104, 19, 0)
        assert result[5:7] == ["true", "false"]
        part.unlink()
    else:
        result = transact(folder, 13, 7, 104, 19, 0)
        assert result[5:7] == ["false", "false"]
        assert part.exists() and final.read_bytes() == b"else"
    assert result[0] == "1" and result[3:5] == ["true", "true"]
    assert transact(folder) == result
    assert source.exists() and other.read_bytes() == b"keep"
    assert final.exists() == (outcome != "absent")
    assert part.exists() == (outcome == "conflict")
    print("PASS SIGKILL during publication", outcome, "keep source, foreign part intact")


def schedule(folder):
    zone = ZoneInfo("Asia/Jakarta")
    start = datetime(2026, 12, 24, 23, 0, tzinfo=zone)
    old = int(start.timestamp() * 1000)
    new = int((start + timedelta(hours=72)).timestamp() * 1000)
    assert transact(folder, 1, 1, 10, 1, 0)[0] == "1"
    assert transact(folder, 2, 2, 11, 1, 0)[0] == "1"
    assert transact(folder, 10, 3, new, 4, new)[0] == "6"
    assert transact(folder, 3, 3, 12, 1, 0)[0] == "1"
    assert transact(folder, 10, 4, new, 1, old)[0] == "6"
    now = new + 3600000
    with ThreadPoolExecutor(2) as pool:
        replies = list(pool.map(lambda _: transact(folder, 10, 4, now, 4, new)[0], range(2)))
    assert sorted(replies) == ["1", "6"]
    assert transact(folder)[8] == "4"
    jitter = secrets.randbelow(1000)
    assert transact(folder, 17, 5, now, jitter, now + 3000)[10] == str(now + 3000)
    assert transact(folder, 10, 6, now + 2999, 4, new)[0] == "6"
    assert transact(folder, 10, 6, now + 3000, 4, new)[9] == "1"
    assert transact(folder, 16, 7, new + 7200000, 0, 0)[0] == "1"
    assert transact(folder, 10, 8, new + 7200000, 4, new)[0] == "6"
    print("PASS 72h offline, Jakarta midnight, pause, one of two writers, retry floor, close")


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("assertions required")
    if sys.argv[1:2] == ["cancel"]:
        assert transact(Path(sys.argv[2]), 4, 5, 2, 1, 0)[0] == "1"
        os.kill(os.getpid(), signal.SIGKILL)
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        subprocess.run(["blood", "build", "probe.main", "-o", root / "probe"],
                       cwd=ROOT, check=True, timeout=180)
        exercise(root)
        traffic = subprocess.check_output([root / "probe", "traffic"], text=True, timeout=10)
        assert traffic.split() == ["2", "1", "2", "80", "10", "40"]
        print("PASS first, fourth, slots, stage in, read back, stage out", traffic.strip())
        for case in ("published", "absent", "conflict", "late_cancel", "requeue", "overflow", "takeover", "schedule"):
            folder = root / case
            folder.mkdir()
            (folder / "probe").symlink_to(root / "probe")
            if case == "takeover":
                assert transact(folder, 1, 1, 1, 1, 0)[0] == "1"
                assert transact(folder, 10, 2, 100, 1, 100)[0] == "1"
                assert transact(folder, 11, 3, 101, 9, 0)[0] == "1"
                assert transact(folder, 2, 4, 2, 1, 0)[0] == "1"
                assert transact(folder, 18, 5, 103, 1, 0)[0] == "6"
                assert transact(folder, 18, 5, 103, 2, 0)[:3] == ["1", "6", "true"]
                later = 100 + 72 * 3600000
                assert transact(folder, 10, 6, later, 4, later)[0] == "6"
                assert transact(folder, 3, 6, 3, 1, 0)[0] == "1"
                assert transact(folder, 10, 7, later, 4, later)[0] == "1"
                assert transact(folder, 12, 8, later + 1, 19, 0)[0] == "1"
                print("PASS active takeover, paused, retained checkpoint, next window")
            elif case == "overflow":
                assert transact(folder, 1, 1, 1, 1, 0)[0] == "1"
                assert transact(folder, 10, 2, 100, 1, 100)[0] == "1"
                assert transact(folder, 17, 3, 2**64 - 100, 0, 0)[:2] == ["1", "4"]
                assert transact(folder, 11, 4, 101, 9, 0)[0] == "6"
                print("PASS overflow blocks further work")
            elif case == "schedule":
                schedule(folder)
            else:
                publication(folder, case)
