"""016. Local contract simulation only. No Dropbox account, browser or Keychain."""
import base64
from contextlib import closing
import os
import sqlite3
import sys
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import subprocess
import tempfile
import threading
import time
from urllib.parse import parse_qs

from worker import Profile, ROOT, require, until, kill_stopped

BLOCK = 4 * 1024 * 1024
BODY = bytes(range(256)) * 21000
HASH = hashlib.sha256(b"".join(hashlib.sha256(BODY[i:i + BLOCK]).digest()
                               for i in range(0, len(BODY), BLOCK))).hexdigest()


TOTAL = 100_000_000_000
PREFIX = 78_000_000_000
LARGE = "--100gb" in sys.argv
ZERO = bytes(BLOCK)
full, tail = divmod(TOTAL, BLOCK)
LARGE_HASH = hashlib.sha256(hashlib.sha256(ZERO).digest() * full +
                            hashlib.sha256(ZERO[:tail]).digest()).hexdigest()


def file(index):
    if index in (12, 13):
        return {".tag": "file", "name": f"empty{index}.bin", "id": f"id:{index}", "rev": "v1",
                "content_hash": hashlib.sha256(b"").hexdigest() if index == 12 else HASH, "size": 0}
    if LARGE:
        return {".tag": "file", "name": "zero.bin", "id": f"id:{index}", "rev": "v1",
                "content_hash": LARGE_HASH, "size": TOTAL}
    return {".tag": "file", "name": f"sample{index}.bin", "id": f"id:{index}", "rev": "v1",
            "content_hash": HASH, "size": len(BODY)}


class SiteServer(ThreadingHTTPServer):
    # Accept the whole batch even when the worker connects before the first accept.
    request_queue_size = 10


class Service(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, value, status=200):
        body = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        server = self.server
        body = self.rfile.read(int(self.headers.get("Content-Length", "0")))
        if self.path == "/synthetic/authorize":
            server.logins += 1
            info = json.loads(body)
            server.challenge = info["code_challenge"]
            return self.send({"state": info["state"], "code": "fixture"})
        if self.path == "/oauth2/token":
            form = parse_qs(body.decode())
            if "code_verifier" in form:
                digest = hashlib.sha256(form["code_verifier"][0].encode()).digest()
                require(base64.urlsafe_b64encode(digest).decode().rstrip("=") == server.challenge, "PKCE")
                owner = server.account
            else:
                if server.refresh_error:
                    status, reason = server.refresh_error
                    return self.send({"error": reason}, status)
                owners = {"fixture-refresh-A": "A", "fixture-refresh-B": "B"}
                owner = owners[form["refresh_token"][0]]
            return self.send({"account_id": owner, "expires_in": 3600,
                              "access_token": "fixture-bearer-" + owner,
                              "refresh_token": "fixture-refresh-" + owner})
        token = self.headers["Authorization"]
        require(token.startswith("Bearer fixture-bearer-"), "missing access")
        if self.path == "/2/users/get_current_account":
            return self.send({"account_id": token.split("-")[-1]})
        if self.path == "/2/auth/token/revoke":
            server.revoked.append(token.split("-")[-1])
            return self.send({})
        if server.nested:
            require(token == "Bearer fixture-bearer-A", "navigation account")
        if self.path == "/2/files/list_folder/continue":
            require(json.loads(body) == {"cursor": "next-A"}, "cursor")
            return self.send({"entries": [file(9)], "has_more": False})
        if self.path == "/2/files/list_folder":
            if server.empty:
                return self.send({"entries": [file(12), file(13)], "has_more": False})
            if server.nested:
                path = json.loads(body)["path"]
                if not path:
                    entry = {".tag": "folder", "id": "id:folder", "name": "Folder"}
                    return self.send({"entries": [entry], "has_more": False})
                require(path == "id:folder", "folder identity")
                return self.send({"entries": [file(8)], "has_more": True, "cursor": "next-A"})
            return self.send({"entries": [file(i) for i in range(12)], "has_more": False})
        if self.path == "/2/files/get_metadata":
            key = json.loads(body)["path"]
            server.checks.append(key)
            server.metadata_gate.wait(timeout=10)
            if server.metadata_error:
                return self.send_error(server.metadata_error)
            result = file(int(key.split(":")[1]))
            if key in server.changed:
                result["rev"] = "v2"
            return self.send(result)
        require(self.path == "/2/files/download", "endpoint")
        key = json.loads(self.headers["Dropbox-API-Arg"])["path"]
        start, end = map(int, self.headers["Range"].split("=")[1].split("-"))
        server.calls.append((key, start, end))
        if key in server.expired:
            self.send_error(401)
            return
        data = ZERO[:end - start + 1] if LARGE else BODY[start:end + 1]
        if server.stall and start:
            server.gate.wait(timeout=10)
        if server.corrupt and start == 0:
            data = bytes([data[0] ^ 1]) + data[1:]
        self.send_response(200 if server.ignore else 206)
        self.send_header("Content-Length", str(len(data)))
        result = file(int(key.split(":")[1]))
        if server.invalid == "metadata":
            result["rev"] = "v2"
        elif server.invalid == "encoding":
            self.send_header("Content-Encoding", "gzip")
        elif server.invalid == "range":
            start += 1
        total = TOTAL if LARGE else len(BODY)
        if server.invalid == "total":
            total += 1
        self.send_header("Content-Range", f"bytes {start}-{end}/{total}")
        self.send_header("Dropbox-API-Result", json.dumps(result))
        self.end_headers()
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass


