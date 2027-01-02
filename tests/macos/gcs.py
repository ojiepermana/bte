"""Scope 020. Exercise real HTTP and process restarts against a private JSON API fixture."""
import argparse
import base64
import fcntl
import hashlib
import http.server
import json
import os
import re
from pathlib import Path
import secrets
import signal
import subprocess
import tempfile
import threading
import time
import traceback
import urllib.parse

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "providers/gcs"
BLOCK = 8 << 20
BUCKET = "scope-020"
PREFIX = "test/"
KEY = PREFIX + "a/../e\u0301+ %2F?#/雨"
COLLECTION = "/storage/v1/b/" + BUCKET + "/o"
START = "/upload" + COLLECTION
TOKEN = secrets.token_hex()
SESSION = secrets.token_hex()


def build(folder, qualification=False, *, btfs_sources=()):
    subprocess.run(["blood", "build", "probe.main", "-o", folder / "policy"], cwd=ROOT, check=True)
    subprocess.run(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-c", SRC / "Transport.c",
                    "-o", folder / "http.o"], check=True)
    btfs_flags = ["-O", "-D", "BTFS_GCS"] if btfs_sources else []
    subprocess.run(["swiftc", *btfs_flags, *(["-D", "GCS_QUALIFICATION"] if qualification else []),
                    "-module-cache-path", folder / "modules", "-warnings-as-errors",
                    "-import-objc-header", SRC / "Transport.h", *btfs_sources, *sorted(SRC.glob("*.swift")), SRC.parent / "copy/PrivateStore.swift",
                    SRC.parent / "copy/ServerCopy.swift", SRC.parent / "copy/GCSCopy.swift",
                    ROOT / "tests/macos/GCSProbe.swift", folder / "http.o", "-lcurl",
                    "-o", folder / ("qualify" if qualification else "probe")], check=True)


def check(ok, message):
    if not ok:
        raise AssertionError(message)


def entry(key, size=9, crc="4waSgw==", **extra):
    return dict(bucket=BUCKET, name=key, generation="9007199254740993", metageneration="2",
                size=str(size), crc32c=crc, **extra)


def fixture_crc(size):
    # Castagnoli reflected polynomial. Advance across sparse zeros in O(log n).
    def byte(state, value):
        state ^= value
        for _ in range(8):
            state = (state >> 1) ^ (0x82F63B78 if state & 1 else 0)
        return state

    def apply(matrix, state):
        result = 0
        for bit, column in enumerate(matrix):
            if state & (1 << bit):
                result ^= column
        return result

    state = 0xFFFFFFFF
    zeros = max(0, size - 9)
    matrix = [byte(1 << bit, 0) for bit in range(32)]
    while zeros:
        if zeros & 1:
            state = apply(matrix, state)
        matrix = [apply(matrix, column) for column in matrix]
        zeros >>= 1
    for value in b"123456789"[:size]:
        state = byte(state, value)
    return base64.b64encode((state ^ 0xFFFFFFFF).to_bytes(4, "big")).decode()


