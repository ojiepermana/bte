"""Scope 025. One conditional media GET, independent resumable destinations."""
from contextlib import ExitStack, contextmanager
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import threading
import uuid

import gcs
from gcs import BLOCK, KEY, ROOT, SRC, TOKEN, check


def build(root):
    subprocess.run(["blood", "build", "probe.main", "-o", root / "policy"], cwd=ROOT, check=True)
    subprocess.run(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-c", SRC / "Transport.c",
                    "-o", root / "http.o"], check=True)
    subprocess.run(["swiftc", "-module-cache-path", root / "modules", "-warnings-as-errors",
                    "-import-objc-header", SRC / "Transport.h", *sorted(SRC.glob("*.swift")),
                    SRC.parent / "copy/PrivateStore.swift",
                    SRC / "staging/GCSStage.swift", ROOT / "shared/macos/Staging.swift",
                    ROOT / "tests/macos/StageProbe.swift", root / "http.o", "-lcurl",
                    "-o", root / "stage"], check=True)


class Handler(gcs.Handler):
    def do_GET(self):
        if "alt=media" not in self.path:
            return super().do_GET()
        _, query = self.parse()
        job = self.job
        check(job.reading and query["ifGenerationMatch"] == job.object["generation"], "read binding")
        job.media += 1
        if job.fault == "wait":
            job.started.set()
            check(job.proceed.wait(15), "concurrent worker timed out")
        self.respond(200, job.body, **{"x-goog-generation": job.object["generation"]})


