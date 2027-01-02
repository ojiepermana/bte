"""Synthetic P2 service contracts. No account, external network or product activation."""
import fcntl
import hashlib
import http.server
import json
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import threading
from urllib.parse import parse_qs, urlsplit

ROOT = Path(__file__).resolve().parents[2]
SAMPLE = bytes(range(256)) * 257
SERVICES = ("swift", "sharepoint", "box", "mega")


def build(root):
    sources = sorted((ROOT / "providers/p2").glob("*.swift"))
    subprocess.run(["blood", "build", "probe.main", "-o", root / "policy"], cwd=ROOT, check=True)
    swift = ["swiftc", "-warnings-as-errors", "-module-cache-path", root / "modules"]
    subprocess.run([*swift, "-typecheck", *sources], check=True)
    subprocess.run([*swift, "-D", "BTE_LOCAL_QUALIFICATION", *sources, ROOT / "tests/macos/P2Probe.swift",
                    "-o", root / "probe"], check=True)


class Fixture(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, value, status=200):
        if not isinstance(value, bytes):
            value = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(value)))
        self.end_headers()
        self.wfile.write(value)

    def record(self, name):
        s = self.server
        item = dict(name=name, id=name + "ID", size=len(s.objects[name]))
        if s.service == "swift":
            return dict(name=name, bytes=item["size"], hash="hash", last_modified=s.version,
                        content_type="application/octet-stream")
        if s.service == "sharepoint":
            return dict(item, eTag=s.version, file={"hashes": {}})
        if s.service == "box":
            return dict(item, type="file", file_version={"id": s.version})
        return dict(name=name, size=item["size"], handle=item["id"], parent="root", fingerprint=s.version)

    def route(self):
        s = self.server
        s.requests += 1
        path = urlsplit(self.path)
        query = parse_qs(path.query)
        auth = self.headers.get("Authorization")
        if path.path.startswith("/download/"):
            assert not auth and s.service in ("box", "sharepoint")
            return self.send(s.objects[path.path.split("/")[-1]])
        if path.path == "/upload/session":
            assert not auth and s.service == "sharepoint"
        elif s.service == "swift":
            assert self.headers["X-Auth-Token"] == "synthetic"
        else:
            assert auth == "Bearer synthetic"
        if s.fault == "deny":
            return self.send({}, 403)
        root = {"swift": "/v1/account/root", "box": "/2.0/folders/root/items",
                "mega": "/nodes/root", "sharepoint": "/v1.0/drives/account/items/root/children"}[s.service]
        if self.command == "GET" and path.path == root:
            items = [self.record(n) for n in s.objects]
            if s.fault == "duplicate":
                items.append(items[0])
            if s.service == "sharepoint":
                if s.fault == "page":
                    return self.send({"value": items, "@odata.nextLink": "https://invalid.example/"})
                if "page" not in query:
                    return self.send({"value": items[:1], "@odata.nextLink": s.origin + root + "?page=2"})
                return self.send({"value": items[1:]})
            if s.service == "box":
                offset = int(query["offset"][0])
                return self.send(dict(entries=items[offset:offset+1], total_count=len(items)+(s.fault == "page"),
                                      offset=offset))
            if s.fault == "page":
                return self.send(b"[")
            if s.service == "swift":
                assert query == {"format": ["json"], "limit": ["257"]}
                if not items:
                    return self.send(b"", 204)
                if s.fault == "empty-body":
                    return self.send(b"")
            return self.send(items)
        if self.command in ("HEAD", "GET"):
            for name, data in s.objects.items():
                expected = {"swift": root + "/" + name, "mega": "/node/" + name + "ID",
                            "sharepoint": "/v1.0/drives/account/items/" + name + "ID/content",
                            "box": "/2.0/files/" + name + "ID/content"}[s.service]
                if path.path != expected:
                    continue
                if s.service == "swift":
                    assert self.headers["If-Match"] == "hash"
                if s.service == "box":
                    assert query == {"version": [s.version]}
                if self.command == "HEAD":
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(data)))
                    self.send_header("ETag", "other" if s.fault == "stale-head" else '"hash"')
                    if s.fault == "slo":
                        self.send_header("X-Static-Large-Object", "True")
                    if s.fault == "dlo":
                        self.send_header("X-Object-Manifest", "container/prefix")
                    if s.marker and name == "result":
                        self.send_header("X-Object-Meta-Operation", s.marker)
                    self.end_headers()
                    return
                if s.fault in ("redirect", "foreign-read"):
                    self.send_response(302)
                    origin = s.origin if s.fault == "redirect" else "https://invalid.example"
                    self.send_header("Location", origin + "/download/" + name)
                    self.end_headers()
                    return
                if s.fault == "change":
                    s.version = "v2"
                if s.fault == "corrupt":
                    data = bytes([data[0] ^ 1]) + data[1:]
                if s.fault == "oversize":
                    data = bytes(300000)
                return self.send(data)
            return self.send({}, 404)
        data = self.rfile.read(int(self.headers["Content-Length"]))
        if s.service == "sharepoint" and self.command == "POST":
            assert self.path == "/v1.0/drives/account/items/root:/result:/createUploadSession"
            assert json.loads(data)["item"] == {"name": "result", "@microsoft.graph.conflictBehavior": "fail"}
            if s.fault in ("cancel-session", "cancel-lost"):
                s.cancel_file.touch()
                if s.fault == "cancel-lost":
                    return
            return self.send({"uploadUrl": ("https://invalid.example" if s.fault == "foreign" else s.origin)
                              + "/upload/session"})
        if s.service == "sharepoint":
            assert self.command == "PUT" and self.path == "/upload/session"
            assert self.headers["Content-Range"] == f"bytes 0-{len(data)-1}/{len(data)}"
        elif s.service == "box":
            assert self.command == "POST" and self.path == "/2.0/files/content"
            boundary = self.headers["Content-Type"].split("boundary=")[1].encode()
            _, first, second, tail = data.split(b"--" + boundary)
            assert tail == b"--\r\n" and b'name="attributes"' in first and b'name="file"' in second
            assert json.loads(first.split(b"\r\n\r\n")[1]) == {"name": "result", "parent": {"id": "root"}}
            data = second.split(b"\r\n\r\n", 1)[1][:-2]
        elif s.service == "swift":
            assert self.command == "PUT" and self.path == root + "/result"
            assert self.headers["If-None-Match"] == "*"
            s.marker = self.headers["X-Object-Meta-Operation"]
        else:
            assert self.command == "POST" and self.path == root + "/result"
        s.attempts += 1
        if "result" in s.objects or s.fault == "race":
            return self.send({}, 409)
        assert data == SAMPLE
        s.objects["result"] = data
        if s.fault == "lost":
            return
        entry = self.record("result")
        if s.service == "box":
            entry = dict(entries=[entry], total_count=1)
        self.send(b"" if s.service == "swift" else entry, 201)

    do_GET = do_POST = do_PUT = do_HEAD = route