class Server(http.server.HTTPServer):
    def handle_error(self, request, address):
        self.job.failed = traceback.format_exc().replace(TOKEN, '[token]').replace(SESSION, '[session]')


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def respond(self, code, body=b"", **fields):
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        for name, value in fields.items():
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(body)

    def parse(self):
        self.job = self.server.job
        self.job.calls.append(self.command)
        if self.headers.get("Authorization") != "Bearer " + TOKEN:
            raise AssertionError("unexpected identity")
        url = urllib.parse.urlsplit(self.path)
        query = dict(urllib.parse.parse_qsl(url.query, strict_parsing=True)) if url.query else {}
        return url.path, query

    def do_GET(self):
        path, query = self.parse()
        j = self.job
        if j.fault == "forbidden":
            return self.respond(403, {"message": TOKEN})
        if path == COLLECTION:
            check(query["prefix"] == PREFIX, "wrong prefix")
            page = query.get("pageToken")
            alternate = entry(KEY.replace("e\u0301", "é"))
            first, last = (j.object, alternate) if getattr(j, "ordered", False) else (alternate, j.object)
            if page is None:
                return self.respond(200, dict(kind="storage#objects", items=[first],
                                              nextPageToken="opaque+/?="))
            check(page == "opaque+/?=", "page token changed")
            items = [last]
            if j.fault == "escape":
                items.append(entry("other/forbidden"))
            body = dict(kind="storage#objects", items=items)
            if j.fault == "cycle":
                body["nextPageToken"] = page
            return self.respond(200, body)
        check(path == COLLECTION + "/" + urllib.parse.quote(KEY, safe=""), "changed object bytes")
        if j.object is None:
            return self.respond(404, {"error": {"code": 404}})
        if j.reading:
            check(query["ifGenerationMatch"] == "9007199254740993", "missing generation")
        if query.get("ifGenerationMatch", j.object["generation"]) != j.object["generation"]:
            return self.respond(412)
        if query.get("alt") == "media":
            if j.fault == "redirect":
                return self.respond(302, Location=j.origin + "/redirected")
            if j.fault == "raced":
                j.object["generation"] = "11"
            data = b"123456788" if j.fault == "corrupt" else b"123456789"
            return self.respond(200, data, **{"x-goog-generation": query["ifGenerationMatch"]})
        return self.respond(200, j.object)

    def do_POST(self):
        path, query = self.parse()
        j = self.job
        check(path == START and query == dict(name=KEY, uploadType="resumable", ifGenerationMatch="0"),
              "unconditional create")
        check(self.headers["X-Upload-Content-Length"] == str(j.size), "size")
        metadata = json.loads(self.rfile.read(int(self.headers["Content-Length"])))["metadata"]
        intent = j.journal()
        check(intent["phase"] == "creating" and intent["operation"] == metadata["bteOperation"], "intent")
        if j.fault == "race-start":
            return self.respond(412)
        if j.fault == "lost-start":
            return
        j.operation = metadata["bteOperation"]
        location = j.origin + START + "?uploadType=resumable&upload_id=" + SESSION
        if j.fault == "cross":
            location = location.replace("127.0.0.1", "localhost")
        self.respond(200, Location=location)

    def do_PUT(self):
        path, query = self.parse()
        j = self.job
        check(path == START and query == dict(uploadType="resumable", upload_id=SESSION), "session changed")
        length = int(self.headers["Content-Length"])
        content = self.headers.get("Content-Range")
        if content == "bytes */" + str(j.size):
            j.statuses += 1
            check(length == 0, "status sent content")
            if j.fault in ("lost", "expired", "revoked"):
                return self.respond(dict(lost=404, expired=410, revoked=403)[j.fault], {"message": SESSION})
            if j.fault == "duplicate":
                self.send_response(308)
                self.send_header("Range", "bytes=0-0")
                self.send_header("Range", "bytes=0-1")
                self.end_headers()
                return
            if j.fault == "missing":
                return self.respond(308)
            if j.fault and j.fault.startswith("range:"):
                return self.respond(308, Range=j.fault[6:])
            if j.object:
                return self.respond(200, j.object)
            return self.respond(308, **({"Range": "bytes=0-" + str(j.offset - 1)} if j.offset else {}))

        if j.size:
            match = re.fullmatch(r"bytes (\d+)-(\d+)/(\d+)", content)
            check(match and tuple(map(int, match.groups())) == (j.offset, j.offset + length - 1, j.size),
                  "replayed prefix or skipped content")
        else:
            check(length == 0 and content is None, "empty final")
        end = j.offset + length
        final = end == j.size
        check(length <= BLOCK and end <= j.size and (final or length % 262144 == 0), "block size")
        intent = j.journal()
        check((intent["durable"], intent["attempted"]) == (j.offset, end), "missing intent")
        data = self.rfile.read(length)
        check(len(data) == length, "truncated")
        j.starts.append(j.offset)
        if j.fault == "stuck":
            return self.respond(308)
        if j.fault == "partial":
            data = data[:1789]
        j.digest.update(data)
        j.offset += len(data)
        if j.fault in ("partial", "lost-ack") and len(j.starts) == 1:
            return
        if not final:
            if j.fault == "occupied":
                j.object = entry(KEY)
            if j.fault == "pause":
                j.control("pause", "paused")
            if j.fault == "cancel":
                j.control("cancel", "cancelled")
            if j.fault == "edit":
                j.source.write_bytes(b"changed")
            return self.respond(308, Range="bytes=0-" + str(j.offset - 1))
        check(intent["phase"] == "finalizing", "final intent")
        check(j.digest.digest() == base64.b64decode(intent["source"]["digest"]["sha"]), "SHA mismatch")
        check(self.headers["X-Goog-Hash"] == "crc32c=" + j.crc, "CRC mismatch")
        if j.fault == "race-final":
            j.object = entry(KEY)
            return self.respond(412)
        if j.fault == "unknown":
            return
        check(j.object is None, "object overwritten")
        j.versions += 1
        j.object = entry(KEY, j.size, j.crc, metadata={"bteOperation": j.operation})
        if j.fault == "bad-crc":
            j.object["crc32c"] = "AAAAAA=="
        if j.fault == "bad-size":
            j.object["size"] = str(j.size + 1)
        if j.fault == "lost-final":
            return
        self.respond(200, j.object)

    def do_PATCH(self):
        path, query = self.parse()
        j = self.job
        check(path == COLLECTION + "/" + urllib.parse.quote(KEY, safe=""), "wrong PATCH target")
        changes = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        check(changes == {"metadata": {"bteLabel": "synthetic"}}, "unexpected mutation")
        check(query == {"ifGenerationMatch": j.object["generation"],
                        "ifMetagenerationMatch": j.object["metageneration"]}, "wrong preconditions")
        if j.fault == "race":
            return self.respond(412)
        j.object.update(metageneration="3", **changes)
        self.respond(200, j.object)