def call(p, action, **args):
    data = json.dumps(dict(action=action, **args)).encode()
    reply = p.request(b"1 site\n" + data)
    require(reply.startswith(b"1 ok {"), reply[:60])
    return json.loads(reply[5:])


def site(p, action, **args):
    return poll(p, call(p, action, **args))


def poll(p, result):
    if "ticket" in result:
        for _ in range(800):
            answer = call(p, "poll", ticket=result["ticket"])
            if not answer.get("pending"):
                return answer
            time.sleep(.02)
        raise AssertionError("operation did not finish")
    return result


def desktop(p):
    libs = []
    for source in ("worker_ui", "site_ui"):
        output = p.folder / (source + ".dylib")
        subprocess.run(["clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                        f"tests/macos/{source}.m", "-o", output], cwd=ROOT, check=True)
        libs.append(str(output))
    p.client("--background", "1")
    env = dict(p.env, DYLD_INSERT_LIBRARIES=":".join(libs), BDSM_AX="Site Manager\nTutup")
    result = subprocess.run([p.binary], cwd=p.root, env=env, capture_output=True, text=True, timeout=25)
    require(result.returncode == 0 and "Panel Berkas Dropbox" in result.stdout,
            (result.returncode, result.stdout, result.stderr))
    print("local: Blood UI, Site Manager, two accounts, twelve entries")


def exercise(p, server):
    folder = p.folder / "results"
    folder.mkdir()
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)

    def choose(indices):
        listing = site(p, "list", account=1)
        require(len(listing.get("entries", [])) == 12, listing)
        return site(p, "get", account=1, indices=indices, page=listing["page"], folder=str(folder))

    with p.worker():
        login = site(p, "login", alias="Work")
        require(login.get("account") == 1, login)
        one = choose([0])
        require(one["jobs"][0]["status"] == "started", one)
        until(lambda: (folder / "sample0.bin").exists(), "single file")
        require((folder / "sample0.bin").read_bytes() == BODY, "bytes")
        print("local: PKCE, one file, independent Dropbox hash and bytes", len(BODY))
        server.account = "B"
        require(site(p, "login", alias="Other")["account"] == 2, "second account")
        require(len(site(p, "accounts")["accounts"]) == 2, "accounts")
        desktop(p)
        server.expired = {f"id:{i}" for i in range(1, 11)}
        batch = choose(list(range(1, 11)))
        require(len(batch["jobs"]) == 10, batch)
        until(lambda: p.query("SELECT count(*) FROM downloads WHERE reason='login'") == [(10,)], "ten expired")
        site(p, "revoke", account=1)
        require(server.revoked == ["A"], "revoke")
        require(site(p, "login", account=1).get("error") == "account", "wrong account")
        require(site(p, "accounts")["accounts"][1]["access"], "second account lost")
        p.quit()
    with p.worker():
        server.account = "A"
        server.changed = {"id:10"}
        server.expired.clear()
        server.calls.clear()
        server.checks.clear()
        before = server.logins
        result = site(p, "login", account=1)
        require(server.logins == before + 1 and len(set(server.checks)) == 10, result)
        require(result["jobs"][-1]["status"] == "changed", result)
        until(lambda: p.query("SELECT count(*) FROM downloads WHERE state='done'") == [(10,)], "batch")
        require(all(x[0] != "id:10" for x in server.calls), "changed revision read")
        require(not (folder / "sample10.bin").exists(), "changed published")
        server.ignore = True
        choose([11])
        until(lambda: p.query("SELECT progress FROM downloads WHERE id=12 AND state='waiting'") == [(0,)], "200")
        require(not (folder / "sample11.bin").exists(), "200 published")
        require("fixture-" not in p.client("--preview"), "preview")
        p.quit()
    p.integrity()
    for path in p.root.glob("bdsm.sqlite*"):
        require(b"fixture-" not in path.read_bytes(), "credentials persisted")
    print("local: two accounts, revoke, wrong account, restart, 1 login / 10 checks, changed revision and 200 held")


def rejected_refresh(p, server):
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)
    server.ignore = False
    with p.worker():
        for owner in ("A", "B"):
            server.account = owner
            require("account" in site(p, "login", alias=owner), owner)
        listing = site(p, "list", account=1)
        server.metadata_error = 401
        result = site(p, "get", account=1, indices=[0], page=listing["page"], folder=str(p.folder))
        require(result == {"error": "login"}, result)
        server.metadata_error = None
        for code, reason in ((503, "temporarily_unavailable"), (400, "invalid_client"), (400, "invalid_grant")):
            server.refresh_error = (code, reason)
            result = site(p, "resume", account=1)
            access = [item["access"] for item in site(p, "accounts")["accounts"]]
            require(result == {"error": "login"} and access == [reason != "invalid_grant", True],
                    (code, reason, result, access))
        server.refresh_error = None
        server.account = "A"
        require(site(p, "login", account=1)["account"] == 1, "reconnect")
        require(site(p, "accounts")["accounts"][0]["access"], "login did not restore access")
        p.quit()
    print("local: 401, refresh 503 retains access, invalid_grant clears only A, login restores A")


