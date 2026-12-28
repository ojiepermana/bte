"""Scope 010. Real loopback HTTP, TLS, Blood UI and worker crash boundaries."""
from base64 import b64encode
from contextlib import closing
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import signal
import sqlite3
import ssl
import subprocess
import tempfile
import threading
import time

from worker import ROOT, Profile, fields, kill_stopped, require, until, wait_stopped

BODY = bytes(range(256)) * 1024
SHA = hashlib.sha256(BODY).digest()


class Server(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.server.calls.append(self.path)
        if self.path == "/redirect":
            self.send_response(302)
            self.send_header("Location", self.server.target + "/unexpected")
            self.end_headers()
            return
        self.send_response(206 if self.path == "/partial" else 200)
        if self.path != "/unknown":
            self.send_header("Content-Length", str(len(BODY)))
        if self.path != "/unknown":
            digest = SHA if self.path != "/wrong" else bytes(32)
            self.send_header("Content-Digest", "sha-256=:" + b64encode(digest).decode() + ":")
        self.end_headers()
        if self.path == "/short":
            self.wfile.write(BODY[:-1])
            return
        if self.path == "/slow":
            self.wfile.write(BODY[:1000])
            time.sleep(2.2)
            self.wfile.write(BODY[1000:2000])
            time.sleep(1)
            self.wfile.write(BODY[2000:])
            return
        self.wfile.write(BODY)


def serve(directory, tls=False):
    server = ThreadingHTTPServer(("127.0.0.1", 0), Server)
    server.calls = []
    if tls:
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                        "-keyout", "key", "-out", "cert", "-days", "1", "-subj", "/CN=localhost"],
                       cwd=directory, check=True, capture_output=True)
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(directory / "cert", directory / "key")
        server.socket = ctx.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    server.url = ("https" if tls else "http") + "://127.0.0.1:" + str(server.server_port)
    return server


def fetch(p, url, name="result", ok=True, **options):
    payload = dict(url=url, name=name, folder=str(p.folder), category="Data",
                   tag="lokal", priority="Normal", http=True)
    payload.update(options)
    return p.client("--fetch", data=json.dumps(payload).encode(), ok=ok)


def counts(p, expected):
    for table in ("artifacts", "history", "evaluations"):
        require(p.query("SELECT count(*) FROM " + table) == [(expected,)], table)
    require(not p.query("SELECT * FROM plans"), "unexpected plan")


def desktop(root, server):
    p = Profile(root, "desktop")
    env = dict(p.env, DYLD_INSERT_LIBRARIES=f"{root}/ui.dylib:{root}/panel.dylib",
               TEST_HTTP=server.url, TEST_FOLDER=str(root),
               BDSM_AX="Unduhan baru\n?Selesai\nBuka lokasi\nBerikutnya\n?Unduhan 1\nKeluar sepenuhnya")
    with p.worker():
        result = subprocess.run([p.binary], cwd=p.root, env=env, capture_output=True,
                                text=True, timeout=25)
        require(result.returncode == 0 and result.stdout.count("Panel Tinjau") == 3 and
                result.stdout.count("Panel HTTP") == 2 and result.stdout.count("AX ") == 6,
                (result.returncode, result.stdout, result.stderr))
        print(result.stdout.strip())
    counts(p, 2)
    for name in ("first", "second"):
        require((root / name).read_bytes() == BODY, name)


def normal(root, server):
    p = Profile(root, "normal")
    url = server.url + "/slow"
    with p.worker():
        require("insecure" in fetch(p, url, ok=False, http=False), "HTTP consent")
        for invalid in ("bad", "file:///tmp/example", "https://user:pass@localhost/"):
            require("invalid" in fetch(p, invalid, ok=False), "invalid URL")
        require(fields(fetch(p, url))["state"] == "active", "not active")
        until(lambda: p.query("SELECT progress FROM downloads") == [(2000,)], "checkpoint")
        require(next((p.root / "work").iterdir()).read_bytes() == BODY[:2000], "work bytes")
        require("duplicate 1" in fetch(p, url, ok=False), "duplicate")
        require(p.query("SELECT count(*) FROM reservations")[0][0] > 2, "claims")
        until(lambda: p.query("SELECT state FROM downloads") == [("done",)], "not done")
        require("occupied" in fetch(p, url, ok=False, duplicate=1), "old name")
        fetch(p, server.url + "/unknown", "unknown")
        until(lambda: p.query("SELECT count(*) FROM artifacts") == [(2,)], "unknown length")
        require(fields(p.client("--reveal", "1"))["proof"] == "2", "publisher")
        require(fields(p.client("--status", "2"))["proof"] == "1", "transport")
        counts(p, 2)
        require(subprocess.check_output(["xattr", "-p", "com.apple.quarantine", root / "result"]), "origin")
        p.client("--clear")
        p.client("--reveal", "1", ok=False)
        require((root / "result").read_bytes() == BODY, "clear removed file")
        p.quit()
    p.integrity()
    print("AC-1/2 active, 2000 work bytes, duplicate, unknown length, origin and history")


