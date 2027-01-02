"""Exercise the native multi adapter against three private loopback services."""
import argparse
import asyncio
from contextlib import asynccontextmanager
from datetime import datetime, timedelta, timezone
import logging
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Event, Thread
from time import monotonic
from typing import NamedTuple

import asyncssh
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from ipaddress import ip_address
from pyftpdlib.authorizers import DummyAuthorizer
from pyftpdlib.handlers import FTPHandler, TLS_FTPHandler
from pyftpdlib.ioloop import IOLoop
from pyftpdlib.servers import FTPServer

HERE = Path(__file__).resolve().parent
NATIVE = HERE.parents[2] / "shared/macos/servers"
FTP, FTPS, SFTP = 1, 2, 3
LIST, DOWNLOAD, UPLOAD, COMPARE = 1, 2, 3, 4
COMPLETE, HELD, CANCELLED, MISMATCH, IO = range(1, 6)
ADDRESS = "127.0.0.1"


class Result(NamedTuple):
    status: int
    error: int
    reconcile: int
    incoming: int
    outgoing: int
    verified: int
    position: int
    entries: int
    overlap: int


def require(condition, evidence):
    if not condition:
        raise AssertionError(evidence)


def certificate(folder, name, host):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    subject = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, name)])
    now = datetime.now(timezone.utc)
    cert = (x509.CertificateBuilder().subject_name(subject).issuer_name(subject)
            .public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(now - timedelta(hours=1)).not_valid_after(now + timedelta(days=1))
            .add_extension(x509.SubjectAlternativeName([x509.IPAddress(ip_address(host))]), False)
            .sign(key, hashes.SHA256()))
    (folder / (name + ".pem")).write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    (folder / (name + ".key")).write_bytes(key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))


@asynccontextmanager
async def service(folder, protocol, password, key, variant="normal", port=0):
    tree = folder / "server"
    events = []
    if protocol == SFTP:
        class Server(asyncssh.SSHServer):
            def begin_auth(self, username):
                events.append("auth")
                return True

            def password_auth_supported(self):
                return True

            def validate_password(self, username, supplied):
                return username == "synthetic" and supplied == password

        release = asyncio.Event()

        class Files(asyncssh.SFTPServer):
            async def read(self, file_obj, offset, size):
                if variant == "idle" and offset and Path(os.fsdecode(file_obj.name)).name == "part.bin":
                    events.append("stalled")
                    await release.wait()
                return super().read(file_obj, offset, size)

        server = await asyncssh.listen(ADDRESS, port, server_factory=Server, server_host_keys=[key],
                                       sftp_factory=lambda c: Files(c, chroot=str(tree)))
        async with server:
            try:
                yield server.get_port(), events
            finally:
                release.set()
        return

    class Handler(TLS_FTPHandler if protocol == FTPS else FTPHandler):
        authorizer = DummyAuthorizer()
        tls_control_required = tls_data_required = True
        certfile = str(folder / "trusted.pem")
        keyfile = str(folder / "trusted.key")

        def pre_process_command(self, line, cmd, arg):
            events.append(cmd)
            if variant == "no-prot" and cmd == "PROT":
                self.respond("534 Data channel protection denied.")
            elif variant == "no-append" and cmd == "APPE":
                self.respond("502 Append disabled.")
            elif variant == "no-rest" and cmd == "REST" and arg != "0":
                self.respond("502 Restart disabled.")
            else:
                super().pre_process_command(line, cmd, arg)

    Handler.authorizer.add_user("synthetic", password, str(tree), perm="elraw")
    server = FTPServer((ADDRESS, port), Handler, ioloop=IOLoop())
    stop = Event()

    def serve():
        while not stop.is_set():
            server.ioloop.loop(timeout=.05, blocking=False)
        server.close_all()

    thread = Thread(target=serve)
    thread.start()
    try:
        yield server.socket.getsockname()[1], events
    finally:
        stop.set()
        thread.join(2)
        require(not thread.is_alive(), "FTP loop still running")


def payload(path, size):
    # A distinct block index catches lost, repeated or wrapped offsets.
    block = bytes(range(256)) * 4096
    with path.open("wb") as output:
        for index in range(0, size, len(block)):
            output.write((index.to_bytes(8, "big") + block[8:])[:size-index])