def recheck_queue(p, server, action):
    folder = p.folder / action
    folder.mkdir()
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)
    server.stall = True
    server.gate.clear()
    server.calls.clear()
    with p.worker():
        p.client("--control", "0", data=b'{"downloads":1}')
        site(p, "login", alias="Work")
        listing = site(p, "list", account=1)
        result = site(p, "get", account=1, indices=[0, 1, 2], page=listing["page"], folder=str(folder))
        require([item["status"] for item in result["jobs"]] == ["started"] * 3, result)
        until(lambda: p.query("SELECT progress FROM downloads WHERE id=1") == [(1048576,)], "first receipt")
        require(p.query("SELECT count(*) FROM downloads WHERE state='queued'") == [(2,)], "queue")
        server.changed = {"id:1"}
        server.checks.clear()
        server.metadata_gate.clear()
        ticket = call(p, action, account=1)
        until(lambda: server.checks == ["id:1"], "pending recheck")
        server.stall = False
        server.gate.set()
        until(lambda: (folder / "sample0.bin").exists(), "slot freed")
        server.metadata_gate.set()
        result = poll(p, ticket)
        until(lambda: (folder / "sample2.bin").exists(), "matching revision")
        ranges = [x for x in server.calls if x[0] == "id:1"]
        state = p.query("SELECT state,reason,progress FROM downloads WHERE id=2")
        require(not ranges and state == [("waiting", "changed", 0)] and not (folder / "sample1.bin").exists(),
                (action, result, ranges, state))
        require([item["status"] for item in result["jobs"]] == ["changed", "started"], result)
        require((folder / "sample2.bin").read_bytes() == BODY, "matching bytes")
        p.quit()
    server.changed.clear()
    print("local:", action, "queued revision changed, zero ranges, matched file published")