def exercise(root, s, service):
    s.service = service
    profile = dict(service=service, origin=s.origin, account="account", root="root", revision="r1")

    def job(case, fault=None):
        nonlocal folder
        folder = root / (service + "-" + case)
        folder.mkdir(mode=0o700)
        (folder / "source").write_bytes(SAMPLE)
        (folder / "profile").write_text(json.dumps(profile))
        s.fault, s.version, s.marker = fault, "v1", None
        s.requests = s.attempts = 0
        s.objects = {"other": b"other", "sample": SAMPLE}

    def run(action="publish", want="verified", *flags):
        result = subprocess.run([root / "probe", action, *flags], cwd=folder, capture_output=True,
                                env={}, text=True, timeout=30)
        code = -signal.SIGKILL if not want else 0 if want in ("verified", "0", "2", "isolated-write") else 2
        assert (result.returncode, result.stdout.strip()) == (code, want.split("-")[0]), (
            folder.name, action, flags, result.returncode, result.stdout, result.stderr[:100])

    folder = None
    job("access")
    for flag in ("expired", "shared", "list", "read", "create", "verify"):
        run("publish", "denied", flag)
    (folder / "profile").write_text(json.dumps(dict(profile, origin="https://invalid.example")))
    run("list", "denied")
    assert s.requests == 0
    job("read")
    run("list", "2", "read", "create")
    run("read", "verified", "create")
    assert (folder / "copy").read_bytes() == SAMPLE
    run("read", "held")
    for fault, result in [("page", "held"), ("duplicate", "conflict"), ("change", "held"),
                          ("deny", "denied"), ("corrupt", "isolated"), ("oversize", "held")]:
        job(fault, fault)
        run("read", result)
        assert not (folder / "copy").exists()
    if service in ("sharepoint", "box"):
        job("redirect", "redirect")
        run("read")
        assert (folder / "copy").read_bytes() == SAMPLE
        job("foreign-read", "foreign-read")
        run("read", "held")
    if service == "swift":
        job("empty")
        s.objects.clear()
        run("list", "0")
        run()
        assert s.attempts == 1 and s.objects == {"result": SAMPLE}
        for fault in ("slo", "dlo", "stale-head", "empty-body"):
            job(fault, fault)
            run("list", "held")
            run("read", "held")
            run("publish", "held")
            assert not s.attempts and not (folder / "copy").exists()
    job("blocked")
    with (folder / "writer").open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        run("publish", "held")
    assert s.requests == 0
    job("race", "race")
    run("publish", "conflict")
    run("publish", "held")
    assert s.attempts == 1
    if service == "sharepoint":
        job("foreign", "foreign")
        run("publish", "held")
        assert not s.attempts
        for fault, outcome in (("cancel-session", "cancelled"), ("cancel-lost", "held")):
            job(fault, fault)
            s.cancel_file = folder / "cancel"
            run("publish", outcome)
            assert s.attempts == 0 and "result" not in s.objects
            s.cancel_file.unlink()
            s.fault = None
            for _ in range(2):
                run("publish", outcome)
                assert json.loads((folder / "intent.json").read_text())["cancelled"]
                assert s.attempts == 0 and "result" not in s.objects
    job("cancel")
    run("publish", "cancelled", "cancel")
    run("publish", "cancelled")
    assert not s.attempts
    job("before")
    run("publish", "", "stop-before")
    run()
    assert s.attempts == 1
    job("intent")
    run("publish", "", "stop-intent")
    run("publish", "held")
    assert not s.attempts
    job("lost", "lost")
    run("publish", "held")
    s.fault = None
    if service == "swift":
        marker = s.marker
        s.marker = "foreign"
        run("publish", "held")
        s.marker = marker
        run("publish", "held", "shared")
    for _ in range(2):
        run("publish", "verified" if service == "swift" else "held")
    assert s.attempts == 1 and s.objects["result"] == SAMPLE
    job("receipt")
    run("publish", "", "stop-receipt")
    journal = folder / "intent.json"
    saved = json.loads(journal.read_text())
    journal.write_text(json.dumps(dict(saved, format=2)))
    run("publish", "held")
    journal.write_text(json.dumps(saved))
    for key in profile:
        (folder / "profile").write_text(json.dumps(dict(profile, **{key: "box" if key == "service" and
            service != "box" else "mega" if key == "service" else "different"})))
        run("publish", "held")
    (folder / "profile").write_text(json.dumps(profile))
    (folder / "source").write_bytes(SAMPLE[::-1])
    run("publish", "held")
    (folder / "source").write_bytes(SAMPLE)
    run("publish", "denied", "verify")
    s.version = "v2"
    run("publish", "conflict")
    s.version = "v1"
    run("publish", "verified", "cancel", "create")
    terminal = journal.read_bytes()
    run()
    evidence = json.loads(terminal)
    assert journal.read_bytes() == terminal and evidence["cancelled"] and s.attempts == 1
    assert evidence["proof"]["observed"] == hashlib.sha256(SAMPLE).hexdigest()
    assert b"synthetic" not in terminal and b"/upload/" not in terminal
    job("damage", "corrupt")
    run("publish", "isolated-write")
    run("publish", "isolated-write")
    assert s.attempts == 1 and json.loads((folder / "intent.json").read_text())["proof"]["result"] == "isolated"
    print(service, "AC1..AC4 local OK", flush=True)


if __name__ == "__main__":
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as tmp, http.server.HTTPServer(("127.0.0.1", 0), Fixture) as server:
        root = Path(tmp)
        build(root)
        server.origin = "http://127.0.0.1:" + str(server.server_port)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            for service in SERVICES:
                exercise(root, server, service)
        finally:
            server.shutdown()
            thread.join()
