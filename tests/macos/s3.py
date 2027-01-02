"""Isolated, synthetic MinIO acceptance exercise for the reference adapter."""
import argparse
import hashlib
import http.client
import http.server
import threading
import json
import os
from pathlib import Path
import secrets
import signal
import socket
import subprocess
import tempfile
import time
import urllib.request
import urllib.parse
import uuid
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "providers/s3"
MIB = 1 << 20


def build(root, qualification=False, *, btfs_sources=()):
    subprocess.run(["blood", "build", "probe.main", "-o", root / "policy"], cwd=ROOT, check=True)
    subprocess.run(["clang", "-Wall", "-Wextra", "-Werror", "-c", SRC / "Transport.c",
                    "-o", root / "http.o"], check=True)
    btfs_flags = ["-O", "-D", "BTFS_S3"] if btfs_sources else []
    subprocess.run(["swiftc", *btfs_flags, "-D", "SERVER_S3", *(["-D", "S3_QUALIFICATION"] if qualification else []), "-warnings-as-errors", "-import-objc-header", SRC / "Transport.h",
                    *btfs_sources, *sorted(SRC.glob("*.swift")), SRC.parent / "copy/PrivateStore.swift",
                    SRC.parent / "copy/ServerCopy.swift", SRC.parent / "copy/S3Copy.swift", ROOT / "tests/macos/S3Probe.swift",
                    root / "http.o", "-lcurl", "-o", root / "probe"], check=True)