def navigation(p, server):
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)
    server.account = "A"
    server.ignore = False
    with p.worker():
        site(p, "login", alias="A")
        server.account = "B"
        site(p, "login", alias="B")
        server.account = "A"
        server.nested = True
        root = site(p, "list", account=1)
        require(root["entries"] == [{"name": "Folder", "folder": True}], root)
        first = site(p, "list", account=1, page=root["page"], index=0)
        require(first["more"] and first["entries"][0]["name"] == "sample8.bin", first)
        last = site(p, "list", account=1, page=first["page"])
        require(not last["more"] and last["entries"][0]["name"] == "sample9.bin", last)
        require(site(p, "get", account=1, indices=[0], page=first["page"],
                     folder=str(p.folder)).get("error") == "stale", "stale selection")
        for account, expected in ((2, "stale"), (1, None)):
            result = site(p, "get", account=account, indices=[0], page=last["page"], folder=str(p.folder))
            require(result.get("error") == expected, result)
        target = p.folder / "sample9.bin"
        until(target.exists, "continued file")
        require(target.read_bytes() == BODY and p.query("SELECT account FROM downloads") == [(1,)],
                "continued file or account")
        server.nested = False
        p.quit()
    print("local: folder by ID, cursor, stale and cross-account selections rejected, bytes verified")


def empty_files(p, server):
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)
    server.empty = True
    server.calls.clear()
    server.checks.clear()
    with p.worker():
        site(p, "login", alias="A")
        listing = site(p, "list", account=1)
        result = site(p, "get", account=1, indices=[0, 1], page=listing["page"], folder=str(p.folder))
        require([job["status"] for job in result["jobs"]] == ["started", "started"], result)
        until(lambda: p.query("SELECT state,reason FROM downloads ORDER BY id")
              == [("done", None), ("waiting", "read")], "empty file verification")
        require(server.checks == ["id:12", "id:13"] and not server.calls, "empty metadata only")
        require((p.folder / "empty12.bin").read_bytes() == b"" and
                not (p.folder / "empty13.bin").exists(), "empty hash check")
        p.quit()
    server.empty = False
    print("local: empty file verified, wrong hash held, metadata only, zero ranges")