class Job:
    def __init__(self, server, root, fault=None):
        server.job = self
        self.root = root
        self.folder = Path(tempfile.mkdtemp(dir=root))
        self.origin = "http://127.0.0.1:" + str(server.server_port)
        self.profile = dict(account="synthetic", revision="1", bucket=BUCKET, prefix=PREFIX, origin=self.origin)
        self.grant = dict(profile=self.profile, checked=int(time.time()) - 1, expires=int(time.time()) + 900,
                          list=True, read=True, write=True, resume=True, patch=True)
        self.calls = []
        self.object = entry(KEY)
        self.reading = True
        self.fault = fault
        self.failed = False

    def upload(self, size=9):
        self.reading = False
        self.object = None
        self.size = size
        self.crc = fixture_crc(size)
        self.source = self.folder / "source"
        with self.source.open("wb") as file:
            file.seek(max(0, size - 9))
            file.write(b"123456789"[:size])
        self.offset = self.statuses = self.versions = 0
        self.starts = []
        self.digest = hashlib.sha256()
        return self

    def journal(self):
        return json.loads((self.folder / "upload.json").read_bytes())

    def control(self, command, expected):
        self.run(command, expected)

    def run(self, command, expected, code=0, args=(), binary="probe", **env):
        (self.folder / "profile").write_text(json.dumps(self.profile))
        (self.folder / "grant").write_text(json.dumps(self.grant))
        result = subprocess.run([self.root / binary, command, KEY, *args], env=env,
                                cwd=self.folder, capture_output=True, input=TOKEN + "\n", text=True, timeout=600)
        check(not self.failed, ("fixture failed", command, self.fault, self.failed))
        output = result.stdout + result.stderr
        check(TOKEN not in output and SESSION not in output, "secret leaked")
        check((result.returncode, result.stdout.strip()) == (code, expected),
              (command, self.fault, result.returncode, result.stdout[:60], result.stderr[:60]))


def read_tests(server, root):
    # AC-1, AC-5. Known CRC32C vector, distinct NFC/NFD names and opaque pagination.
    j = Job(server, root)
    j.run("read", "read 9007199254740993 2")
    j.run("read", "conflict", 2)
    check((j.folder / "copy").read_bytes() == b"123456789", "exclusive publication")
    for fault, error in [("cycle", "held"), ("escape", "held"), ("corrupt", "isolated"),
                         ("raced", "conflict"), ("redirect", "held"), ("forbidden", "denied")]:
        j = Job(server, root, fault)
        j.run("read", error, 2)
        check(not (j.folder / "copy").exists(), "unsafe download")
    j = Job(server, root)
    j.run("read", "denied", 2, binary="qualify")
    j.profile["origin"] = "https://storage.googleapis.com"
    j.run("read", "denied", 2)
    check(not j.calls, "build isolation")
    print("AC-1 list, exact UTF-8, CRC32C, conditional read and exclusive publication OK", flush=True)

    # AC-2. Distinct immutable generation and mutable metageneration.
    j = Job(server, root)
    j.reading = False
    for generation, meta in [("2", "2"), ("9007199254740993", "1")]:
        j.run("patch", "conflict", 2, (generation, meta))
    check("PATCH" not in j.calls, "stale patch")
    j.fault = "race"
    j.run("patch", "conflict", 2, ("9007199254740993", "2"))
    j.fault = None
    j.run("patch", "patched 9007199254740993 3", args=("9007199254740993", "2"))
    print("AC-2 metadata conditions and competing writer OK", flush=True)


