"""Exercise BTE ownership across independent sender and agent processes."""
from concurrent.futures import ProcessPoolExecutor
from contextlib import closing, contextmanager
import multiprocessing
import os
from pathlib import Path
import sqlite3
import subprocess
import tempfile

JOB = (42, 9, 7)  # request, revision, assigned agent
STATES = ("ready", "local", "sent", "uncertain", "accepted", "finished")
LOCAL, SEND, LOST, ACCEPT, FINISH, CONFIRM = range(1, 7)


@contextmanager
def writer(path):
    with closing(sqlite3.connect(path, timeout=15)) as db, db:
        db.execute("PRAGMA journal_mode=WAL")
        db.execute("PRAGMA synchronous=FULL")
        db.execute("BEGIN IMMEDIATE")
        yield db


def setup(root):
    for name in ("sender", "agent"):
        with writer(root / name) as db:
            db.execute("""CREATE TABLE jobs(id INTEGER PRIMARY KEY, revision INTEGER NOT NULL,
                        agent INTEGER NOT NULL, state TEXT NOT NULL)""")
            if name == "agent":
                db.execute("CREATE TABLE results(job INTEGER, destination INTEGER, data BLOB,"
                           "PRIMARY KEY(job, destination))")
                db.execute("CREATE TABLE source(revision INTEGER PRIMARY KEY, data BLOB)")
                db.execute("INSERT INTO source VALUES(9, ?)", (b"ABCD",))
            else:
                db.execute("INSERT INTO jobs VALUES(?,?,?,'ready')", JOB)


def lookup(path, job=JOB):
    with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)) as db:
        return current(db, job)


def receipt(root, job=JOB):
    state = lookup(root / "agent", job)
    if state in ("accepted", "finished"):
        return (job, state)
    return None


def current(db, job):
    row = db.execute("SELECT * FROM jobs WHERE id=?", (job[0],)).fetchone()
    if row and row[:3] != job:
        return "conflict"
    return row[3] if row else None


def decide(root, job, state, version, op, actor, expected, access):
    fields = (*job, STATES.index(state), version, op, actor, expected, int(access))
    return subprocess.run([root / "probe", "executor"], input=" ".join(map(str, fields)),
                          check=True, capture_output=True, text=True, timeout=10).stdout.strip()


def sender(root, op, job=JOB, actor=7, proof=None):
    with writer(root / "sender") as db:
        state = current(db, job)
        if state not in STATES:
            return "denied"
        if proof is not None and proof[0] != job:
            return "denied"
        version = 0 if proof is None else {"accepted": 1, "finished": 2}[proof[1]]
        answer = decide(root, job, state, version, op, actor, 0, True)
        if answer != "denied" and op in (LOCAL, SEND, LOST, CONFIRM):
            db.execute("UPDATE jobs SET state=? WHERE id=?", (answer, job[0]))
            return answer
        return "denied"


def deliver(root, job=JOB, actor=7, access=True, crash=None):
    # Only a committed outbound message can reach this agent.
    if lookup(root / "sender", job) not in ("sent", "uncertain"):
        return "denied"
    return agent(root, ACCEPT, job, actor, 0, access, crash)


def agent(root, op, job=JOB, actor=7, expected=1, access=True, crash=None):
    with writer(root / "agent") as db:
        state = current(db, job)
        if state == "conflict" or op not in (ACCEPT, FINISH):
            return "denied"
        version = {None: 0, "accepted": 1, "finished": 2}[state]
        source = db.execute("SELECT data FROM source WHERE revision=?", (job[1],)).fetchone()
        answer = decide(root, job, "sent", version, op, actor, expected, access and bool(source))
        if answer == "denied":
            return answer
        if op == ACCEPT and not state:
            db.execute("INSERT INTO jobs VALUES(?,?,?,?)", (*job, answer))
        if op == FINISH:
            # The frozen probe fixture has two destinations on the same store.
            for target in (2, 3):
                db.execute("INSERT INTO results VALUES(?,?,?)", (job[0], target, source[0]))
            db.execute("UPDATE jobs SET state=? WHERE id=?", (answer, job[0]))
        if crash == "before":
            os._exit(71)
    if crash == "after":
        os._exit(72)
    return answer