async def exercise(binary, folder, protocol, large, btfs=False):
    tree = folder / "server/data"
    tree.mkdir(parents=True)
    source = folder / "source"
    part = folder / "part"
    peer = folder / "peer"
    remote = tree / "part.bin"
    remote_peer = tree / "peer.bin"
    part.touch()
    peer.touch()
    password = secrets.token_urlsafe(24)
    key = asyncssh.generate_private_key("ssh-ed25519")
    pin = key.get_fingerprint("sha256").split(":")[1] + "="
    env = dict(HOME=str(folder), CFFIXED_USER_HOME=str(folder), TEST_PASSWORD=password, TEST_PIN=pin)
    certificate(folder, "trusted", ADDRESS)
    certificate(folder, "foreign", ADDRESS)
    size = (4 << 30) + 136579 if large else (4 << 20) + 135
    payload(source, size)
    label = {FTP: "FTP", FTPS: "FTPS", SFTP: "SFTP"}[protocol]

    async def run(action, mode="normal", expected=COMPLETE, offset=0):
        job = await asyncio.create_subprocess_exec(
            binary, str(protocol), str(port), str(action), str(size), str(offset), mode,
            env=env, cwd=folder, stdout=asyncio.subprocess.PIPE)
        try:
            timeout = 900 if large else 90 if mode == "idle" else 30
            output, _ = await asyncio.wait_for(job.communicate(), timeout=timeout)
        finally:
            if job.returncode is None:
                job.kill()
                await job.wait()
        require(job.returncode == 0, (label, action, mode, job.returncode))
        results = [Result(*map(int, line.split())) for line in output.splitlines()]
        r = results[0]
        require(r.status == expected, (label, action, mode, expected, results))
        if mode == "idle":
            healthy = results[1]
            require(r.reconcile and 0 < r.incoming == r.position < size and not r.verified, results)
            require(healthy.status == COMPLETE and not healthy.reconcile and
                    healthy.position == healthy.verified == size, results)
        if mode == "parallel":
            cancelled = results[1]
            require(cancelled.status == CANCELLED and cancelled.reconcile and cancelled.overlap and
                    0 < cancelled.position < size, results)
            print(label, "cancelled peer at", cancelled.position, "live handles 0", flush=True)
        if expected == COMPLETE and action in (UPLOAD, DOWNLOAD):
            require(r.position == size and r.verified >= size and not r.reconcile, results)
            if action == UPLOAD:
                require(r.outgoing == size - offset, results)
        return r

    async with service(folder, protocol, password, key) as (port, events):
        start = monotonic()
        r = await run(UPLOAD, "parallel")
        print(label, "upload", r, "seconds", round(monotonic()-start, 2), flush=True)
        require((await run(LIST)).entries == 1, "missing entry")
        remote_peer.unlink(missing_ok=True)
        shutil.copyfile(remote, remote_peer)
        start = monotonic()
        r = await run(DOWNLOAD, "parallel")
        print(label, "download", r, "seconds", round(monotonic()-start, 2), flush=True)
        require(r.incoming == 2 * size and part.stat().st_size == size, r)
        with source.open("rb") as a, part.open("rb") as b:
            for _ in range(0, size, 1024 * 1024):
                require(a.read(1024 * 1024) == b.read(1024 * 1024), "binary mismatch")
        remote_peer.unlink()
        if large:
            return

        seen = len(events)
        if btfs:
            for mode in ("changed-account", "changed-session", "production"):
                await run(UPLOAD, mode, HELD)
        for mode in ("unsafe", "unowned", "budget", "traversal", "root", "denied"):
            await run(UPLOAD, mode, HELD)
        if protocol == FTP:
            for mode in ("production", "unwarned", "stale"):
                await run(UPLOAD, mode, HELD)
        if protocol == SFTP:
            await run(UPLOAD, "missing", HELD)
        require(len(events) == seen, "invalid request reached server")
        await run(COMPARE)
        if protocol == FTPS:
            require("PROT" in events and "AUTH" in events and "STOR" in events, "TLS evidence")
            await run(LIST, "untrusted", IO)

    # Disconnect and reconnect to the same endpoint. Use odd offsets to put a
    # partial prefix in the middle of a comparison block.
    prefix = 163841
    frozen = source.read_bytes()
    part.write_bytes(frozen[:prefix])
    async with service(folder, protocol, password, key, port=port) as (_, events):
        await run(DOWNLOAD, "unknown", HELD, prefix)
        await run(DOWNLOAD, "nosnapshot", HELD, prefix)
        require(not events, "invalid resume reached server")
        remote.write_bytes(frozen[:-1] + b"!")
        await run(DOWNLOAD, "normal", MISMATCH, prefix)
        require(part.read_bytes() == frozen[:prefix], "changed tail permitted mutation")
        remote.write_bytes(frozen)
        part.write_bytes(b"!" + frozen[1:prefix])
        await run(DOWNLOAD, "normal", MISMATCH, prefix)
        part.write_bytes(frozen[:prefix])
        seen = len(events)
        await run(UPLOAD, "readonly", HELD, prefix)
        require(len(events) == seen, "read only profile reached upload")
        r = await run(DOWNLOAD, "readonly", offset=prefix)
        require(r.verified == 2 * size and part.read_bytes() == frozen, r)
        remote.write_bytes(b"!" + frozen[1:prefix])
        await run(UPLOAD, "normal", MISMATCH, prefix)
        require(remote.stat().st_size == prefix, "foreign part modified")
        remote.write_bytes(frozen[:prefix])
        await run(UPLOAD, "unknown", HELD, prefix)
        r = await run(UPLOAD, offset=prefix)
        require(r.verified == size + prefix and remote.read_bytes() == frozen, r)
        print(label, "restart read/write", prefix, "changed tail/prefix held", flush=True)

        # A paused transfer retains its own partial. Reconcile the server's
        # accepted length instead of trusting the sender's callback counter.
        remote.unlink()
        paused = await run(UPLOAD, "interrupt", HELD)
        sent = remote.stat().st_size
        require(paused.reconcile and 0 < sent <= paused.outgoing < size, paused)
        await run(UPLOAD, "tested", offset=sent)
        part.write_bytes(b"")
        paused = await run(DOWNLOAD, "interrupt", HELD)
        received = part.stat().st_size
        require(paused.reconcile and 0 < received == paused.position < size, paused)
        await run(DOWNLOAD, "tested", offset=received)
        require(part.read_bytes() == remote.read_bytes() == frozen, "resumed bytes")
        print(label, "resumed interrupted streams", sent, received)

    if protocol == SFTP:
        shutil.copyfile(remote, remote_peer)
        peer.write_bytes(b"")
        part.write_bytes(b"")
        async with service(folder, SFTP, password, key, "idle", port) as (_, events):
            start = monotonic()
            stalled = await run(DOWNLOAD, "idle", IO)
            elapsed = monotonic() - start
            require("stalled" in events and elapsed >= 59, (events, elapsed, stalled))
            require(part.read_bytes() == frozen[:stalled.position] and peer.read_bytes() == frozen, stalled)
            print(label, "idle", stalled, "seconds", round(elapsed, 2), "peer complete, live handles 0")
        other = asyncssh.generate_private_key("ssh-ed25519")
        async with service(folder, SFTP, password, other, port=port) as (_, events):
            await run(LIST, expected=IO)
            require(not events, "authentication occurred before rejecting changed key")
        print(label, "changed key rejected before authentication")
        return

    async with service(folder, protocol, password, key, "no-rest", port) as (_, events):
        part.write_bytes(frozen[:prefix])
        await run(DOWNLOAD, "normal", IO, prefix)
        require("REST" in events and part.read_bytes() == frozen[:prefix], "unsafe REST fallback")
    async with service(folder, protocol, password, key, "no-append", port) as (_, events):
        remote.write_bytes(frozen[:prefix])
        await run(UPLOAD, "normal", IO, prefix)
        require("APPE" in events and remote.read_bytes() == frozen[:prefix], "unsafe APPE fallback")
    print(label, "unsupported REST and APPE held independently")
    if protocol == FTPS:
        async with service(folder, FTPS, password, key, "no-prot", port) as (_, events):
            await run(LIST, expected=IO)
            require("PROT" in events and "NLST" not in events, "unprotected data")
        async with service(folder, FTP, password, key, port=port) as (_, events):
            await run(LIST, expected=IO)
            require("AUTH" in events and "USER" not in events, "plain FTP fallback")
        certificate(folder, "trusted", "127.0.0.2")
        async with service(folder, FTPS, password, key, port=port) as (_, events):
            await run(LIST, expected=IO)
            require("USER" not in events, "wrong host accepted")
        print(label, "untrusted, wrong host, no PROT, plain service rejected")


