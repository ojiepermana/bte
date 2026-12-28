"""SQLite contract fixture for probe.main -- journal. All references are synthetic."""
from contextlib import closing
from pathlib import Path
import os
import signal
import sqlite3
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PLAN = (42, 2, 9, 100)
ACQUIRE, DURABLE, PUBLISH, VERIFY, NETWORK = range(1, 6)


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def create(db):
    db.executescript("""
        PRAGMA journal_mode=WAL;
        PRAGMA user_version=1;
        CREATE TABLE plan(id PRIMARY KEY, grp, revision, size, keep_source, hidden);
        CREATE TABLE job(plan REFERENCES plan, dest, temp, session, PRIMARY KEY(plan,dest));
        CREATE TABLE event(plan, dest, seq, owner, utc, op, a, b, c,
            PRIMARY KEY(plan,dest,seq), FOREIGN KEY(plan,dest) REFERENCES job);
    """)


def begin(db):
    db.execute("BEGIN IMMEDIATE")
    if db.execute("PRAGMA user_version").fetchone() != (1,):
        raise ValueError("migration required")


def snapshot(db, dest):
    header = db.execute("""
        SELECT id,grp,revision,size,dest,temp,session FROM plan
        JOIN job ON job.plan=plan.id WHERE id=42 AND dest=?
    """, (dest,)).fetchone()
    values = list(header)
    for row in db.execute("""
        SELECT seq,owner,utc,op,a,b,c FROM event WHERE plan=42 AND dest=? ORDER BY seq
    """, (dest,)):
        values.extend(row)
    result = subprocess.run(["./journal", "journal"], input=" ".join(map(str, values)),
                            capture_output=True, text=True, timeout=10)
    if result.returncode == 2:
        raise ValueError("invalid transition")
    result.check_returncode()
    return tuple(map(int, result.stdout.split()))


def accept(db, plan, interrupt=False):
    with db:
        begin(db)
        old = db.execute("SELECT id,grp,revision,size FROM plan WHERE id=?", plan[:1]).fetchone()
        if old is None:
            db.execute("INSERT INTO plan VALUES(?,?,?,?,1,0)", plan)
            for dest in (0, 1):
                db.execute("INSERT INTO job VALUES(42,?,?,?)", (dest, 11 + dest, 21 + dest))
                snapshot(db, dest)
                if interrupt:
                    raise ValueError("interrupted acceptance")
        elif old != plan:
            raise ValueError("request ID reused")
    return plan[0]


def append(db, dest, seq, owner, utc, op, a=0, b=0, c=0, crash=False):
    with db:
        begin(db)
        db.execute("INSERT INTO event VALUES(42,?,?,?,?,?,?,?,?)",
                   (dest, seq, owner, utc, op, a, b, c))
        state = snapshot(db, dest)
        if crash:
            os.kill(os.getpid(), signal.SIGKILL)
    return state


def rejected(operation, reason):
    try:
        operation()
    except ValueError as error:
        require(str(error) == reason, error)
    else:
        raise AssertionError(reason)


def connect():
    db = sqlite3.connect("jobs.db")
    db.execute("PRAGMA foreign_keys=ON")
    db.execute("PRAGMA synchronous=FULL")
    return db


def writer(point):
    with closing(connect()) as db, open("partial", "wb", buffering=0) as partial:
        require(partial.write(bytes(range(72))) == 72, "short write")
        if point == "before":
            os.kill(os.getpid(), signal.SIGKILL)
        os.fsync(partial.fileno())
        append(db, 1, 2, 1, 5, DURABLE, 0, 72, 90, crash=point == "flushed")
        os.kill(os.getpid(), signal.SIGKILL)