def exercise(root, origin, env, btfs=False):
    bucket = "scope-" + uuid.uuid4().hex
    observed = int(time.time())
    profile = dict(observed=observed, expires=observed+3600,
                   account="synthetic", revision="1", origin=origin, bucket=bucket, region="us-east-1",
                   virtual=False, versioned=True, conditional=True, partSHA256=False, emptyPart=True,
                   minimum=5*MIB, maximum=5*1024*MIB, count=10000, prefix="test/")
    (root / "profile").write_text(json.dumps(profile))

    def setup(path, body=b"", method="PUT"):
        config = 'user = "{}:{}"\n'.format(env["S3_TEST_ACCESS"], env["S3_TEST_SECRET"])
        payload = root / "fixture"
        payload.write_bytes(body)
        return subprocess.run(["/usr/bin/curl", "-q", "-fsS", "--noproxy", "*", "-K", "-",
                               "--aws-sigv4", "aws:amz:us-east-1:s3", "-X", method,
                               "-H", "x-amz-content-sha256: " + hashlib.sha256(body).hexdigest(),
                               "--data-binary", "@" + str(payload), origin + "/" + bucket + path],
                              input=config.encode(), stdout=subprocess.PIPE, check=True).stdout

    def run(command, expected="read", code=0, folder=root, **flags):
        result = subprocess.run([root / "probe", command], cwd=folder, env=dict(env, **flags),
                                capture_output=True, text=True, timeout=600)
        if result.returncode != code or result.stdout.strip() != expected:
            raise AssertionError((command, result.returncode, result.stdout[:100]))

    (root / "profile").write_text(json.dumps(dict(profile, origin="https://bucket.invalid")))
    run("read", "denied", 2)
    (root / "profile").write_text(json.dumps(profile))
    setup("/")
    if btfs:
        unversioned = root / "unversioned"
        unversioned.mkdir(mode=0o700)
        (unversioned / "profile").write_text(json.dumps(dict(profile, versioned=False, prefix="plain/")))
        setup("/plain/sample", b"plain")
        run("listOnly", "listed", folder=unversioned, DENY="1")
        run("read", folder=unversioned)
        if (unversioned / "copy").read_bytes() != b"plain":
            raise AssertionError("unversioned download")
        print("BTFS list-only and unversioned conditional download OK", flush=True)
    setup("/?versioning=", b'<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/">'
          b'<Status>Enabled</Status></VersioningConfiguration>')
    sample = secrets.token_bytes(65537)
    setup("/test/sample", sample)
    run("read", "denied", 2, DENY="1")
    run("read")
    run("read", "conflict", 2)
    if (root / "copy").read_bytes() != sample:
        raise AssertionError("download mismatch")
    print("MinIO list, read 65537 bytes, denied access and exclusive publication OK", flush=True)

    source = root / "source"
    source.write_bytes(secrets.token_bytes(16*MIB+17))
    events = root / "events"
    events.touch()
    run("upload", "", -signal.SIGKILL, STOP="part2")
    run("upload", "", -signal.SIGKILL, STOP="response")
    run("upload", "verified")
    journal = root / "upload.json"
    proof = journal.read_bytes()
    run("upload", "verified")
    if journal.read_bytes() != proof:
        raise AssertionError("second adoption")
    recorded = json.loads(proof)["proof"]
    if hashlib.sha256(source.read_bytes()).hexdigest() != recorded["observed"]:
        raise AssertionError("remote SHA256")
    log = events.read_text().splitlines()
    if [x for x in log if x.startswith("part")] != ["part1", "part2", "part3"] or log.count("page") != 5:
        raise AssertionError(log)
    history = ET.fromstring(setup("/?prefix=test%2Fresult&versions=", method="GET"))
    versions = history.findall("{*}Version")
    if len(versions) != 1 or versions[0].findtext("{*}VersionId") != recorded["version"] or log.count("response") != 1:
        raise AssertionError("duplicate version")
    print("MinIO 3 parts, 5 pages, two SIGKILLs, one completion, one version, SHA256 OK")

    def job(name, size, **options):
        folder = root / name
        folder.mkdir(mode=0o700)
        (folder / "profile").write_text(json.dumps(dict(profile, prefix=name + "/", **options)))
        (folder / "events").touch()
        with (folder / "source").open("wb") as stream:
            stream.truncate(size)
        return folder

    normal = job("normal", 8*MIB+1, partSHA256=True)
    run("upload", "unverified", folder=normal, WEAK="1")
    run("upload", "verified", folder=normal)
    journal = normal / "upload.json"
    saved = journal.read_bytes()
    record = json.loads(saved)
    changes = {
        "observed": "0" * 64, "expected": "1" * 64, "operation": str(uuid.uuid4()),
        "key": "normal/other", "version": "other", "bytes": 1, "method": "size",
        "algorithm": "MD5", "scope": "part", "utc": 0, "result": "isolated",
    }
    for field, value in changes.items():
        altered = dict(record, proof=dict(record["proof"], **{field: value}))
        journal.write_text(json.dumps(altered))
        run("upload", "held", 2, folder=normal)
        if json.loads(journal.read_text()) != altered:
            raise AssertionError("rewritten proof " + field)
    journal.write_bytes(saved)
    run("upload", "verified", folder=normal)
    if journal.read_bytes() != saved or (normal / "events").read_text().splitlines().count("response") != 1:
        raise AssertionError("terminal replay")
    print("MinIO SHA256 parts, explicit readback and terminal proof validation OK", flush=True)
    pending = job("pending", 8*MIB+1, partSHA256=True)
    run("upload", "", -signal.SIGKILL, folder=pending, STOP="ack1")
    path = pending / "upload.json"
    original = path.read_bytes()
    for checksum in (None, "A" * 43 + "="):
        altered = json.loads(original)
        altered["parts"]["1"]["checksum"] = checksum
        path.write_text(json.dumps(altered))
        run("upload", "held", 2, folder=pending)
        if json.loads(path.read_text()) != altered:
            raise AssertionError("adopted part without matching checksum")
    path.write_bytes(original)
    run("upload", "", -signal.SIGKILL, folder=pending, STOP="ack2")
    if not json.loads(path.read_text())["parts"]["1"].get("tag"):
        raise AssertionError("recovered ETag missing before restart")
    run("upload", "verified", folder=pending)
    log = (pending / "events").read_text().splitlines()
    if [event for event in log if event.startswith("ack")] != ["ack1", "ack2"]:
        raise AssertionError("duplicate PUT after lost acknowledgement")
    print("MinIO lost ack, matching SHA256, no duplicate PUT, missing and wrong checksum held OK", flush=True)
    empty = job("empty", 0)
    run("upload", "verified", folder=empty)
    for name, stop in [("cancelled", "part1"), ("changed", "part1"), ("ack", "ack1"),
                       ("intent", "intent"), ("tampered", "part1"), ("stale", "part1")]:
        case = job(name, 4096)
        run("upload", "", -signal.SIGKILL, folder=case, STOP=stop)
        if name == "cancelled":
            run("upload", "held", 2, folder=case, CANCEL="1")
        if name == "changed":
            (case / "source").write_bytes(bytes(4095) + b"!")
        if name == "tampered":
            path = case / "upload.json"
            data = json.loads(path.read_text())
            data["parts"]["1"]["tag"] = "wrong"
            path.write_text(json.dumps(data))
        if name == "stale":
            path = case / "profile"
            data = json.loads(path.read_text())
            data["revision"] = "2"
            path.write_text(json.dumps(data))
        run("upload", "held", 2, folder=case)
        if "response" in (case / "events").read_text():
            raise AssertionError("unsafe completion")
    replace = job("replace", 8*MIB+1)
    run("upload", "", -signal.SIGKILL, folder=replace, STOP="part1")
    run("abortFixture", "aborted", folder=replace)
    run("upload", "verified", folder=replace)
    if (replace / "events").read_text().splitlines().count("part1") != 2:
        raise AssertionError("old coverage reused")
    conflict = job("conflict", 64)
    run("upload", "", -signal.SIGKILL, folder=conflict, STOP="part1")
    setup("/conflict/result", b"foreign")
    run("upload", "conflict", 2, folder=conflict)
    if setup("/conflict/result", method="GET") != b"foreign":
        raise AssertionError("overwritten")
    print("MinIO empty, cancellation, source, lost ack, intent, journal, profile, replacement and conflict OK", flush=True)
    # Preserve the signed Host. Never log request paths, headers or bodies.
    class Relay(http.server.BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, *args):
            pass

        def forward(self):
            self.server.requests += 1
            self.close_connection = True
            data = self.rfile.read(int(self.headers.get("Content-Length", "0")))
            if self.command == "PUT":
                self.server.puts += 1
            complete = self.command == "POST" and "uploadId=" in self.path
            if complete:
                self.server.completions += 1
                if fault == "race":
                    setup("/race/result", b"another writer")
            upstream = http.client.HTTPConnection("127.0.0.1", urllib.parse.urlsplit(origin).port, timeout=15)
            try:
                upstream.request(self.command, self.path, data, dict(self.headers))
                response = upstream.getresponse()
                body = response.read()
                if complete:
                    self.server.status = response.status
                    if fault == "drop":
                        return
                    if fault == "error":
                        body = b"<Error><Code>InternalError</Code></Error>"
                    if fault == "short":
                        body = b"<CompleteMultipartUploadResult>"
                if fault == "missing" and self.command == "GET" and "uploadId=" in self.path and not self.server.hidden:
                    page = ET.fromstring(body)
                    for part in page.findall("{*}Part"):
                        if part.findtext("{*}PartNumber") == "2":
                            page.remove(part)
                            body = ET.tostring(page)
                            self.server.hidden = True
                if fault == "corrupt" and self.command == "GET" and "versionId=" in self.path:
                    body = bytes([body[0] ^ 1]) + body[1:]
                self.send_response_only(response.status)
                for field, value in response.getheaders():
                    if field.lower() not in ("connection", "transfer-encoding", "content-length"):
                        self.send_header(field, value)
                self.send_header("Content-Length", response.getheader("Content-Length") if self.command == "HEAD"
                                 else str(len(body)))
                self.send_header("Connection", "close")
                self.end_headers()
                self.wfile.write(body)
            finally:
                upstream.close()

        do_GET = do_HEAD = do_PUT = do_POST = forward

    for fault in ("expiry", "missing", "drop", "error", "short", "race", "corrupt"):
        with http.server.HTTPServer(("127.0.0.1", 0), Relay) as relay:
            relay.requests = 0
            relay.hidden = False
            relay.puts = 0
            relay.completions = 0
            relay.status = None
            listener = threading.Thread(target=relay.serve_forever, args=(.03,), daemon=True)
            listener.start()
            try:
                address = "http://127.0.0.1:" + str(relay.server_port)
                if fault == "expiry":
                    case = job(fault, 8*MIB+1, origin=address)
                    path = case / "upload.json"
                    run("upload", "denied", 2, folder=case, TEST_NOW=str(observed-1))
                    if relay.requests or path.exists():
                        raise AssertionError("future profile used")
                    run("upload", "", -signal.SIGKILL, folder=case, STOP="part1", TEST_NOW=str(observed))
                    saved = path.read_bytes()
                    recorded = json.loads(saved)["profile"]
                    if recorded["observed"] != observed or recorded["expires"] != profile["expires"]:
                        raise AssertionError("profile validity missing from journal")
                    requests = relay.requests
                    run("upload", "denied", 2, folder=case, TEST_NOW=str(profile["expires"]))
                    if relay.requests != requests or path.read_bytes() != saved:
                        raise AssertionError("expired profile caused an effect on restart")
                    print("MinIO future and expired profiles denied before network, unchanged journal OK", flush=True)
                    continue
                if fault == "missing":
                    case = job(fault, 8*MIB+1, origin=address)
                    run("upload", "", -signal.SIGKILL, folder=case, STOP="part2")
                    path = case / "upload.json"
                    saved = path.read_bytes()
                    if not json.loads(saved)["parts"]["2"].get("tag") or relay.puts != 2:
                        raise AssertionError("second part not acknowledged")
                    run("upload", "held", 2, folder=case)
                    if not relay.hidden or relay.puts != 2 or relay.completions or path.read_bytes() != saved:
                        raise AssertionError("missing acknowledged part caused a mutation")
                    print("MinIO missing acknowledged part held, no PUT or completion OK", flush=True)
                    continue
                case = job(fault, 12345, origin=address)
                if fault == "race":
                    run("upload", "conflict", 2, folder=case)
                    if relay.status != 412 or setup("/race/result", method="GET") != b"another writer":
                        raise AssertionError("conditional completion")
                elif fault == "corrupt":
                    run("upload", "isolated", folder=case)
                    run("upload", "isolated", folder=case)
                else:
                    run("upload", "held", 2, folder=case)
                    if relay.status != 200 or json.loads((case / "upload.json").read_text())["phase"] != "intent":
                        raise AssertionError("ambiguous completion")
                    run("upload", "held", 2, folder=case, WEAK="1")
                    run("upload", "verified", folder=case)
                    run("upload", "verified", folder=case)
                history = ET.fromstring(setup("/?prefix=" + fault + "%2Fresult&versions=", method="GET"))
                if (relay.completions != 1 or len(history.findall("{*}Version")) != 1
                        or history.findall("{*}DeleteMarker")):
                    raise AssertionError("publication count")
            finally:
                relay.shutdown()
                listener.join()
    print("MinIO wire loss, embedded error, truncated XML, competing writer 412, changed byte OK", flush=True)
    # Exercise the same sandbox entry points without any external credentials.
    sandbox(root, profile, env, hashlib.sha256(sample).hexdigest(), "minio")

    if os.environ.get("S3_LARGE"):
        large = job("large", 4*1024*MIB+1)
        run("upload", "", -signal.SIGKILL, folder=large, STOP="part2", PAGE="100")
        run("upload", "", -signal.SIGKILL, folder=large, STOP="response", PAGE="100")
        run("upload", "verified", folder=large)
        record = json.loads((large / "upload.json").read_text())
        log = (large / "events").read_text().splitlines()
        expected = hashlib.sha256()
        block = bytes(MIB)
        for _ in range(4096):
            expected.update(block)
        expected.update(bytes(1))
        if (record["proof"]["observed"] != expected.hexdigest()
                or [x for x in log if x.startswith("part")] != ["part" + str(i) for i in range(1, 514)]
                or log.count("response") != 1):
            raise AssertionError("large restart")
        print("MinIO 4294967297 bytes, 513 unique parts, 1 completion, SHA256 OK", flush=True)


