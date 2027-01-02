"""Mount only a private loopback WebDAV fixture. Requires WsgiDAV and Cheroot."""
from pathlib import Path
import hashlib
import json
import os
import shutil
import socket
import subprocess
import tempfile
import time

from volumes import exercise, check, offline_state, snapshot, wait_webdav_revision


def mounted(path):
    return any(f" on {path} (" in line for line in
               subprocess.check_output(["mount"], text=True).splitlines())


def checkpoint(work, mount, share, direction):
    """Pause both clients across the same unmount and reconnect."""
    client = work / direction
    local = client / "local"
    remote = mount / direction
    local.mkdir(parents=True)
    remote.mkdir()
    upload = direction == "upload"
    source, target = (local, remote) if upload else (remote, local)
    payload = bytes(range(256)) * 10001
    (source / "source").write_bytes(payload)
    part = target / "part"
    receipt = client / "receipt"
    name = "part" if upload else "source"
    backing = share / direction / name

    def run(command, code):
        result = subprocess.run([work / "probe", command, "mounted", remote, direction],
                                cwd=client, capture_output=True, text=True, timeout=45)
        check(result.returncode == code, (direction, command, result.returncode, result.stdout))
        return result.stdout.strip()

    def identity():
        obj = (remote / name).stat()
        return (json.loads(run("identify", 0)), obj.st_ino,
                None if upload else (obj.st_mtime_ns, obj.st_ctime_ns))

    if not upload:
        wait_webdav_revision(remote / "source")
    run("start", 3)
    journal = receipt.read_bytes()
    check(json.loads(journal)["end"] == 1 << 20 and part.read_bytes() == payload[:1 << 20],
          "missing partial receipt")
    before = identity()
    original = snapshot(backing)
    local_file = local / ("source" if upload else "part")
    saved = snapshot(local_file)
    yield

    offline = offline_state(mount, remote)
    run("resume", 2)
    check(offline == offline_state(mount, remote) and receipt.read_bytes() == journal and
          snapshot(local_file) == saved and snapshot(backing) == original, "offline mutation")
    print(direction, "offline held at 1 MiB, no replacement or mutation", flush=True)
    yield

    check(receipt.read_bytes() == journal and snapshot(backing) == original, "changed during mount")
    if identity() != before:
        run("resume", 2)
        check(receipt.read_bytes() == journal and snapshot(local_file) == saved and
              snapshot(backing) == original, "changed identity allowed mutation")
        print(direction, "new identity or revision, held without mutation", flush=True)
    else:
        check(run("resume", 0) == hashlib.sha256(payload).hexdigest() and
              part.read_bytes() == payload and (source / "source").read_bytes() == payload,
              "stable share restart")
        print(direction, "resumed original receipt, full readback", flush=True)


def network(work):
    share = work / "share"
    mount = work / "nas"
    share.mkdir()
    mount.mkdir()
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    url = f"http://127.0.0.1:{port}/"
    server = subprocess.Popen(["wsgidav", "--no-config", "--host=127.0.0.1", f"--port={port}",
                               "--auth=anonymous", "--root=" + str(share)],
                              stdout=subprocess.DEVNULL)
    try:
        time.sleep(2)
        check(server.poll() is None, "isolated server failed")
        for attempt in range(2):
            subprocess.run(["/sbin/mount_webdav", "-o", "nobrowse", url, mount],
                           check=True, timeout=180)
            check(mounted(mount), "no live mount")
            if attempt:
                for client in clients:
                    check(next(client, None) is None, "unfinished reconnect")
                check((mount / "tree/source").read_bytes() == (work / "local/part").read_bytes(),
                      "server content changed across reconnect")
                # A fresh approval uses a new private tree, never the old part.
                with tempfile.TemporaryDirectory(dir=work) as client:
                    with tempfile.TemporaryDirectory(dir=mount) as scratch:
                        exercise(Path(client), Path(scratch), "mounted")
            else:
                exercise(work, mount, "mounted")
                clients = [checkpoint(work, mount, share, d) for d in ("upload", "download")]
                for client in clients:
                    next(client)
            subprocess.run(["umount", mount], check=True, timeout=60)
            check(not mounted(mount), "mount remained active")
            if not attempt:
                for client in clients:
                    next(client)
            result = subprocess.run([work / "probe", "resume", "mounted"], cwd=work, timeout=45)
            check(result.returncode == 2 and not (mount / "tree").exists(), "detached share accepted")
        print("AC-1 network fixture detached twice, reconnected and verified")
    finally:
        try:
            if mounted(mount):
                subprocess.run(["umount", mount], check=True, timeout=60)
        finally:
            server.terminate()
            server.wait(timeout=10)


if __name__ == "__main__":
    os.umask(0o077)
    folder = Path(tempfile.mkdtemp(dir="/private/tmp"))
    try:
        network(folder)
    finally:
        if not mounted(folder / "nas"):
            shutil.rmtree(folder)