def exercise():
    with closing(connect()) as db:
        create(db)
        rejected(lambda: accept(db, PLAN, True), "interrupted acceptance")
        require(db.execute("SELECT count(*) FROM plan").fetchone() == (0,), "partial acceptance")
        require(accept(db, PLAN) == 42 and accept(db, PLAN) == 42, "ack")
        rejected(lambda: accept(db, (42, 2, 10, 100)), "request ID reused")
        append(db, 0, 1, 1, 3, ACQUIRE)
        append(db, 0, 2, 1, 4, DURABLE, 0, 100, 81)
        append(db, 0, 3, 1, 5, PUBLISH, 82)
        append(db, 1, 1, 1, 3, ACQUIRE)

    with closing(connect()) as db:
        require(snapshot(db, 0) == (4, 100, 1, 1, 9, 11, 21, 82, 0, 0), "lost intent")
        rejected(lambda: append(db, 0, 4, 2, 6, ACQUIRE), "invalid transition")
        append(db, 0, 4, 1, 7, VERIFY, 82, 83, 84)
        with db:
            db.execute("UPDATE plan SET hidden=1")

    for point, expected in [("before", 0), ("flushed", 0), ("committed", 72)]:
        child = subprocess.run([sys.executable, "-B", "-c",
                                "from journal import writer; import sys; writer(sys.argv[1])",
                                point], timeout=20,
                               env=dict(os.environ, PYTHONPATH=str(Path(__file__).parent)))
        require(child.returncode == -signal.SIGKILL, point)
        with closing(connect()) as db:
            state = snapshot(db, 1)
            require(state[1] == expected and state[4:7] == (9, 12, 22), state)
            require(Path("partial").read_bytes()[:expected] == bytes(range(expected)), point)
            print(point, "unique", state[1])

    with closing(connect()) as db:
        append(db, 1, 3, 1, 6, NETWORK, 10)
    with closing(connect()) as db:
        require(snapshot(db, 0) == (5, 100, 1, 1, 9, 11, 21, 82, 84, 0), "lost success")
        require(snapshot(db, 1) == (4, 72, 1, 1, 9, 12, 22, 0, 0, 10), "lost retry")
        require(db.execute("SELECT keep_source,hidden FROM plan").fetchone() == (1, 1), "hold")
        rejected(lambda: append(db, 0, 5, 2, 10, ACQUIRE), "invalid transition")
        rejected(lambda: append(db, 1, 4, 2, 9, ACQUIRE), "invalid transition")
        require(append(db, 1, 4, 2, 10, ACQUIRE)[:4] == (5, 72, 2, 2), "resume")
        rejected(lambda: append(db, 1, 5, 1, 11, DURABLE, 72, 100, 91), "invalid transition")
        # Simulate an older format and a failed upgrade. DDL and version
        # must roll back together and all further writes must be refused.
        db.execute("PRAGMA user_version=0")
        try:
            with db:
                db.execute("BEGIN IMMEDIATE")
                db.execute("ALTER TABLE job ADD COLUMN migrated INTEGER")
                db.execute("PRAGMA user_version=1")
                db.execute("INSERT INTO plan SELECT * FROM plan")
        except sqlite3.IntegrityError:
            pass
        else:
            raise AssertionError("expected failed migration")
        require(db.execute("PRAGMA user_version").fetchone() == (0,), "version rollback")
        require(len(db.execute("PRAGMA table_info(job)").fetchall()) == 4, "schema rollback")
        rejected(lambda: append(db, 1, 5, 2, 11, DURABLE, 72, 100, 91), "migration required")
        require(snapshot(db, 1)[:4] == (5, 72, 2, 2), "unexpected mutation")
        require(db.execute("PRAGMA integrity_check").fetchone() == ("ok",), "integrity")
        require(not db.execute("PRAGMA foreign_key_check").fetchall(), "foreign keys")
        print("PASS 1/2 verified, resumed only destination 1 at 72/100, source retained")


def run(folder):
    subprocess.run(["blood", "build", "probe.main", "-o", folder / "journal"],
                   cwd=ROOT, check=True, timeout=180)
    previous = Path.cwd()
    try:
        os.chdir(folder)
        exercise()
    finally:
        os.chdir(previous)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