async def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--btfs", action="store_true")
    parser.add_argument("--large", action="store_true")
    parser.add_argument("--protocol", choices=("ftp", "ftps", "sftp"))
    args = parser.parse_args()
    os.umask(0o077)
    logging.disable(logging.CRITICAL)
    prefix = Path(sys.prefix)
    with TemporaryDirectory() as temp:
        binary = Path(temp) / "probe"
        flags = []
        if args.btfs:
            host = HERE.parents[2] / "apps/btfs/locations"
            library = Path(temp) / "libSelection.dylib"
            subprocess.run(["swiftc", "-D", "BTFS_SERVER", "-warnings-as-errors", "-emit-library",
                            host / "Locations.swift", host / "LocationPanel.swift", host / "LocationWorkspace.swift",
                            "-o", library], check=True)
            flags = ["-DBTFS_QUALIFICATION", library]
        subprocess.run(["clang", *flags, "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
                        "-I", prefix / "include", "-I", NATIVE,
                        NATIVE / "Server.c", HERE / "Probe.c", "-L", prefix / "lib",
                        "-lcurl", "-Wl,-rpath," + str(prefix / "lib"), "-o", binary], check=True)
        for name, protocol in (("sftp", SFTP), ("ftp", FTP), ("ftps", FTPS)):
            if not args.protocol or args.protocol == name:
                with TemporaryDirectory(dir=temp) as folder:
                    await exercise(binary, Path(folder), protocol, args.large, args.btfs)


if __name__ == "__main__":
    asyncio.run(main())