def interrupted(p, server):
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)
    server.ignore = False
    server.stall = True
    server.gate.clear()
    with p.worker():
        site(p, "login", alias="Work")
        listing = site(p, "list", account=1)
        require("invalid" in p.client("--save", "1", data=b"synthetic", ok=False), "generic save")
        result = site(p, "get", account=1, indices=[0], page=listing["page"], folder=str(p.folder))
        require(result["jobs"][0]["status"] == "started", result)
        until(lambda: p.query("SELECT progress FROM downloads") == [(1048576,)], "first receipt")
        require(site(p, "disconnect", account=1).get("disconnected"), "disconnect")
        server.stall = False
        server.gate.set()
        require(site(p, "resume", account=1).get("error") == "login", "unauthorized resume")
        require(p.query("SELECT state,progress FROM downloads") == [("waiting", 1048576)], "partial")
        server.calls.clear()
        statuses = []
        for code in (403, 429, 503):
            server.metadata_error = code
            result = site(p, "login" if code == 403 else "resume", account=1)
            state = p.query("SELECT state,reason,progress FROM downloads")
            status = result["jobs"][0]["status"]
            statuses.append(status)
            require(state == [("waiting", status, 1048576)] and not server.calls, (code, result, state))
        require(statuses == ["denied", "unavailable", "unavailable"], statuses)
        print("local: get_metadata 403, 429, 503", statuses, "zero ranges, prefix retained")
        server.metadata_error = None
        part = p.root / "work" / p.query("SELECT name FROM downloads")[0][0]
        prefix = part.read_bytes()
        receipts = p.query("SELECT * FROM segments")
        require(prefix == BODY[:1048576] and receipts, "first receipt bytes")
        for fault in ("range", "total", "encoding", "metadata"):
            server.invalid = fault
            server.calls.clear()
            result = site(p, "resume", account=1)
            until(lambda: server.calls and p.query("SELECT state,progress FROM downloads")
                  == [("waiting", 1048576)], (fault, result))
            require(part.read_bytes() == prefix and p.query("SELECT * FROM segments") == receipts,
                    (fault, "partial changed"))
            require(not (p.folder / "sample0.bin").exists(), "bad 206 published")
            print("local: rejected 206", fault, "prefix and receipts retained")
        server.invalid = None
        server.calls.clear()
        site(p, "resume", account=1)
        until(lambda: (p.folder / "sample0.bin").exists(), "reconnected")
        require((p.folder / "sample0.bin").read_bytes() == BODY, "bad resume")
        require(min(start for _, start, _ in server.calls) == 1048576, "prefix repeated")
        server.corrupt = True
        listing = site(p, "list", account=1)
        site(p, "get", account=1, indices=[1], page=listing["page"], folder=str(p.folder))
        until(lambda: p.query("SELECT reason FROM downloads WHERE id=2") == [("read",)], "bad hash")
        require(not (p.folder / "sample1.bin").exists(), "bad publication")
        p.quit()
    print("local: active disconnect, receipt retained, generic save rejected, corrupt content held")


def large(p, server):
    # Seed a sparse, durable prefix. The suffix takes the real loopback,
    # pwrite, fsync, checkpoint, full readback and publication paths.
    p.env["BDSM_TEST_SITE_PORT"] = str(server.server_port)
    server.expired = {"id:0"}
    with p.worker():
        require(site(p, "login", alias="Synthetic")["account"] == 1, "login")
        listing = site(p, "list", account=1)
        site(p, "get", account=1, indices=[0], page=listing["page"], folder=str(p.folder))
        until(lambda: p.query("SELECT reason FROM downloads") == [("login",)], "hold")
        p.quit()
    part = p.root / "work" / p.query("SELECT name FROM downloads")[0][0]
    with part.open("r+b") as stream:
        stream.truncate(PREFIX)
        os.fsync(stream.fileno())
    chunk = 1024 * 1024
    digest = hashlib.sha256(ZERO[:chunk]).hexdigest()
    with closing(sqlite3.connect(p.db)) as db, db:
        db.executemany("INSERT INTO segments VALUES(1,?,?,?)",
                       ((start, chunk, digest) for start in range(0, PREFIX - chunk + 1, chunk)))
        last = PREFIX % chunk
        db.execute("INSERT INTO segments VALUES(1,?,?,?)",
                   (PREFIX - last, last, hashlib.sha256(ZERO[:last]).hexdigest()))
        db.execute("UPDATE downloads SET length=?,progress=?,validator='v1'", (PREFIX, PREFIX))
    server.calls.clear()
    server.expired.clear()
    server.changed = {"id:0"}
    print("local: sparse prefix flushed", PREFIX)
    with p.worker(wait=False) as child:
        for _ in range(600):
            require(child.poll() is None, "worker exited")
            try:
                if b"mode=ready" in p.request(b"1 status\n"):
                    break
            except (ConnectionRefusedError, FileNotFoundError):
                pass
            time.sleep(.5)
        else:
            raise AssertionError("large recovery")
        result = site(p, "login", account=1)
        require(result["jobs"][0]["status"] == "changed" and not server.calls and
                part.stat().st_size == PREFIX, "changed revision")
        print("local: changed revision, zero requests, prefix retained")
        server.changed.clear()
        ticket = call(p, "resume", account=1)
        require("ticket" in ticket, ticket)
        for n in range(1800):
            require(child.poll() is None, "worker stopped")
            state = p.query("SELECT state,progress,reason FROM downloads")[0]
            if n % 30 == 0:
                print(n, state, len(server.calls))
            if state[0] == "done":
                break
            time.sleep(1)
        require(state[:2] == ("done", TOTAL), state)
        p.quit()
    offset = PREFIX
    for key, start, end in sorted(server.calls):
        require(key == "id:0" and start == offset and end >= start, "repeated or missing bytes")
        offset = end + 1
    require(offset == TOTAL and (p.folder / "zero.bin").stat().st_size == TOTAL, "size")
    require(p.query("SELECT content_hash FROM dropbox_files") == [(LARGE_HASH,)], "hash")
    print("local: exact suffix", offset - PREFIX, "ranges", len(server.calls), "hash", LARGE_HASH)