def sandbox(root, profile, env, sample_hash, provider):
    """Preseeded random prefix in a dedicated sandbox. Never change bucket settings."""
    folder = root / "sandbox"
    folder.mkdir(mode=0o700)
    (folder / "profile").write_text(json.dumps(profile))

    def invoke(command, result, code=0, **extra):
        child = subprocess.run([root / "probe", command], cwd=folder,
                               env=dict(env, **extra), capture_output=True, timeout=1800)
        if child.returncode != code or child.stdout.strip() != result.encode():
            raise AssertionError((provider, command, child.returncode))

    invoke("read", "read")
    if hashlib.sha256((folder / "copy").read_bytes()).hexdigest() != sample_hash:
        raise AssertionError("seed mismatch")
    print(provider, "sandbox list and read OK", flush=True)
    if provider == "r2":
        return
    profile = dict(profile, prefix=profile["prefix"] + uuid.uuid4().hex + "/")
    (folder / "profile").write_text(json.dumps(profile))
    (folder / "events").touch()
    with (folder / "source").open("wb") as stream:
        stream.truncate((4*1024*MIB if provider == "aws" else 16*MIB) + 1)
    invoke("upload", "", -signal.SIGKILL, STOP="part2", PAGE="100")
    invoke("upload", "", -signal.SIGKILL, STOP="response", PAGE="100")
    invoke("upload", "verified")
    saved = (folder / "upload.json").read_bytes()
    invoke("upload", "verified")
    record = json.loads(saved)
    events = (folder / "events").read_text().splitlines()
    with (folder / "source").open("rb") as stream:
        expected = hashlib.sha256()
        for block in iter(lambda: stream.read(MIB), b""):
            expected.update(block)
    if (saved != (folder / "upload.json").read_bytes() or events.count("response") != 1
            or record["proof"]["observed"] != expected.hexdigest()
            or [e for e in events if e.startswith("part")] != [
                "part" + str(n) for n in range(1, 1 + len(record["parts"]))]):
        raise AssertionError("restart or adoption")
    # A new job targeting that same key must stop before initiating an upload.
    (folder / "upload.json").rename(folder / "original.json")
    invoke("upload", "conflict", 2)
    print(provider, "sandbox restart, SHA256, single version, conflict OK", flush=True)