def failures(root, server, tls, other):
    for case in ("short", "partial", "wrong", "redirect", "tls", "full"):
        p = Profile(root, case)
        if case == "full":
            p.env["BDSM_TEST_FULL"] = "1"
        with p.worker():
            fetch(p, (tls if case == "tls" else server).url + "/" + case, "failed")
            until(lambda: p.query("SELECT state FROM downloads") == [("waiting",)], case)
            counts(p, 0)
            require(not (root / "failed").exists(), case)
            p.quit()
    require(not other.calls and not tls.calls, "cross origin or TLS bypass")
    print("AC-2/3 truncated, 206, checksum, redirect, untrusted TLS, write failure held")


def crash(root, server, stage, fault=""):
    p = Profile(root, stage + fault)
    target = root / (p.root.name + ".bin")
    with p.worker(stop=stage) as child:
        fetch(p, server.url + "/ok", target.name)
        kill_stopped(child)
    require(p.query("SELECT count(*) FROM reservations")[0][0] > 2, "early release")
    if fault == "occupied":
        target.write_bytes(b"older")
    if fault == "missing":
        with closing(sqlite3.connect(p.db)) as db, db:
            db.execute("DELETE FROM segments")
    if fault == "changed":
        target.write_bytes(b"x" * len(BODY))
    calls = len(server.calls)
    for _ in range(2):
        with p.worker():
            status = fields(p.client("--status"))
            require(status["mode"] == ("recovery" if fault else "ready"), status)
            counts(p, 0 if fault else 1)
            if not fault:
                require(target.read_bytes() == BODY and status["state"] == "done", stage)
                require(not p.query("SELECT * FROM reservations"), "stale reservation")
            if fault == "occupied":
                require(target.read_bytes() == b"older", "overwritten")
            p.quit()
    require(len(server.calls) == calls, "replayed GET")
    print("AC-3/4", stage, fault or "one evaluation", "two restarts, zero replay")


def release_failure(root, server):
    p = Profile(root, "release-failure")
    registry = p.root / "shared/rights.sqlite"
    hidden = registry.with_suffix(".held")
    with p.worker(stop="evaluated") as child:
        fetch(p, server.url + "/release", "release.bin")
        wait_stopped(child)
        registry.rename(hidden)
        child.send_signal(signal.SIGCONT)
        status = fields(p.client("--status"))
        hidden.rename(registry)
        require(status["state"] == "done", status)
        counts(p, 1)
        p.quit()
    with p.worker():
        status = fields(p.client("--status"))
        require(status["state"] == "done" and status["mode"] == "ready", status)
        require(server.calls.count("/release") == 1, "replayed completed request")
        require(not p.query("SELECT * FROM reservations"), "release retry")
        counts(p, 1)
        p.quit()
    print("AC-4 registry unavailable after evaluation, one release retry")


def main():
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        subprocess.run(["blood", "build", "bdsm.main", "-o", root / "bdsm"], cwd=ROOT, check=True)
        for name, source in (("ui", "worker_ui"), ("panel", "download_ui")):
            subprocess.run(["clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                            f"tests/macos/{source}.m", "-o", root / (name + ".dylib")], cwd=ROOT, check=True)
        server, other, tls = serve(root), serve(root), serve(root, True)
        server.target = other.url
        try:
            release_failure(root, server)
            normal(root, server)
            failures(root, server, tls, other)
            for stage in ("verified", "renamed", "evaluated", "released"):
                crash(root, server, stage)
            crash(root, server, "verified", "occupied")
            crash(root, server, "verified", "missing")
            crash(root, server, "renamed", "changed")
            desktop(root, server)
        finally:
            for item in (server, other, tls):
                item.shutdown()
                item.server_close()


if __name__ == "__main__":
    main()
