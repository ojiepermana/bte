"""Scope 009. Exercise the real Blood worker and windows in disposable profiles."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
import hashlib
import json
import os
from pathlib import Path
import plistlib
import signal
import socket
import sqlite3
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
SECRET = b"synthetic-cookie=https://invalid.example/item?signature=private-test-only"
DATA = b"partial checkpoint"


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def until(predicate, reason):
    deadline = time.monotonic() + 8
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(.025)
    raise AssertionError(reason)


def fields(reply):
    require(reply.startswith("1 ok "), reply)
    return dict(pair.split("=", 1) for pair in reply.split()[2:] if "=" in pair)


def build(folder):
    def compile_tool(*args):
        subprocess.run(args, cwd=ROOT, check=True, timeout=180)

    compile_tool("clang", "-Wl,-dead_strip", "tests/macos/file_worker_peer.c", "-o", folder / "peer")
    compile_tool("clang", "-Wl,-dead_strip", "tests/macos/file_worker_migration.c", "-lsqlite3",
                 "-o", folder / "migration")
    compile_tool("clang", "-Wl,-dead_strip", "-fobjc-arc", "-framework", "Foundation",
                 "-framework", "Security", "-framework", "LocalAuthentication",
                 "tests/macos/file_worker_keychain.m", "apps/btfs/store.c", "-lsqlite3", "-o", folder / "keychain")
    compile_tool(folder / "keychain")
    print("AC-5 Keychain service and account scoped for add, update, read, delete (test doubles)")
    compile_tool(folder / "peer")
    print("AC-1 simulated peer UID owner, other and lookup failure")
    compile_tool("blood", "build", "btfs.main", "-o", folder / "btfs")
    compile_tool("clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                 "tests/macos/file_worker_ui.m", "-o", folder / "ui.dylib")
    compile_tool("swiftc", "-warnings-as-errors", *sorted((ROOT / "shared/macos").glob("*.swift")),
                 "tests/macos/ReservationProbe.swift", "-o", folder / "reserve")


class Profile:
    def __init__(self, folder, name):
        self.folder = folder
        self.root = folder / name
        self.root.mkdir(mode=0o700)
        self.db = self.root / "btfs.sqlite"
        self.sock = self.root / "worker.sock"
        self.binary = folder / "btfs"
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("BTFS_")}
        self.env["BTFS_TEST_ROOT"] = str(self.root)

    def client(self, *args, ok=True, data=b""):
        result = subprocess.run([self.binary, *args], cwd=self.root, env=self.env,
                                capture_output=True, input=data, timeout=12)
        require(SECRET not in result.stdout + result.stderr, "secret in diagnostics")
        reply = (result.stdout + result.stderr).decode().strip()
        require((result.returncode == 0) if ok else result.returncode == 1,
                (args, result.returncode, reply))
        return reply

    def request(self, message):
        with socket.socket(socket.AF_UNIX) as client:
            client.settimeout(5)
            client.connect(str(self.sock))
            client.sendall(message)
            client.shutdown(socket.SHUT_WR)
            return client.makefile("rb").read()

    def quit(self):
        self.client("--quit")
        until(lambda: not self.sock.exists(), "worker did not close")

    @contextmanager
    def worker(self, *args, stop="", wait=True):
        env = dict(self.env, BTFS_TEST_STOP=stop)
        with subprocess.Popen([self.binary, *(args or ["--worker"])], cwd=self.root,
                              env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as child:
            try:
                if wait:
                    def ready():
                        if child.poll() is not None:
                            raise AssertionError(child.communicate())
                        try:
                            return self.request(b"1 status\n").startswith(b"1 ok ")
                        except (FileNotFoundError, ConnectionRefusedError):
                            return False
                    until(ready, "worker not ready")
                yield child
                if not self.sock.exists() and child.poll() is None:
                    require(child.wait(timeout=5) == 0, "shutdown")
            finally:
                if child.poll() is None:
                    child.kill()
                out, err = child.communicate(timeout=5)
                require(SECRET not in out + err, "secret in worker output")

    def query(self, sql):
        with closing(sqlite3.connect(self.db.as_uri() + "?mode=ro", uri=True)) as db:
            return db.execute(sql).fetchall()

    def integrity(self):
        require(self.query("PRAGMA integrity_check") == [("ok",)], "integrity")
        require(not self.query("PRAGMA foreign_key_check"), "foreign key violation")
        require(self.query("PRAGMA journal_mode") == [("wal",)], "WAL disabled")

    def reserve(self, *args):
        subprocess.run([self.folder / "reserve", *args], cwd=self.root, check=True, timeout=8)


def concurrent_launch(p):
    with ThreadPoolExecutor(max_workers=6) as pool:
        replies = list(pool.map(lambda _: fields(p.client("--status")), range(6)))
    try:
        require(len({r["pid"] for r in replies}) == 1, replies)
        require(all(r["telemetry"] == "0" for r in replies), "telemetry")
        require(all(r["state"] == "empty" and r["mode"] == "ready" for r in replies), replies)
        for message in (b"2 background 1\n", b"1 background 1 extra\n", b"1 background 2\n",
                        b"1 background 1\x00\n", b"1 background 1\n1 quit\n", b"1 unknown\n",
                        b"1 pause 9223372036854775808\n", b"1 background 1", b"x" * 2048):
            reply = p.request(message)
            require(reply.startswith(b"1 error "), (message[:25], reply))
        after = fields(p.client("--status"))
        require(after["pid"] == replies[0]["pid"] and after["background"] == "0", after)
        print("AC-1 six launches, one PID, malformed requests rejected", after)
    finally:
        p.quit()
    p.integrity()
    tables = {row[0] for row in p.query("SELECT name FROM sqlite_schema WHERE type='table'")}
    required = set("settings connections accounts destinations transfers segments artifacts profiles simulations approvals batches navigation "
                   "plans jobs parts intents proofs reservations cleanup history events roots probes".split())
    require(required <= tables, ("missing tables", required - tables))
    print("AC-3 schema v4 tables", len(tables))


def wait_stopped(child):
    def stopped():
        pid, status = os.waitpid(child.pid, os.WUNTRACED | os.WNOHANG)
        if pid:
            require(os.WIFSTOPPED(status) and os.WSTOPSIG(status) == signal.SIGSTOP,
                    ("expected durability boundary", status))
        return pid
    until(stopped, "worker did not stop at durability boundary")



def kill_stopped(child):
    wait_stopped(child)
    child.kill()
    require(child.wait(timeout=5) == -signal.SIGKILL, "worker not killed")


def seed(p, legacy=False):
    with p.worker():
        require(fields(p.client("--status"))["state"] == "empty", "production seeded jobs")
        p.quit()
    part = p.root / "staging/part"
    part.write_bytes(DATA)
    part.chmod(0o600)
    info = part.stat()
    (p.root / "shared").mkdir(mode=0o700, exist_ok=True)
    p.reserve("init")
    p.reserve("write", "claim", "staging/part")
    claim = json.loads((p.root / "claim").read_text())
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("PRAGMA foreign_keys=ON")
        db.executescript("""
            INSERT INTO connections VALUES(1,'local','a','read',1,'local',1,100);
            INSERT INTO connections VALUES(2,'local','b','write',1,'local',3,101);
            INSERT INTO navigation VALUES(1,1,1,'tab','/private/sensitive',100,1);
            INSERT INTO navigation VALUES(2,2,2,'tab','/destination',101,1);
            INSERT INTO navigation VALUES(3,1,1,'cache','/private/sensitive',100,0);
            INSERT INTO profiles VALUES(1,1,1,2,'/private/sensitive','/destination',1,1);
            INSERT INTO simulations VALUES(1,1,1,'r1','selection',unixepoch()+3600);
            INSERT INTO approvals VALUES(1,1,1,unixepoch());
            INSERT INTO batches VALUES(1,1);
        """)
        db.execute("""INSERT INTO transfers(id,batch,revision,operation,size,name,device,inode,
                    length,progress,holder) VALUES(7,1,'r1','copy',100,'part',?,?,?,?,?)""",
                   (info.st_dev, info.st_ino, info.st_size, len(DATA), claim["owner"]))
        db.execute("INSERT INTO segments VALUES(7,0,?,?)",
                   (len(DATA), hashlib.sha256(DATA).hexdigest()))
        db.executemany("INSERT INTO reservations VALUES(7,?,?,?,?)",
                       [(claim["owner"], claim["generation"], key, access)
                        for key, access in claim["rights"].items()])
        db.execute("INSERT INTO history VALUES(1,1,'masked',7,100,1,1,NULL)")
        if legacy:
            db.executescript("DROP TABLE probes; DROP TABLE roots; DROP VIEW blocked_access; DROP TRIGGER version_alias;")
            db.execute("DROP TRIGGER record_transfer")
            db.execute("DROP TABLE events")
            db.execute("DROP TABLE workspace")
            db.execute("DROP TABLE local_copies")
            db.execute("PRAGMA user_version=1")
    return part


def session_data(p):
    seed(p)
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("PRAGMA foreign_keys=ON")
        for sql in ("UPDATE profiles SET target_snapshot='other'",
                    "UPDATE simulations SET scope='all'",
                    "UPDATE approvals SET allowed=0",
                    "UPDATE transfers SET batch=2",
                    "UPDATE connections SET endpoint='other'",
                    "DELETE FROM batches"):
            try:
                db.execute(sql)
            except sqlite3.IntegrityError:
                continue
            raise AssertionError(sql)
        db.execute("INSERT INTO profiles VALUES(1,2,1,2,'new','new',1,1)")
    with p.worker():
        p.client("--pause", "7")
        p.client("--clear")
        p.quit()
    with p.worker():
        require(fields(p.client("--status"))["state"] == "paused", "lost pause")
        require(p.query("SELECT panel,location,complete FROM navigation ORDER BY id") ==
                [(1, "/private/sensitive", 1), (2, "/destination", 1), (1, "/private/sensitive", 0)],
                "lost tabs or cache")
        require(p.query("""SELECT p.target_snapshot,s.scope,a.allowed FROM transfers t
                         JOIN batches b ON t.batch=b.id JOIN approvals a ON b.approval=a.id
                         JOIN simulations s ON a.simulation=s.id JOIN profiles p
                         ON p.id=s.profile AND p.version=s.version""") ==
                [("/destination", "selection", 1)], "profile changed retroactively")
        p.quit()
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("UPDATE connections SET version=2,mode='read' WHERE id=2")
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "stale permission")
        p.client("--resume", "7", ok=False)
        p.quit()
    print("AC-3/4 tabs, cache and frozen permissions retained, changed connection held")


def expired(p):
    seed(p)
    with closing(sqlite3.connect(p.db)) as db, db:
        db.executescript("""
            INSERT INTO accounts(id,connection,alias,connected) VALUES(1,1,'a',1);
            INSERT INTO simulations VALUES(2,1,1,'r1','selection',unixepoch()-1);
            INSERT INTO approvals VALUES(2,2,1,unixepoch()-2);
            INSERT INTO batches VALUES(2,2);
            INSERT INTO transfers(id,batch,revision,operation,state) VALUES(8,2,'r1','copy','paused');
        """)
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "expired approval")
        p.client("--resume", "8", ok=False)
        p.quit()
    require(p.query("SELECT connected FROM accounts") == [(1,)], "mutated during recovery")
    print("AC-4 expired approval held")


def login_expiry(p):
    seed(p)
    with closing(sqlite3.connect(p.db)) as db, db:
        db.executescript("""
            INSERT INTO accounts(id,connection,alias) VALUES(1,1,'a'),(2,1,'b');
            INSERT INTO simulations VALUES(2,1,1,'r1','selection',unixepoch()+4);
            INSERT INTO approvals VALUES(2,2,1,unixepoch());
            INSERT INTO batches VALUES(2,2);
            INSERT INTO transfers(id,account,batch,revision,operation,state) VALUES
                (8,1,2,'r1','copy','queued'),(9,1,1,'r1','copy','queued'),
                (10,1,1,'r1','copy','paused'),(11,2,1,'r1','copy','queued'),
                (12,1,2,'r1','copy','paused');
        """)
    with p.worker():
        require(fields(p.client("--status", "8"))["state"] == "waiting", "expected login")
        until(lambda: p.query("SELECT id FROM unauthorized ORDER BY id") == [(8,), (12,)],
              "approval did not expire")
        p.client("--save", "1", data=SECRET)
        require(p.client("--resume", "12", ok=False) == "1 error approval-required", "stale resume")
        states = p.query("SELECT id,state,reason,version FROM transfers WHERE id>=8 ORDER BY id")
        require(states == [(8, "waiting", "login", 2), (9, "queued", None, 3),
                           (10, "paused", None, 1), (11, "waiting", "login", 2),
                           (12, "paused", None, 1)], states)
        p.quit()
    print("AC-4/5 reauthentication only wakes approved transfers for that account")


def wal(p):
    seed(p)
    with p.worker():
        for _ in range(200):
            for command in (b"1 pause 7\n", b"1 resume 7\n"):
                require(p.request(command).startswith(b"1 ok "), "WAL stress transition")
        size = (p.root / "btfs.sqlite-wal").stat().st_size
        require(0 < size < 2 * 1024 ** 2, ("unchecked WAL growth", size))
        require(p.query("SELECT count(*) FROM events") == [(400,)], "missing committed events")
        for name in ("btfs.sqlite", "btfs.sqlite-wal", "btfs.sqlite-shm", "worker.lock",
                     "worker.sock", "staging", "staging/part"):
            require(not (p.root / name).stat().st_mode & 0o077, ("not private", name))
        p.quit()
    p.integrity()
    print("AC-3 private files, 400 transitions, WAL bytes", size)


def transaction(p):
    seed(p)
    before = p.query("SELECT state,version,progress FROM transfers")
    with p.worker(stop="transaction") as child:
        with ThreadPoolExecutor(max_workers=1) as pool:
            pending = pool.submit(p.request, b"1 pause 7\n")
            kill_stopped(child)
            require(not pending.result(), "acknowledged uncommitted pause")
    p.integrity()
    require(before == p.query("SELECT state,version,progress FROM transfers"), "torn pause")
    require(not p.query("SELECT * FROM events"), "torn event")
    with p.worker() as child:
        p.client("--pause", "7")
        child.kill()
        child.wait(timeout=5)
    p.integrity()
    with p.worker():
        status = fields(p.client("--status", "7"))
        require(status["state"] == "paused" and int(status["progress"]) == len(DATA), status)
        require(p.query("SELECT version,state,progress FROM events ORDER BY version DESC LIMIT 1")
                == [(int(status["version"]), "paused", len(DATA))], "snapshot disagrees with event")
        p.reserve("resume", "claim")
        p.quit()
    print("AC-2/3 SIGKILL before commit rolled back, after reply preserved", status)


def migration(p, stage):
    part = seed(p, legacy=True)
    with p.worker(stop=stage, wait=False) as child:
        kill_stopped(child)
    backup = p.root / "btfs.v1.sqlite"
    marker = p.root / "recovery.pending"
    require(marker.exists() and backup.is_file(), "no migration guard")
    with closing(sqlite3.connect(backup.as_uri() + "?mode=ro", uri=True)) as db:
        require(db.execute("PRAGMA user_version").fetchone() == (1,), "wrong backup")
        require(db.execute("PRAGMA integrity_check").fetchone() == ("ok",), "bad backup")
        require(db.execute("SELECT progress FROM transfers").fetchone() == (len(DATA),), "lost job")
    snapshot = backup.read_bytes()
    with closing(sqlite3.connect(backup)) as db, db:
        db.execute("UPDATE settings SET profile_key='different'")
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "wrong backup accepted")
        p.client("--clear", ok=False)
        p.quit()
    require(marker.exists(), "lost marker with foreign backup")
    backup.write_bytes(snapshot)
    part.write_bytes(b"X" * len(DATA))
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "missed content change")
        p.client("--pause", "7", ok=False)
        p.client("--clear", ok=False)
        p.quit()
    require(marker.exists() and snapshot == backup.read_bytes(), "migration guard lost")
    part.write_bytes(DATA)
    registry = p.root / "shared/rights.sqlite"
    hidden = registry.with_suffix(".held")
    registry.rename(hidden)
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "missed absent registry")
        p.client("--resume", "7", ok=False)
        p.quit()
    require(not registry.exists(), "recreated missing reservation database")
    hidden.rename(registry)
    with p.worker():
        status = fields(p.client("--status", "7"))
        require(status["mode"] == "ready" and not marker.exists(), status)
        p.quit()
    require(p.query("PRAGMA user_version") == [(4,)], "wrong schema")
    require(p.query("SELECT count(*) FROM history") == [(1,)], "lost history")
    p.integrity()
    print("AC-4", stage, "backup valid, blocked changed file and missing registry, restored v4")


def failed_upgrade(p):
    seed(p, legacy=True)
    subprocess.run([p.folder / "migration"], cwd=p.root, check=True, timeout=10)
    require((p.root / "recovery.pending").exists(), "no marker after DDL failure")
    require((p.root / "btfs.v1.sqlite").exists(), "missing backup after DDL failure")
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("CREATE TABLE events(incompatible INTEGER)")
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "migration conflict")
        p.client("--clear", ok=False)
        p.quit()
    require(p.query("PRAGMA user_version") == [(1,)], "migration did not roll back")
    require(p.query("SELECT count(*) FROM history") == [(1,)], "mutation during failure")
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("DROP TABLE events")
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "ready", "compatible package")
        p.quit()
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("PRAGMA user_version=99")
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "unknown future format")
        p.client("--clear", ok=False)
        p.quit()
    require(p.query("PRAGMA user_version") == [(99,)], "downgraded future version")
    print("AC-4 migration conflict rolled back, compatible restart, future schema held")


def plan(p):
    final = p.root / "result"
    final.write_bytes(b"completed")
    final.chmod(0o600)
    p.reserve("read", "source", "result")
    source = json.loads((p.root / "source").read_text())
    info = final.stat()
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("INSERT INTO artifacts VALUES(1,7,?,?,?,1,?,?)",
                   (str(final), info.st_dev, info.st_ino, info.st_size,
                    hashlib.sha256(final.read_bytes()).hexdigest()))
        db.execute("INSERT INTO plans VALUES(1,1,'request',X'01')")
        db.execute("INSERT INTO destinations(id,endpoint,alias,mode) VALUES(1,'local','out','copy')")
        db.execute("""INSERT INTO jobs(id,plan,destination,profile_version,path,owner,generation,
                    version,state) VALUES(1,1,1,1,'out',?,1,1,'paused')""", (source["owner"],))
        db.executemany("INSERT INTO reservations VALUES(7,?,?,?,?)",
                       [(source["owner"], source["generation"], key, right)
                        for key, right in source["rights"].items()])
        db.execute("INSERT INTO parts VALUES(1,1,9,X'42')")
        try:
            db.execute("UPDATE plans SET snapshot=X'02' WHERE id=1")
        except sqlite3.IntegrityError:
            pass
        else:
            raise AssertionError("changed a frozen plan")
    return final


def destination_version(p):
    seed(p)
    plan(p)
    with closing(sqlite3.connect(p.db)) as db, db:
        for change in ("endpoint='other'", "mode='read'", "credential_ref='other'", "version=0"):
            try:
                db.execute("UPDATE destinations SET " + change)
            except sqlite3.IntegrityError:
                continue
            raise AssertionError(change)
        db.execute("UPDATE destinations SET mode='read',version=2")
        db.execute("UPDATE jobs SET state='active'")
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "destination changed")
        p.client("--clear", ok=False)
        p.quit()
    require(p.query("SELECT state,generation FROM jobs") == [("active", 1)], "stale takeover")
    print("AC-4 changed destination needs a new version and blocks takeover")


def source_rights(p, partial):
    seed(p, legacy=True)
    plan(p)
    source = json.loads((p.root / "source").read_text())
    p.reserve("release", "source")
    if not partial:
        p.reserve("release", "claim")
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("UPDATE jobs SET state='active'")
        db.execute("DELETE FROM reservations WHERE owner=?", (source["owner"],))
        if not partial:
            db.execute("DELETE FROM reservations")
            db.execute("DELETE FROM segments")
            db.execute("""UPDATE transfers SET name=NULL,holder=NULL,device=NULL,inode=NULL,length=NULL,
                        progress=0,state='done'""")
    with p.worker(stop="commit", wait=False) as child:
        kill_stopped(child)
    marker = p.root / "recovery.pending"
    job = "SELECT state,generation,version FROM jobs"
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "missing source right")
        p.client("--background", "1", ok=False)
        p.quit()
    require(marker.exists() and p.query(job) == [("active", 1, 1)], "premature takeover")
    p.reserve("read", "restored", "result")
    restored = json.loads((p.root / "restored").read_text())
    with closing(sqlite3.connect(p.db)) as db, db:
        db.executemany("INSERT INTO reservations VALUES(7,?,?,?,?)",
                       [(restored["owner"], restored["generation"], key, right)
                        for key, right in restored["rights"].items()])
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "recovery", "wrong owner")
        p.quit()
    require(marker.exists() and p.query(job) == [("active", 1, 1)], "adopted another owner")
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("UPDATE jobs SET owner=?", (restored["owner"],))
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "ready", "valid source claim")
        p.quit()
    require(not marker.exists() and p.query(job) == [("queued", 2, 2)], "takeover not atomic")
    p.reserve("resume", "restored")
    print("AC-4 source claim and owner required after migration, partial =", partial)


def external_effect(p):
    part = seed(p)
    final = plan(p)
    with p.worker():
        require(fields(p.client("--status"))["mode"] == "ready", "local artifact")
        p.client("--clear")
        p.quit()
    require(not p.query("SELECT * FROM history"), "history still visible")
    require(p.query("SELECT receipt FROM parts") == [(b"B",)], "lost active receipt")
    require(p.query("SELECT sha256 FROM segments") == [(hashlib.sha256(DATA).hexdigest(),)],
            "lost segment proof")
    require(part.read_bytes() == DATA and final.read_bytes() == b"completed", "file loss")
    p.reserve("resume", "claim")
    # No external adapter can attest to a publication in 009. Even a matching
    # version and a nonempty receipt cannot authorize retry or clear.
    with closing(sqlite3.connect(p.db)) as db, db:
        db.execute("INSERT INTO intents VALUES(1,1,1,'publish')")
        db.execute("UPDATE jobs SET state='active',version=2")
    for proof in (None, b"B", b"receipt-for-other-object"):
        if proof:
            with closing(sqlite3.connect(p.db)) as db, db:
                db.execute("INSERT OR REPLACE INTO proofs VALUES(1,1,'confirmed',?)", (proof,))
        with p.worker():
            require(fields(p.client("--status"))["mode"] == "recovery", "unverified publication")
            p.client("--clear", ok=False)
            p.quit()
        require(p.query("SELECT state,version FROM jobs") == [("active", 2)], "requeued intent")
    print("AC-4/5 unverified effects held, clear retained result, partial, claim and receipts")


def wrong_claim(p):
    part = seed(p)
    p.reserve("release", "claim")
    (p.root / "staging/other").write_bytes(DATA)
    for mode, path in (("read", "staging/part"), ("write", "staging/other")):
        p.reserve(mode, mode, path)
        claim = json.loads((p.root / mode).read_text())
        with closing(sqlite3.connect(p.db)) as db, db:
            db.execute("DELETE FROM reservations")
            db.execute("UPDATE transfers SET holder=?", (claim["owner"],))
            db.executemany("INSERT INTO reservations VALUES(7,?,?,?,?)",
                           [(claim["owner"], claim["generation"], key, right)
                            for key, right in claim["rights"].items()])
        with p.worker():
            require(fields(p.client("--status"))["mode"] == "recovery", (mode, path))
            p.client("--resume", "7", ok=False)
            p.quit()
        p.reserve("resume", mode)
        p.reserve("release", mode)
        require(part.read_bytes() == DATA, "changed partial")
    print("AC-4 wrong path and read-only 006 claims held")


def login(p):
    agent = p.root / "LaunchAgents/org.blood.btfs.plist"
    with p.worker():
        require(not agent.exists(), "login enabled by default")
        p.client("--login", "1")
        config = plistlib.loads(agent.read_bytes())
        require(config["ProgramArguments"] == [str(p.binary), "--login"] and config["RunAtLoad"],
                "wrong login executable")
        p.quit()
    with p.worker("--login"):
        require(fields(p.client("--status"))["login"] == "1", "login not persisted")
        p.client("--login", "0")
        p.quit()
    require(not agent.exists(), "login still registered")
    with p.worker("--login", wait=False) as child:
        require(child.wait(timeout=5) == 0 and not p.sock.exists(), "login after revocation")
    print("AC-2 isolated LaunchAgent opted in, started, revoked, denied")


def access(p):
    seed(p)
    with closing(sqlite3.connect(p.db)) as db, db:
        for account in (1, 2):
            db.execute("INSERT INTO accounts(id,connection,alias) VALUES(?,1,?)", (account, str(account)))
            db.execute("""INSERT INTO transfers(id,account,batch,revision,operation)
                        VALUES(?,?,1,'r1','copy')""", (account, account))
    with p.worker():
        p.client("--access", "1", ok=False)
        p.client("--save", "1", data=SECRET)
        p.client("--access", "1")
        p.client("--access", "2", ok=False)
        p.client("--save", "2", data=b"other-temporary-login")
        p.client("--disconnect", "1")
        p.client("--access", "1", ok=False)
        p.client("--access", "2")
        preview = p.client("--preview")
        require(all(word not in preview for word in ("invalid.example", "signature", "cookie", "https", "sensitive", "destination", str(p.root))),
                "unmasked preview")
        require(p.query("SELECT state FROM transfers WHERE id=1") == [("waiting",)],
                "wrong disconnected account")
        for file in p.root.glob("btfs.sqlite*"):
            require(SECRET not in file.read_bytes(), "secret on disk")
        p.quit()
    with p.worker():
        p.client("--access", "2", ok=False)
        p.quit()
    print("AC-5 isolated access, account disconnect, reauthentication, safe preview")


def replacement(p):
    seed(p)
    env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "ui.dylib"), BTFS_AX_STOP="1",
               BTFS_AX="Keluar sepenuhnya\nSambungkan ulang\n?Transfer 7\n?Antre")
    log = p.root / "old-window.log"
    with p.worker() as original, log.open("w") as output:
        window = subprocess.Popen([p.binary], cwd=p.root, env=env, stdout=output)
        try:
            wait_stopped(window)
            original.kill()
            original.wait(timeout=5)
            with p.worker() as successor:
                window.send_signal(signal.SIGCONT)
                until(lambda: successor.poll() is not None or "AX ?Antre" in log.read_text(),
                      "could not reconnect old window")
                require(successor.poll() is None, "old window stopped replacement")
                result = fields(p.client("--status"))
                require(result["pid"] == str(successor.pid) and result["state"] == "queued", result)
                p.quit()
                require(window.wait(timeout=5) == 0, "global quit after reconnect")
        finally:
            if window.poll() is None:
                window.kill()
            window.wait(timeout=5)
    print("AC-2 stale quit rejected before delivery, explicit reconnect succeeded")


def slow_windows(p):
    seed(p, legacy=True)
    logs = [p.root / f"window-{i}.log" for i in range(2)]
    env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "ui.dylib"),
               BTFS_AX="?Transfer 7\n?Dijeda")
    with p.worker(stop="marker", wait=False) as worker:
        wait_stopped(worker)
        windows = []
        try:
            for log in logs:
                with log.open("w") as output:
                    windows.append(subprocess.Popen([p.binary], cwd=p.root, env=env, stdout=output))
            # Cross the 5 s client deadline without advancing the migration.
            time.sleep(5.8)
            worker.send_signal(signal.SIGCONT)
            until(lambda: all("AX ?Transfer 7" in log.read_text() for log in logs),
                  "windows did not reconnect after migration")
            worker.send_signal(signal.SIGSTOP)
            wait_stopped(worker)
            time.sleep(6)
            require(all(window.poll() is None for window in windows), "timeout closed a window")
            worker.send_signal(signal.SIGCONT)
            status = fields(p.client("--pause", "7"))
            require(int(status["pid"]) == worker.pid, "replaced slow worker")
            until(lambda: all("AX ?Dijeda" in log.read_text() for log in logs),
                  "lost status updates after timeout")
            p.quit()
            for window in windows:
                require(window.wait(timeout=5) == 0, "global quit")
        finally:
            for window in windows:
                if window.poll() is None:
                    window.kill()
                window.wait(timeout=5)
    print("AC-1/2 two windows survived slow restore and missed status, refreshed same PID")


def windows(p):
    part = seed(p)

    def launch(*steps):
        env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "ui.dylib"),
                   BTFS_AX="\n".join(steps))
        if "BTFS_AX_CAPTURE" in os.environ:
            env["BTFS_AX_CAPTURE"] = "1"
        result = subprocess.run([p.binary], cwd=p.root, env=env, capture_output=True,
                                text=True, timeout=18)
        require(result.returncode == 0 and result.stdout.count("AX ") == len(steps),
                (result.returncode, result.stdout, result.stderr))
        print(result.stdout.splitlines()[-1])

    # A different version owns the endpoint. The client must not start a writer.
    def incompatible(listener):
        listener.settimeout(8)
        connection, _ = listener.accept()
        with connection:
            connection.settimeout(5)
            require(connection.makefile("rb").read() == b"1 open\n", "unexpected handshake")
            connection.sendall(b"2 error incompatible\n")

    with socket.socket(socket.AF_UNIX) as listener, ThreadPoolExecutor(max_workers=1) as pool:
        listener.bind(str(p.sock))
        listener.listen()
        response = pool.submit(incompatible, listener)
        launch("?Pulihkan paket BTFS yang kompatibel", "Tutup")
        response.result()
        require(p.sock.exists(), "incompatible endpoint replaced")
    p.sock.unlink()
    with p.worker() as worker:
        # One window remains open while another closes with background disabled.
        env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "ui.dylib"), BTFS_AX="?Transfer 7")
        with (p.root / "first.log").open("w+") as log, subprocess.Popen(
                [p.binary], cwd=p.root, env=env, stdout=log) as first:
            try:
                until(lambda: "AX ?Transfer 7" in (p.root / "first.log").read_text(), "first UI")
                launch("?Transfer 7", "Tutup")
                require(first.poll() is None and worker.poll() is None, "premature shutdown")
                p.quit()
                require(first.wait(timeout=5) == 0, "window survived full exit")
            finally:
                if first.poll() is None:
                    first.kill()
    with p.worker() as worker:
        launch("?Transfer 7", "?18 byte", "Jeda", "?Dijeda", "Aktifkan mode latar",
               "Pratinjau diagnostik", "?Telemetri mati", "Tutup")
        status = fields(p.client("--status"))
        require(status["pid"] == str(worker.pid) and status["state"] == "paused" and
                status["background"] == "1", status)
        launch("?Dijeda", "Matikan mode latar", "Tutup", "?Jendela terakhir", "Batal",
               "Keluar sepenuhnya")
        require(worker.wait(timeout=5) == 0, "full exit")
    with p.worker():
        launch("?Dijeda", "?18 byte", "?Versi 2", "Keluar sepenuhnya")
    part.write_bytes(b"?" * len(DATA))
    with p.worker():
        launch("?Pemulihan diperlukan", "Keluar sepenuhnya")
    print("AC-1/2/4/5 native UI, background, last close, restart and recovery")


def main():
    with tempfile.TemporaryDirectory(dir="/tmp") as temp:
        folder = Path(temp).resolve()
        build(folder)
        for case in (concurrent_launch, session_data, expired, login_expiry, wal, transaction,
                     failed_upgrade, external_effect, destination_version, wrong_claim, login,
                     access, windows, replacement, slow_windows):
            case(Profile(folder, case.__name__))
        for partial in (False, True):
            source_rights(Profile(folder, f"source-{partial}"), partial)
        for stage in ("marker", "migration", "commit"):
            migration(Profile(folder, "stop-" + stage), stage)


if __name__ == "__main__":
    main()