def external(root, provider):
    import re
    p = json.loads(Path(os.environ["S3_TEST_PROFILE"]).read_text())
    if (p.get("purpose") != "isolated-synthetic-018" or p.get("provider") != provider
            or not re.fullmatch("scope018/[a-f0-9]{32}/", p["prefix"])
            or not re.fullmatch("[a-f0-9]{64}", p["sampleSHA256"])):
        raise ValueError("dedicated synthetic profile required")
    if (type(p.get("observed")) is not int or type(p.get("expires")) is not int
            or not p["observed"] <= time.time() < p["expires"]):
        raise ValueError("current capability timestamps required in Unix seconds")
    aws = provider == "aws"
    if aws and not re.fullmatch("[a-z0-9-]+", p["region"]):
        raise ValueError("invalid region")
    if not aws and not re.fullmatch("[a-f0-9]{32}", p["account"]):
        raise ValueError("invalid R2 sandbox")
    origin = ("https://s3." + p["region"] + ".amazonaws.com" if aws
              else "https://" + p["account"] + ".r2.cloudflarestorage.com")
    profile = dict(observed=p["observed"], expires=p["expires"],
                   account=p["account"], revision="1", origin=origin, bucket=p["bucket"],
                   region=p["region"] if aws else "auto", virtual=aws, versioned=aws,
                   conditional=aws, partSHA256=aws, emptyPart=False, minimum=5*MIB,
                   maximum=5*1024*MIB, count=10000, prefix=p["prefix"])
    env = {name: os.environ[name] for name in ("S3_TEST_ACCESS", "S3_TEST_SECRET")}
    if aws:
        env["S3_TEST_TOKEN"] = os.environ["S3_TEST_TOKEN"]
    sandbox(root, profile, env, p["sampleSHA256"], provider)