@contextmanager
def origin():
    with gcs.Server(("127.0.0.1", 0), Handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield server
        finally:
            server.shutdown()
            thread.join()


class Relay:
    def __init__(self, root, servers, size=9, **env):
        self.root = root
        self.pool = root / "pool"
        self.owner = str(uuid.uuid4()).upper()
        self.copy = self.pool / (self.owner + ".stage")
        self.terminal = self.pool / (self.owner + ".released.json")
        self.size = str(size)
        self.source = gcs.Job(servers[0], root)
        self.source.media = 0
        self.source.body = bytes(max(0, size - 9)) + b"123456789"[:size]
        self.source.object = gcs.entry(KEY, size, gcs.fixture_crc(size))
        self.object = dict(self.source.object)
        self.targets = [gcs.Job(server, root).upload(size) for server in servers[1:]]
        self.env = env
        if not self.pool.exists():
            self.pool.mkdir(mode=0o700)
            self.run("init", "")

    def run(self, action="run", expected=None, **env):
        for job in [self.source, *self.targets]:
            (job.folder / "profile").write_text(json.dumps(job.profile))
            (job.folder / "grant").write_text(json.dumps(job.grant))
        args = [self.root / "stage", action, KEY, self.owner, self.source.folder.name,
                self.object["generation"], self.object["crc32c"], self.size,
                *[t.folder.name for t in self.targets]]
        result = subprocess.run(args, cwd=self.root, env={**self.env, **env}, text=True,
                                input=TOKEN + "\n", capture_output=True, timeout=60)
        for job in [self.source, *self.targets]:
            check(not job.failed, job.failed)
        if expected is None:
            expected = "verified " + str(len(self.targets))
        code = -signal.SIGKILL if expected == "killed" else 2 if expected in ("held", "space") else 0
        check(TOKEN not in result.stdout + result.stderr and gcs.SESSION not in result.stdout + result.stderr,
              "secret leaked")
        check(result.returncode == code and result.stdout.strip() == ("" if code < 0 else expected),
              (action, expected, result.returncode, result.stdout[:60], result.stderr[:120]))


    def ledger(self):
        return json.loads((self.pool / "staging.json").read_bytes())

    def row(self):
        return next(r for r in self.ledger()["copies"] if r["plan"]["owner"] == self.owner)

    def clean(self):
        self.run("cleanup", "")
        history = json.loads(self.terminal.read_bytes())
        check(not self.copy.exists() and len(history["copies"]) == 1 and
              history["copies"][0]["released"] and history["copies"][0]["plan"]["owner"] == self.owner and
              all(row["plan"]["owner"] != self.owner for row in self.ledger()["copies"]), "release")
        self.run("cleanup", "")
        check(self.source.object == self.object, "source changed")


def capacity(root, servers):
    # The root is fresh for each scenario, but all contenders share its lock.
    large = Relay(root, servers, MARGIN="2000000000")
    large.size = str(18 * 10**9)
    large.source.object["size"] = large.size
    large.run(expected="space", SPACE="15000000000")
    check(not large.copy.exists() and not large.ledger()["copies"] and large.source.media == 0, "space")
    limited = Relay(root, servers, MARGIN="2000000000")
    limited.size = "unknown"
    for env in ({}, {"LIMIT": "0"}, {"LIMIT": "8"}):
        limited.run(expected="held", **env)
    limited.run(expected="space", LIMIT="100", SPACE="2000000099")
    check(limited.source.media == 0 and not limited.copy.exists(), "unapproved read")
    limited.run(expected="killed", LIMIT="100", SPACE="2000000100", STOP="ready")
    limited.source.object["size"] = "10"
    limited.run(expected="held", LIMIT="100", SPACE="2000000100")
    check(not limited.targets[0].calls, "accepted contradictory metadata on resume")
    limited.source.object.update(limited.object)
    limited.run(LIMIT="100", SPACE="2000000100")
    check(limited.row()["size"] == 9 and limited.row()["ceiling"] == 100 and
          limited.row()["plan"].get("size") is None, "unknown lost")
    limited.env["LIMIT"] = "100"
    limited.clean()
    oversized = Relay(root, servers, MARGIN="2000000000", LIMIT="9")
    oversized.size = "unknown"
    oversized.source.body += b"x"
    oversized.run(expected="held")
    check(oversized.copy.stat().st_size <= 9 and not oversized.targets[0].calls and
          not oversized.row().get("sha"), "exceeded limit")
    oversized.source.body = b"123456789"
    oversized.run()
    oversized.clean()
    sparse = Relay(root, servers, BLOCK, MARGIN="2000000000")
    sparse.run(expected="killed", STOP="reserved")
    check(sparse.source.media == 0 and sparse.copy.stat().st_size == 0, "claim after GET")
    with sparse.copy.open("r+b") as file:
        file.truncate(BLOCK)
    check(sparse.copy.stat().st_blocks * 512 < BLOCK, "fixture is not sparse")
    contender = Relay(root, servers, MARGIN="2000000000")
    contender.run(expected="space", SPACE=str(2000000000 + BLOCK))
    check(not contender.copy.exists() and not contender.source.media, "double reservation")
    print("AC1/2 15 GB denied, bounded unknown and oversize, durable claims and sparse accounting", flush=True)


def reservation(root, servers):
    for step in ("created", "failed-save", "intent", "installed"):
        relay = Relay(root, servers)
        previous = set(relay.pool.iterdir())
        if step == "failed-save":
            relay.run(expected="held", FAIL_SAVE="1")
            check(set(relay.pool.iterdir()) == previous, "failed save left a reservation")
        else:
            relay.run(expected="killed", STOP=step)
        check(not relay.source.media and not relay.targets[0].calls, "premature transfer")
        relay.run("cleanup", "held")
        if step in ("created", "failed-save"):
            check(not relay.ledger()["copies"] and not relay.copy.exists(), "uncommitted claim")
        else:
            pending = relay.pool / (relay.row()["pending"] + ".pending")
            path = pending if step == "intent" else relay.copy
            check(path.stat().st_ino == relay.row()["inode"], "intent identity")
            original = root / "reserved"
            path.rename(original)
            path.touch(mode=0o600)
            relay.run(expected="held")
            check(path.exists() and path.stat().st_ino != original.stat().st_ino, "replaced foreign file")
            path.unlink()
            original.rename(path)
        if step == "created":
            orphan, = set(relay.pool.iterdir()) - previous
            check(orphan.suffix == ".pending" and orphan.stat().st_size == 0, "unexpected orphan")
            orphan.unlink()
            orphan.write_bytes(b"unclaimed")
        if step == "intent":
            relay.copy.write_bytes(b"foreign")
            relay.run(expected="held")
            check(relay.copy.read_bytes() == b"foreign" and pending.exists(), "overwrote final name")
            relay.copy.unlink()
            owner = relay.owner
            relay.owner = str(uuid.uuid4()).upper()
            relay.run(expected="space", SPACE="9")
            relay.owner = owner
        relay.run()
        check(relay.source.media == 1 and relay.targets[0].versions == 1 and
              relay.copy.read_bytes() == relay.source.body, "initial reservation replay")
        relay.clean()
        if step == "created":
            check(orphan.read_bytes() == b"unclaimed", "swept unclaimed file")
    print("AC2/3/5 initial SIGKILL, failed save, intent and rename recovery, foreign files preserved", flush=True)


def history(root, servers):
    oldest = Relay(root, servers)
    initial = oldest.ledger()
    oldest.run()
    oldest.run("cleanup", "killed", STOP="archived")
    check(oldest.terminal.is_file() and oldest.row()["releasing"], "missing durable terminal")
    oldest.copy.write_bytes(b"replacement")
    oldest.run()
    check(oldest.ledger() == initial and oldest.copy.read_bytes() == b"replacement", "archive replay")
    for _ in range(11):
        job = Relay(root, servers)
        job.run()
        job.clean()
        check(job.ledger() == initial, "terminal history in active ledger")
    check(len(list(oldest.pool.glob("*.released.json"))) == 12, "lost history")
    for server, job in zip(servers, [oldest.source, *oldest.targets]):
        server.job = job
    calls = [list(server.job.calls) for server in servers]
    original = oldest.terminal.read_bytes()
    oldest.terminal.write_bytes(b"{}")
    oldest.run(expected="held")
    oldest.run("cleanup", "held")
    oldest.terminal.write_bytes(original)
    oldest.run()
    oldest.run("cleanup", "")
    check(calls == [server.job.calls for server in servers] and oldest.copy.read_bytes() == b"replacement" and
          oldest.source.media == oldest.targets[0].versions == 1, "terminal replay")
    print("AC3/5 12 owners, bounded active ledger, durable proof replay without I/O to providers", flush=True)


def concurrency(root, servers):
    relay = Relay(root, servers)
    relay.source.started = threading.Event()
    relay.source.proceed = threading.Event()
    relay.source.fault = "wait"
    with ThreadPoolExecutor(max_workers=1) as executor:
        progress = executor.submit(relay.run, SPACE="9")
        try:
            check(relay.source.started.wait(15), "reader did not start")
            check(relay.row()["ceiling"] == 9, "missing claim during GET")
            relay.run("cleanup", "held")
            owner = relay.owner
            relay.owner = str(uuid.uuid4()).upper()
            relay.run(expected="held", SPACE="9")
            relay.owner = owner
            check(len(relay.ledger()["copies"]) == 1, "second admission")
        finally:
            relay.source.proceed.set()
        progress.result()
    relay.clean()
    print("AC2/5 concurrent process cannot claim space or release active reader", flush=True)


def restart(root, servers):
    relay = Relay(root, servers, BLOCK + 9)
    target = relay.targets[0]
    relay.run(expected="killed", STOP="ack")
    check(target.offset == BLOCK and target.journal()["durable"] == 0, "not between checkpoints")
    relay.run("cleanup", "held")
    check(relay.copy.read_bytes() == relay.source.body, "premature cleanup")
    original = target.folder
    target.folder = Path(tempfile.mkdtemp(dir=root))
    relay.run(expected="held")
    target.folder = original
    check(target.calls.count("POST") == 1, "journal replaced")
    target.fault = "range:bytes=0-8388608"
    relay.run(expected="held")
    check(target.starts == [0], "accepted impossible status")
    target.fault = None
    relay.run()
    relay.run()
    check(relay.source.media == 1 and target.starts == [0, BLOCK] and target.statuses == 2 and
          target.versions == 1 and target.calls.count("POST") == 1, "restart replay")
    relay.clean()
    empty = Relay(root, servers, 0)
    empty.run()
    check(empty.copy.stat().st_size == 0 and empty.targets[0].versions == 1, "empty")
    empty.clean()
    interrupted = Relay(root, servers)
    interrupted.run(expected="killed", STOP="flushed")
    check(not interrupted.row().get("sha") and not interrupted.targets[0].calls, "read checkpoint")
    interrupted.run()
    check(interrupted.source.media == 2 and interrupted.targets[0].versions == 1, "partial")
    interrupted.clean()
    print("AC3/4 SIGKILL, impossible offset held, one GET, PUT starts 0 and 8388608, one version", flush=True)


def multiple(root, servers):
    relay = Relay(root, servers)
    a, b = relay.targets
    b.fault = "lost-final"
    relay.run(expected="held")
    calls = list(a.calls)
    check(a.versions == b.versions == 1 and relay.row()["receipts"][1] is None, "lost reply")
    relay.run("cleanup", "held")
    check(relay.copy.is_file(), "ambiguous effect released")
    relay.source.grant["read"] = False
    relay.run(expected="held")
    relay.source.grant["read"] = True
    relay.run()
    check(relay.source.media == 1 and a.calls == calls and a.versions == b.versions == 1 and
          b.starts == [0] and b.calls.count("POST") == 1, "duplicated destination")
    check(all(relay.row()["receipts"]), "missing per-target proofs")
    ledger = relay.ledger()
    path = relay.pool / "staging.json"
    receipts = ledger["copies"][0]["receipts"]
    receipts.reverse()
    path.write_text(json.dumps(ledger))
    relay.run("cleanup", "held")
    check(relay.copy.is_file(), "swapped proof")
    receipts.reverse()
    path.write_text(json.dumps(ledger))
    relay.run("cleanup", "killed", STOP="unlinked")
    relay.clean()
    replay = Relay(root, servers)
    replay.run(expected="killed", STOP="published")
    replay.run()
    check(replay.source.media == 1 and all(t.versions == 1 for t in replay.targets), "proof crash")
    replay.clean()
    print("AC3/5 lost final response, one GET, two verified publications, replay and cleanup", flush=True)


def invalid(root, servers):
    relay = Relay(root, servers, MARGIN="3")
    relay.run(expected="killed", STOP="ready")
    target = relay.targets[0]
    relay.run(expected="held", VOLUME="unrelated")
    relay.run(expected="space", SPACE="2")
    relay.source.object["generation"] = "11"
    relay.run(expected="held")
    relay.source.object.update(relay.object)
    relay.source.grant["read"] = False
    relay.run(expected="held")
    relay.source.grant["read"] = True
    target.grant["write"] = False
    relay.run(expected="held")
    target.grant["write"] = True
    relay.source.profile["account"] = "other"
    relay.run(expected="held")
    relay.source.profile["account"] = "synthetic"
    saved = relay.object["generation"]
    relay.object["generation"] = "0"
    relay.run(expected="held")
    relay.object["generation"] = saved
    relay.copy.write_bytes(b"123456788")
    relay.run(expected="held")
    relay.copy.write_bytes(relay.source.body)
    original = root / "original"
    relay.copy.rename(original)
    relay.copy.write_bytes(relay.source.body)
    relay.copy.chmod(0o600)
    relay.run(expected="held")
    relay.copy.unlink()
    relay.copy.symlink_to(original)
    relay.run(expected="held")
    relay.copy.unlink()
    os.link(original, relay.copy)
    relay.run(expected="held")
    relay.copy.unlink()
    original.rename(relay.copy)
    check(relay.source.media == 1 and not target.calls, "invalid source reached writer")
    ledger = relay.ledger()
    path = relay.pool / "staging.json"
    path.write_text(json.dumps(dict(ledger, format=2)))
    relay.run(expected="held")
    path.write_text(json.dumps(ledger))
    relay.run()
    check(relay.copy.stat().st_mode & 0o777 == path.stat().st_mode & 0o777 == 0o600, "permissions")
    relay.copy.rename(original)
    relay.copy.write_bytes(relay.source.body)
    relay.copy.chmod(0o600)
    relay.run("cleanup", "held")
    check(relay.copy.read_bytes() == relay.source.body and original.is_file(), "foreign file removed")
    relay.copy.unlink()
    original.rename(relay.copy)
    relay.clean()
    relay.copy.write_bytes(b"replacement")
    relay.run("cleanup", "")
    check(relay.copy.read_bytes() == b"replacement", "replayed deletion")
    print("AC4/5 volume, shrinking capacity, revision, grants, digest, links, foreign file and format", flush=True)


def main():
    with tempfile.TemporaryDirectory() as private, ExitStack() as stack:
        root = Path(private)
        build(root)
        servers = [stack.enter_context(origin()) for _ in range(2)]
        job = Relay(root, servers)
        job.run()
        check(job.source.media == 1 and job.copy.read_bytes() == b"123456789" and
              job.targets[0].versions == 1, "relay")
        job.clean()
        print("AC3 staged exact media once and verified one conditional publication", flush=True)
        for scenario in (reservation, capacity, concurrency, restart, invalid, history, multiple):
            with tempfile.TemporaryDirectory(dir=root) as work:
                folder = Path(work)
                for name in ("stage", "policy"):
                    os.link(root / name, folder / name)
                if scenario == multiple:
                    servers.append(stack.enter_context(origin()))
                scenario(folder, servers)


if __name__ == "__main__":
    main()
