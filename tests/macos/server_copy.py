"""Scope 036. Only synthetic objects on dynamic loopback ports."""
import hashlib
import http.client
import http.server
import json
from pathlib import Path
import signal
import subprocess
import tempfile
import threading
import time
from urllib.parse import parse_qs, quote, urlsplit

import gcs
import s3

SOURCE = gcs.KEY
TARGET = "test/result +?#"
VERSION = gcs.entry(SOURCE)["generation"]


def run(root, args, expected="verified", env=None, stop=None):
    env = dict(env or {}, HOME=str(root), PATH="/usr/bin:/bin")
    if stop:
        env["STOP"] = stop
    result = subprocess.run([root / "probe", *args], cwd=root, input=gcs.TOKEN + "\n",
                            env=env, text=True, capture_output=True, timeout=30)
    status = -signal.SIGKILL if stop else (0 if expected == "verified" or args[0] == "cancel" else 2)
    assert result.returncode == status and result.stdout.strip() == expected, (
        args[0], result.returncode, result.stdout, result.stderr[:300])


class RewriteFixture(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, result, status=200):
        body = json.dumps(result).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        route = urlsplit(self.path)
        self.server.events.append(("GET", route.path))
        if "alt=media" in route.query:
            self.server.media += 1
            return self.answer({}, 403)
        if route.path == gcs.COLLECTION + "/" + quote(SOURCE, safe=""):
            assert parse_qs(route.query) == {"ifGenerationMatch": [VERSION]}
            return self.answer(gcs.entry(SOURCE))
        assert route.path == gcs.COLLECTION + "/" + quote(TARGET, safe="") and not route.query
        self.answer(self.server.target, 200 if self.server.target else 404)

    def do_POST(self):
        server = self.server
        server.events.append(("POST", self.path))
        route = urlsplit(self.path)
        assert route.path == (gcs.COLLECTION + "/" + quote(SOURCE, safe="") +
                              "/rewriteTo/b/" + gcs.BUCKET + "/o/" + quote(TARGET, safe=""))
        params = parse_qs(route.query)
        token = params.pop("rewriteToken", [])
        assert params == {"ifGenerationMatch": ["0"], "ifSourceGenerationMatch": [VERSION]}
        tags = json.loads(self.rfile.read(int(self.headers["Content-Length"])))["metadata"]
        assert tags["sourceGeneration"] == VERSION
        response = dict(kind="storage#rewriteResponse", objectSize="9", totalBytesRewritten="4", done=False)
        if server.mode == "race":
            return self.answer({}, 412)
        if server.mode == "lost":
            return
        if not token or server.mode == "cycle":
            server.tags = tags
            response.update(rewriteToken="private +/=token", totalBytesRewritten="6" if token else "4")
            return self.answer(response)
        assert tags == server.tags and token == ["private +/=token"]
        server.target = gcs.entry(TARGET, metadata=tags)
        server.target["generation"] = "101"
        response.update(done=True, totalBytesRewritten="9", resource=server.target)
        if server.mode.startswith("bad-"):
            field = server.mode[4:]
            value = dict(size="8", crc32c="AAAAAA==", generation="102", metadata={})[field]
            response["resource"] = dict(server.target, **{field: value})
        if server.mode == "drop":
            return
        self.answer(response)


def exercise_gcs(root, server):
    profile = dict(origin="http://127.0.0.1:" + str(server.server_port), bucket=gcs.BUCKET,
                   account="fixture", revision="1", prefix=gcs.PREFIX)
    grant = dict(profile=profile, checked=time.time()-1, expires=time.time()+300,
                 read=True, write=True, resume=True, list=False, patch=False, rewrite=True)
    (root / "profile").write_text(json.dumps(profile))
    args = ["rewrite", SOURCE, TARGET, VERSION]

    def reset_job(mode):
        server.mode, server.events, server.target = mode, [], None
        (root / "server-copy").unlink(missing_ok=True)
        (root / "grant").write_text(json.dumps(grant))

    def posts():
        return sum(method == "POST" for method, _ in server.events)

    reset_job("normal")
    run(root, args, "", stop="checkpoint")
    assert posts() == 1
    run(root, args)
    run(root, args)
    assert posts() == 2
    print("GCS rewrite: restart, two POST, metadata only", flush=True)
    server.target["crc32c"] = "AAAAAA=="
    run(root, args, "held")
    assert posts() == 2
    reset_job("normal")
    run(root, args, "", stop="checkpoint")
    (root / "profile").write_text(json.dumps(dict(profile, revision="2")))
    run(root, args, "denied")
    (root / "profile").write_text(json.dumps(profile))
    run(root, ["rewrite", SOURCE, TARGET, "7"], "held")
    assert posts() == 1
    reset_job("drop")
    run(root, args, "held")
    server.events.clear()
    run(root, args)
    run(root, args)
    server.target["generation"] = "102"
    run(root, args, "held")
    assert posts() == 0
    for field in ["size", "crc32c", "generation", "metadata"]:
        reset_job("bad-" + field)
        run(root, args, "held")
        assert posts() == 2 and server.target
        server.events.clear()
        run(root, args, "held")
        assert posts() == 0
    print("PASS GCS contradictory final proof held across restart")
    for mode in ["cycle", "race", "lost"]:
        reset_job(mode)
        run(root, args, "conflict" if mode == "race" else "held")
        server.events.clear()
        run(root, args, "held")
        assert posts() == 0 and server.events[0][0] == "GET"
    reset_job("normal")
    run(root, ["rewrite", SOURCE, SOURCE, VERSION], "held")
    (root / "grant").write_text(json.dumps(dict(grant, rewrite=False)))
    run(root, args, "denied")
    assert not server.events
    reset_job("normal")
    run(root, args, "", stop="checkpoint")
    run(root, ["cancel", TARGET], "cancelled")
    run(root, args, "cancelled")
    assert posts() == 1
    assert server.media == 0
    print("PASS GCS AC1 AC2 AC4, zero media requests")