def local(root, exercise=exercise):
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        address = "127.0.0.1:" + str(listener.getsockname()[1])
    origin = "http://" + address
    env = dict(PATH="/usr/bin:/bin", HOME=str(root), S3_TEST_ACCESS=secrets.token_hex(10),
               S3_TEST_SECRET=secrets.token_hex(20))
    service = subprocess.Popen([os.environ.get("MINIO_BIN", "minio"), "server", "--address",
                                address, root / "store"], cwd=root, stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, env=dict(PATH=os.environ["PATH"], HOME=str(root),
                               MINIO_ROOT_USER=env["S3_TEST_ACCESS"], MINIO_ROOT_PASSWORD=env["S3_TEST_SECRET"],
                               MINIO_BROWSER="off"))
    try:
        for _ in range(150):
            try:
                with urllib.request.urlopen(origin + "/minio/health/ready", timeout=1) as r:
                    if r.status == 200:
                        break
            except OSError:
                time.sleep(.1)
        else:
            raise RuntimeError("MinIO unavailable")
        exercise(root, origin, env)
    finally:
        service.terminate()
        service.wait(timeout=15)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--sandbox", choices=["aws", "r2"])
    options = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        build(directory, bool(options.sandbox))
        if options.sandbox:
            external(directory, options.sandbox)
        else:
            local(directory)