def upload_tests(server, root):
    # AC-2. Real conditional create and no retry after a failed condition.
    for size in (0, 9, BLOCK):
        j = Job(server, root).upload(size)
        j.run("upload", "verified")
        check(j.offset == size and j.versions == 1 and j.source.stat().st_size == size, "size")
    j = Job(server, root).upload()
    j.object = entry(KEY)
    j.run("upload", "conflict", 2)
    check(j.calls == ["GET"], "occupied name")
    for fault in ("race-start", "occupied", "race-final"):
        j = Job(server, root, fault).upload(BLOCK + 9)
        j.run("upload", "conflict", 2)
        count = len(j.calls)
        j.run("upload", "conflict", 2)
        check(len(j.calls) == count and j.versions == 0, "retry after conflict")
    print("AC-2 conditional create, empty file and three races OK", flush=True)

    # AC-3. An empty session at offset zero still needs one final PUT.
    j = Job(server, root).upload(0)
    j.run("upload", "", -signal.SIGKILL, STOP="intent")
    check(j.journal()["phase"] == "finalizing" and not j.starts and j.versions == 0, "empty intent")
    j.run("upload", "verified")
    calls = len(j.calls)
    j.run("upload", "verified")
    check(j.statuses == 1 and j.starts == [0] and j.calls.count("POST") == 1 and
          j.versions == 1 and len(j.calls) == calls, "empty resume or duplicate final PUT")
    j = Job(server, root).upload(0)
    j.run("upload", "", -signal.SIGKILL, STOP="intent")
    j.fault = "range:bytes=0-0"
    j.run("upload", "held", 2)
    check(j.statuses == 1 and not j.starts and j.versions == 0, "impossible empty Range")
    j = Job(server, root, "stuck").upload(0)
    j.run("upload", "held", 2)
    check(j.starts == [0] and j.versions == 0, "empty PUT accepted a 308")
    print("AC-3 empty upload restart, impossible Range and nonadvancing PUT OK", flush=True)

    # AC-3. Acknowledged, partially stored and never sent data survive process death.
    for fault, first in [("partial", 1789), ("lost-ack", BLOCK), ("ack", BLOCK), ("block", 0)]:
        j = Job(server, root, fault).upload(BLOCK + 9)
        if fault in ("ack", "block"):
            j.run("upload", "", -signal.SIGKILL, STOP=fault)
        else:
            j.run("upload", "held", 2)
        j.fault = None
        count = len(j.starts)
        j.run("upload", "verified")
        check(j.statuses == 1 and j.starts[count] == first and j.calls.count("POST") == 1, "resume")
    for fault in ("duplicate", "range:bytes=0-18446744073709551615", "range:bytes=1-2",
                  "range:bytes=0-3,5-6", "range:bytes=0-8388608", "range:bytes=0-01",
                  "lost", "expired", "revoked"):
        j = Job(server, root, "lost-ack").upload(BLOCK + 9)
        j.run("upload", "held", 2)
        j.fault = fault
        j.run("upload", "denied" if fault == "revoked" else "held", 2)
        check(j.starts == [0] and j.calls.count("POST") == 1, "unsafe status")
    for fault in ("missing", "range:bytes=0-1"):
        j = Job(server, root).upload(BLOCK + 9)
        j.run("upload", "", -signal.SIGKILL, STOP="intent")
        j.fault = fault
        j.run("upload", "held", 2)
        check(j.starts == [0], "regression")
    for fault in ("stuck", "lost-start", "edit"):
        j = Job(server, root, fault).upload(BLOCK + 9)
        j.run("upload", "held", 2)
        if fault != "stuck":
            j.run("upload", "held", 2)
        check(len(j.starts) <= 1 and j.calls.count("POST") == 1, "unsafe retry")
    print("AC-3 partial, missing, malformed, nonadvancing and lost ACKs, changed source OK", flush=True)

    # AC-4. Losing the final HTTP reply is different from losing an intermediate ACK.
    j = Job(server, root, "lost-final").upload()
    j.run("upload", "held", 2)
    j.run("upload", "verified")
    proof = j.journal()
    calls = len(j.calls)
    j.run("upload", "verified")
    check(j.versions == 1 and j.journal() == proof and len(j.calls) == calls, "double adopt")
    for fault in ("bad-crc", "bad-size"):
        j = Job(server, root, fault).upload()
        j.run("upload", "isolated")
        j.run("upload", "isolated")
        check(j.versions == 1 and j.source.is_file(), "isolation")
    for fault, error in [("wrong", "conflict"), ("forbidden", "denied"), ("unknown", "held")]:
        j = Job(server, root, "unknown" if fault == "unknown" else "lost-final").upload()
        j.run("upload", "held", 2)
        j.fault = fault
        if fault == "wrong":
            j.object["metadata"]["bteOperation"] = "other"
        j.run("upload", error, 2)
        check(j.starts == [0] and j.calls.count("POST") == 1, "ambiguous final")
    print("AC-4 single adoption, isolation, ambiguous effect and conflicting UUID OK", flush=True)

    # AC-5. Real second process pauses or vetoes while the first holds the writer lock.
    for action, expected in (("pause", "paused"), ("cancel", "cancelled")):
        j = Job(server, root, action).upload(BLOCK + 9)
        j.run("upload", expected, 2)
        calls = len(j.calls)
        j.run("upload", expected, 2)
        check(len(j.calls) == calls and j.starts == [0], "control ignored")
        if action == "pause":
            j.run("resume", "ready")
            j.run("upload", "verified")
        else:
            j.run("resume", "cancelled", 2)
            check(j.source.is_file() and (j.folder / "veto").read_bytes() == b"keep", "retention veto")
    j = Job(server, root, "cross").upload()
    j.run("upload", "denied", 2)
    check(not j.starts, "session origin")
    j = Job(server, root).upload()
    j.run("upload", "", -signal.SIGKILL, STOP="intent")
    calls = len(j.calls)
    for file in j.folder.iterdir():
        contents = file.read_bytes()
        check(TOKEN.encode() not in contents, "token persisted")
        check((SESSION.encode() in contents) == (file.name == "session"), "session leaked")
        if file.name in ("session", "upload.json"):
            check(file.stat().st_mode & 0o777 == 0o600, "unsafe permissions")
    for field, wrong in [("account", "other"), ("revision", "2"), ("prefix", "other/"),
                         ("bucket", "other"), ("origin", "http://127.0.0.1:1")]:
        j.grant["profile"] = dict(j.profile, **{field: wrong})
        j.run("upload", "denied", 2)
    j.grant["profile"] = j.profile
    for field, wrong in [("read", False), ("write", False), ("resume", False), ("expires", 0)]:
        old = j.grant[field]
        j.grant[field] = wrong
        j.run("upload", "denied", 2)
        j.grant[field] = old
    j.profile["account"] = "other"
    j.run("upload", "held", 2)
    j.profile["account"] = "synthetic"
    check(len(j.calls) == calls, "unauthorized request")
    j.fault = None
    with (j.folder / "session").open("ab") as session:
        session.write(b"x")
    j.run("upload", "held", 2)
    check(j.starts == [], "secret changed")
    j = Job(server, root).upload()
    lock = os.open(j.folder, os.O_RDONLY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        j.run("upload", "held", 2)
    finally:
        os.close(lock)
    check(not j.calls, "writer lock")
    print("AC-5 persistent control, private session, account, rights and writer lock OK", flush=True)


def large_test(server, root):
    j = Job(server, root).upload((1 << 32) + 9)
    j.run("upload", "", -signal.SIGKILL, STOP="intent")
    check(j.offset == 1 << 32, "large partial")
    j.run("upload", "verified")
    check(j.statuses == 1 and j.starts[-1] == 1 << 32 and j.offset == j.size and j.versions == 1, "large resume")
    print("AC-3 4 GiB + 9 bytes, restart at 4294967296 and full CRC32C OK", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--large", action="store_true")
    parser.add_argument("--qualification-build", type=Path)
    args = parser.parse_args()
    if args.qualification_build:
        folder = args.qualification_build.resolve()
        folder.mkdir(mode=0o700)
        build(folder, qualification=True)
        return
    with tempfile.TemporaryDirectory() as private:
        root = Path(private)
        build(root)
        build(root, qualification=True)
        with Server(("127.0.0.1", 0), Handler) as server:
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                read_tests(server, root)
                upload_tests(server, root)
                if args.large:
                    large_test(server, root)
            finally:
                server.shutdown()
                thread.join()


if __name__ == "__main__":
    main()