def migration(folder):
    for point in ("site-marker", "site-commit"):
        p = Profile(folder, point)
        with p.worker():
            p.quit()
        with closing(sqlite3.connect(p.db)) as db, db:
            db.executescript("DROP TABLE dropbox_files; DROP TABLE dropbox_accounts;"
                             "UPDATE queue_policy SET downloads=7; PRAGMA user_version=4;")
        with p.worker(stop=point, wait=False) as child:
            kill_stopped(child)
        with closing(sqlite3.connect((p.root / "bdsm.v4.sqlite").as_uri() + "?mode=ro", uri=True)) as db:
            require(db.execute("PRAGMA user_version").fetchone() == (4,), point)
        with p.worker():
            require(p.query("PRAGMA user_version") == [(5,)] and not (p.root / "site.pending").exists(), point)
            require(p.query("SELECT downloads FROM queue_policy") == [(7,)], "queue policy lost")
            p.integrity()
            p.quit()
    print("local: interrupted v4 migration retained queue policy")


def main():
    with tempfile.TemporaryDirectory(dir="/tmp") as tmp, SiteServer(("127.0.0.1", 0), Service) as server:
        folder = Path(tmp).resolve()
        subprocess.run(["blood", "build", "bdsm.main", "-o", folder / "bdsm"], cwd=ROOT, check=True)
        server.account = "A"
        server.changed, server.expired = set(), set()
        server.metadata_error = server.refresh_error = None
        server.nested = False
        server.empty = False
        server.invalid = None
        server.logins = 0
        server.revoked = []
        server.calls, server.checks = [], []
        server.ignore = server.stall = server.corrupt = False
        server.gate = threading.Event()
        server.metadata_gate = threading.Event()
        server.metadata_gate.set()
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            (large if LARGE else exercise)(Profile(folder, "profile"), server)
            if not LARGE:
                migration(folder)
                subprocess.run(["clang", "-fobjc-arc", "-Wl,-dead_strip", "-framework", "Foundation",
                                "-framework", "Security", "-lcurl", "tests/macos/site_callback.m",
                                "-o", folder / "callback"], cwd=ROOT, check=True)
                subprocess.run([folder / "callback"], cwd=folder, check=True, timeout=10,
                               env=dict(os.environ, BDSM_DROPBOX_APP_KEY="synthetic"))
                print("local: callback listener and production lock")
                rejected_refresh(Profile(folder, "refresh"), server)
                for action in ("login", "resume"):
                    recheck_queue(Profile(folder, "queue-" + action), server, action)
                navigation(Profile(folder, "navigation"), server)
                empty_files(Profile(folder, "empty"), server)
                interrupted(Profile(folder, "interrupted"), server)
        finally:
            server.shutdown()


if __name__ == "__main__":
    main()