def exercise_s3(root, origin, env):
    bucket = "copy-fixture"
    env = dict(env, COPY="yes")

    def put(path, body=b"", crc=False):
        config = 'user = "{}:{}"\n'.format(env["S3_TEST_ACCESS"], env["S3_TEST_SECRET"])
        payload = root / "fixture"
        payload.write_bytes(body)
        result = subprocess.run(["/usr/bin/curl", "-q", "-fsS", "--noproxy", "*", "-K", "-",
                                 "--aws-sigv4", "aws:amz:us-east-1:s3", "-X", "PUT", "-D", "-",
                                 "-H", "x-amz-content-sha256: " + hashlib.sha256(body).hexdigest(),
                                 *(["-H", "x-amz-checksum-crc32c: 4waSgw=="] if crc else []),
                                 "--data-binary", "@" + str(payload), origin + "/" + bucket + path],
                                input=config.encode(), stdout=subprocess.PIPE, check=True)
        for line in result.stdout.decode().splitlines():
            if line.lower().startswith("x-amz-version-id:"):
                return line.split(": ", 1)[1]

    put("/")
    put("/?versioning=", b'<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/">'
        b'<Status>Enabled</Status></VersioningConfiguration>')
    version = put("/test/source", b"123456789", True)
    assert version
    put("/test/source", b"newer")
    events = []

    class Relay(http.server.BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def synthetic(self, data, complete):
            server = self.server
            key = "test/" + server.mode
            identity = f"<Bucket>{bucket}</Bucket><Key>{key}</Key>"
            status, headers, body = 200, {}, ""
            if self.command == "HEAD":
                if "source?" in self.path:
                    assert parse_qs(urlsplit(self.path).query) == {"versionId": [version]}
                    headers["x-amz-version-id"] = version
                elif server.target:
                    headers.update(server.target)
                else:
                    status = 404
                headers.update({"ETag": '"tag"', "x-amz-checksum-type": "FULL_OBJECT",
                                "x-amz-checksum-crc32c": "4waSgw=="})
                if server.target and "source?" not in self.path:
                    headers.update(server.fault)
            elif self.command == "GET":
                if server.mode == "revoke" and "PUT" in events:
                    (root / "revoke-copy").touch()
                current = server.fault.get("x-amz-version-id", "result")
                entry = f"<Version><Key>{key}</Key><VersionId>{current}</VersionId></Version>" if server.target else ""
                body = f"<ListVersionsResult><IsTruncated>false</IsTruncated>{entry}</ListVersionsResult>"
            elif self.command == "PUT":
                assert self.headers["x-amz-copy-source-if-match"] == '"tag"'
                assert parse_qs(urlsplit(self.path).query) == {"partNumber": ["1"], "uploadId": ["session"]}
                body = '<CopyPartResult><ETag>"copied"</ETag><ChecksumCRC32C>4waSgw==</ChecksumCRC32C></CopyPartResult>'
            elif complete:
                assert self.headers["x-amz-checksum-crc32c"] == "4waSgw==" and b"copied" in data
                if server.mode == "race":
                    status = 412
                else:
                    headers["x-amz-version-id"] = "result"
                    server.target = dict(server.tags, **headers)
                    body = f"<CompleteMultipartUploadResult>{identity}</CompleteMultipartUploadResult>"
                    if server.mode == "error":
                        body = "<Error><Code>InternalError</Code></Error>"
            else:
                assert self.headers["x-amz-checksum-algorithm"] == "CRC32C"
                server.tags = {name: self.headers[name] for name in ("x-amz-meta-operation", "x-amz-meta-revision")}
                body = (f"<InitiateMultipartUploadResult>{identity}<UploadId>session</UploadId>"
                        "</InitiateMultipartUploadResult>")
            self.send_response_only(status)
            for name, value in headers.items():
                self.send_header(name, value)
            length = "8" if server.mode == "size" and server.target else "9"
            self.send_header("Content-Length", length if self.command == "HEAD" else str(len(body)))
            self.end_headers()
            self.wfile.write(body.encode())

        def forward(self):
            data = self.rfile.read(int(self.headers.get("Content-Length", "0")))
            events.append(self.command)
            if self.command == "GET":
                assert "versions=" in self.path
            if self.command == "PUT":
                assert not data and self.headers["x-amz-copy-source"].endswith("source?versionId=" + version)
                assert self.headers["x-amz-copy-source-if-match"]
            complete = self.command == "POST" and "uploadId=" in self.path
            if complete:
                assert self.headers["If-None-Match"] == "*" and b"CompleteMultipartUpload" in data
            elif self.command == "POST":
                assert not data
            if self.server.mode != "minio":
                return self.synthetic(data, complete)
            upstream = http.client.HTTPConnection("127.0.0.1", urlsplit(origin).port, timeout=15)
            try:
                upstream.request(self.command, self.path, data, dict(self.headers))
                reply = upstream.getresponse()
                body = reply.read()
                if self.command == "PUT":
                    self.server.unsupported = reply.status == 400 and b"checksum missing" in body
                self.send_response_only(reply.status)
                for name, value in reply.getheaders():
                    if name.lower() not in ("connection", "transfer-encoding", "content-length"):
                        self.send_header(name, value)
                self.send_header("Content-Length", reply.getheader("Content-Length") if self.command == "HEAD"
                                 else str(len(body)))
                self.end_headers()
                self.wfile.write(body)
            finally:
                upstream.close()

        do_GET = do_HEAD = do_PUT = do_POST = forward

    with http.server.HTTPServer(("127.0.0.1", 0), Relay) as server:
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            now = time.time()
            profile = dict(observed=now, expires=now+300, account="synthetic", revision="1",
                           origin="http://127.0.0.1:" + str(server.server_port), bucket=bucket,
                           region="us-east-1", virtual=False, versioned=True, conditional=True,
                           partSHA256=False, emptyPart=True, minimum=5 << 20, maximum=5 << 30,
                           count=10000, prefix="test/")
            (root / "profile").write_text(json.dumps(profile))
            server.mode = "minio"
            server.unsupported = False
            args = ["copy", "test/source", "test/minio", version]
            run(root, args, "held", env)
            run(root, args, "held", env)
            assert server.unsupported and events.count("POST") == events.count("PUT") == 1
            print("PASS MinIO incompatible CRC32C combination held before publication")
            faults = {"crc": {"x-amz-checksum-crc32c": "AAAAAA=="}, "size": {},
                      "version": {"x-amz-version-id": "changed"},
                      "owner": {"x-amz-meta-operation": "different"},
                      "revision": {"x-amz-meta-revision": "different"}}
            for mode in ["ok", "kill", "error", "race", *faults, "cancel", "revoke"]:
                server.fault = faults.get(mode, {})
                server.target = None
                server.mode = mode
                events.clear()
                (root / "server-copy").unlink(missing_ok=True)
                args = ["copy", "test/source", "test/" + mode, version]
                run(root, args, "denied", dict(env, COPY="no"))
                assert not events
                if mode in faults:
                    run(root, args, "held", env)
                    assert events.count("POST") == 2 and server.target
                    events.clear()
                    run(root, args, "held", env)
                    assert events == ["HEAD", "GET"]
                    continue
                if mode == "cancel":
                    run(root, args, "", env, stop="response")
                    assert events.count("POST") == 2 and server.target
                    events.clear()
                    veto = root / "veto"
                    veto.touch(mode=0o600)
                    veto.write_bytes(b"keep")
                    try:
                        run(root, args, "cancelled", env)
                        assert not events
                    finally:
                        veto.unlink()
                    print("PASS S3 wrong proofs held and cancel veto after lost response")
                    continue
                if mode == "revoke":
                    run(root, args, "denied", env)
                    assert events[-2:] == ["PUT", "GET"] and events.count("POST") == 1 and server.target is None, events
                    (root / "revoke-copy").unlink()
                    events.clear()
                    run(root, args, "held", env)
                    assert events == ["HEAD", "GET"]
                    print("PASS S3 AC1 copy revoked before signing, zero completions, metadata only on restart")
                    continue
                expected = dict(ok="verified", kill="", error="held", race="conflict")[mode]
                run(root, args, expected, env, stop="response" if mode == "kill" else None)
                assert events.count("PUT") == 1 and events.count("POST") == 2
                events.clear()
                for _ in range(2):
                    run(root, args, "held" if mode == "race" else "verified", env)
                assert not set(events) - {"HEAD", "GET"}
            print("PASS S3 AC1 AC3 AC4 synthetic HTTP, no object body, one completion per submitted case")
        finally:
            server.shutdown()
            worker.join()


def main():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        gcs.build(root)
        with http.server.HTTPServer(("127.0.0.1", 0), RewriteFixture) as server:
            server.media = 0
            worker = threading.Thread(target=server.serve_forever, daemon=True)
            worker.start()
            try:
                exercise_gcs(root, server)
            finally:
                server.shutdown()
                worker.join()

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        s3.build(root)
        s3.local(root, exercise_s3)


if __name__ == "__main__":
    main()