def crash_at(root, function, code, **kwargs):
    process = multiprocessing.Process(target=function, args=(root,), kwargs=kwargs)
    process.start()
    process.join(20)
    assert process.exitcode == code, process.exitcode


def race(root, function, first, second):
    with ProcessPoolExecutor(max_workers=2) as pool:
        pending = [pool.submit(function, root, op) for op in (first, second)]
        return sorted(task.result(timeout=30) for task in pending)


def exercise(root):
    assert sender(root, SEND) == "sent"
    assert sender(root, LOCAL) == "denied"
    assert deliver(root, actor=8) == deliver(root, access=False) == "denied"
    crash_at(root, deliver, 71, crash="before")
    assert lookup(root / "agent") is None
    assert sender(root, LOST) == "uncertain"
    assert sender(root, CONFIRM, proof=receipt(root)) == sender(root, LOCAL) == "denied"
    assert lookup(root / "sender") == "uncertain"
    assert sender(root, SEND) == "sent"
    crash_at(root, deliver, 72, crash="after")
    assert sender(root, LOST) == "uncertain"
    # Prove the first commit survived before a retry could recreate it.
    proof = receipt(root)
    assert proof == (JOB, "accepted")
    assert deliver(root) == "accepted"
    assert receipt(root) == proof
    assert sender(root, CONFIRM, proof=((43, 9, 7), "accepted")) == "denied"
    assert sender(root, CONFIRM, actor=8, proof=proof) == "denied"
    assert sender(root, CONFIRM, proof=proof) == "accepted"
    assert sender(root, LOST) == sender(root, LOCAL) == "denied"
    assert lookup(root / "sender") == "accepted"
    print("PASS AC2 lost reply, rollback, committed lookup, sticky ownership")
    for conflict in ((42, 10, 7), (42, 9, 8)):
        assert sender(root, SEND, conflict) == agent(root, ACCEPT, conflict) == "denied"
    assert agent(root, FINISH, actor=8) == agent(root, FINISH, expected=0) == "denied"
    assert agent(root, FINISH, access=False) == "denied"
    print("PASS AC3 immutable request, agent, access, version")
    # No sender process or database available while the agent publishes.
    (root / "sender").rename(root / "offline")
    crash_at(root, agent, 71, op=FINISH, crash="before")
    assert lookup(root / "agent") == "accepted"
    assert race(root, agent, FINISH, FINISH) == ["denied", "finished"]
    assert agent(root, ACCEPT) == "finished"
    assert agent(root, FINISH) == "denied"
    (root / "offline").rename(root / "sender")
    assert sender(root, CONFIRM, proof=receipt(root)) == "finished"
    assert sender(root, CONFIRM, proof=proof) == "finished"
    assert sender(root, LOCAL) == "denied"
    with closing(sqlite3.connect(root / "agent")) as db:
        assert db.execute("SELECT count(*) FROM jobs").fetchone() == (1,)
        assert db.execute("SELECT * FROM results ORDER BY destination").fetchall() == [
            (42, 2, b"ABCD"), (42, 3, b"ABCD")]
        assert db.execute("SELECT data FROM source").fetchone() == (b"ABCD",)
    print("PASS AC4 offline sender, atomic retry, one result per target, restored history")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run executor.py without Python optimization")
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        subprocess.run(["blood", "build", "probe.main", "-o", root / "probe"],
                       check=True, timeout=180)
        setup(root)
        exercise(root)
        for name in ("race", "local"):
            case = root / name
            case.mkdir()
            (case / "probe").symlink_to(root / "probe")
            setup(case)
            if name == "race":
                assert race(case, sender, LOCAL, SEND) in (["denied", "local"], ["denied", "sent"])
            else:
                assert sender(case, LOCAL) == "local"
                assert sender(case, SEND) == deliver(case) == "denied"
            assert sender(case, LOCAL) == "denied"
            assert lookup(case / "agent") is None
        print("PASS AC1 exclusive routing after restart")
