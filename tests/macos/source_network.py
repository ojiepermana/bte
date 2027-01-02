"""Real SFTP and MinIO with one private source journal. See servers/README.md."""
import asyncio
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import uuid
import xml.etree.ElementTree as ET

import s3
import source
from servers import loopback as ssh


def transfer(base, origin, env, fixture, port, auth, command):
    root = fixture.root
    size = fixture.source.stat().st_size
    digest = hashlib.sha256(fixture.source.read_bytes()).hexdigest()
    bucket = "test-" + uuid.uuid4().hex
    now = int(time.time())
    profile = dict(observed=now, expires=now+3600, account="synthetic", revision="1",
                   origin=origin, bucket=bucket, region="us-east-1", virtual=False,
                   versioned=True, conditional=True, partSHA256=False, emptyPart=True,
                   minimum=5*s3.MIB, maximum=5*1024*s3.MIB, count=10000, prefix="test/")
    (root / "profile").write_text(json.dumps(profile))
    for name in ("events", "peer", "part"):
        (root / name).touch()

    def request(path, body=None):
        config = 'user = "{}:{}"\n'.format(env["S3_TEST_ACCESS"], env["S3_TEST_SECRET"])
        args = ["/usr/bin/curl", "-q", "-fsS", "--noproxy", "*", "-K", "-",
                "--aws-sigv4", "aws:amz:us-east-1:s3", "-H",
                "x-amz-content-sha256: " + hashlib.sha256(body or b"").hexdigest()]
        if body is not None:
            (root / "payload").write_bytes(body)
            args += ["-X", "PUT", "--data-binary", "@" + str(root / "payload")]
        return subprocess.check_output([*args, origin + "/" + bucket + path], input=config.encode())

    def upload(stop=None):
        child = subprocess.run([base / "probe", "upload"], cwd=root, capture_output=True, text=True,
                               env=dict(env, STOP=stop or ""), timeout=120)
        assert child.returncode == (-signal.SIGKILL if stop else 0), child.stdout
        if not stop:
            assert child.stdout.strip() == "verified"

    def sftp(action):
        output = subprocess.check_output([base / "sftp", "3", str(port), str(action), str(size), "0", "normal"],
                                         cwd=root, env=auth, timeout=120)
        result = ssh.Result(*map(int, output.split()))
        assert result.status == ssh.COMPLETE and result.incoming == size and not result.reconcile, result
        assert result.outgoing == (size if action == ssh.UPLOAD else 0)
        return digest

    def version():
        history = ET.fromstring(request("/?prefix=test%2Fresult&versions="))
        versions = history.findall("{*}Version")
        assert len(versions) == 1 and not history.findall("{*}DeleteMarker")
        return versions[0].findtext("{*}VersionId")

    def clean(sequence, expected, unavailable=None):
        child = fixture.launch("clean", sequence, 100, LOOPBACK="1")
        try:
            for line in child.stdout:
                if not line.startswith("observe "):
                    assert line.strip() == expected, line
                    break
                route = int(line.split()[1])
                if unavailable == route:
                    reply = ""
                else:
                    reply = sftp(ssh.COMPARE) if route == 1 else version()
                print(reply, file=child.stdin, flush=True)
            else:
                raise AssertionError("missing decision")
            assert child.wait(timeout=15) == 0
        finally:
            if child.poll() is None:
                child.kill()
                child.wait()

    request("/", b"")
    request("/?versioning=", b'<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/">'
            b'<Status>Enabled</Status></VersioningConfiguration>')
    fixture.run("init", json.dumps([source.plan(routes=[(1, False), (2, True)])]))
    sftp(ssh.UPLOAD)
    remote = root / "server/data/part.bin"
    stamp = remote.stat()
    shutil.copyfile(remote, fixture.target)
    fixture.run("record", 1, 10)
    if command:
        upload("response")
        fixture.run(command, 2, 11)
        clean(3, "4 open keep 1 2 10")
    else:
        upload("part9")
        parts = json.loads((root / "upload.json").read_text())["parts"]
        assert sum(part["size"] for part in parts.values() if part["tag"]) * 100 == size * 72
        clean(2, "3 open hold 1 2 10")
    assert fixture.source.exists()
    upload()
    proof = json.loads((root / "upload.json").read_text())["proof"]
    assert proof["version"] == version() and proof["observed"] == digest
    (root / "target2").write_bytes(request("/test/result"))
    fixture.run("record", 2, 20, VERSION=proof["version"])
    if command:
        clean(5, "6 open keep 2 2 20")
        assert fixture.source.exists()
        if command == "cancel":
            fixture.run("resume", 6, 100, code=2)
        else:
            fixture.run("resume", 6, 100)
            clean(7, "8 deleted delete 2 2 20")
    else:
        # An earlier valid proof cannot authorize deletion without fresh
        # readback permission or access to the current version.
        clean(4, "5 open hold 2 2 20", unavailable=1)
        clean(5, "6 open hold 2 2 20", unavailable=2)
        assert fixture.source.exists()
        clean(6, "7 deleted delete 2 2 20")
        assert not fixture.source.exists()
    events = (root / "events").read_text().splitlines()
    assert [e for e in events if e.startswith("part")] == [
        "part" + str(n) for n in range(1, 2 if command else 14)]
    assert events.count("response") == 1 and remote.stat().st_mtime_ns == stamp.st_mtime_ns
    print("AC2", command or "72% (9/13 parts, 100 MiB)", "1/2 then 2/2, one SFTP upload, one S3 version", flush=True)


async def exercise(base, origin, env):
    for command in (None, "pause", "cancel"):
        fixture = source.Fixture(base)
        (fixture.root / "server/data").mkdir(parents=True)
        ssh.payload(fixture.source, (1 if command else 100)*s3.MIB)
        key = ssh.asyncssh.generate_private_key("ssh-ed25519")
        password = secrets.token_urlsafe(24)
        auth = dict(HOME=str(fixture.root), TEST_PASSWORD=password,
                    TEST_PIN=key.get_fingerprint("sha256").split(":")[1] + "=")
        async with ssh.service(fixture.root, ssh.SFTP, password, key) as (port, _):
            await asyncio.to_thread(transfer, base, origin, env, fixture, port, auth, command)


if __name__ == "__main__":
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp).resolve()
        prefix = Path(sys.prefix)
        source.build(directory)
        s3.build(directory)
        subprocess.run(["clang", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
                        "-I", prefix / "include", "-I", ssh.NATIVE,
                        ssh.NATIVE / "Server.c", ssh.HERE / "Probe.c", "-L", prefix / "lib",
                        "-lcurl", "-Wl,-rpath," + str(prefix / "lib"), "-o", directory / "sftp"], check=True)
        s3.local(directory, lambda *args: asyncio.run(exercise(*args)))
