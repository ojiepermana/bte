"""Mount only a private loopback WebDAV fixture. Requires WsgiDAV and Cheroot."""
from pathlib import Path
import os
import shutil
import socket
import subprocess
import tempfile
import time

from volumes import exercise, check


def mounted(path):
    return any(f" on {path} (" in line for line in
               subprocess.check_output(["mount"], text=True).splitlines())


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
                check((mount / "tree/source").read_bytes() == (work / "local/part").read_bytes(),
                      "server content changed across reconnect")
                # A fresh approval uses a new private tree, never the old part.
                with tempfile.TemporaryDirectory(dir=work) as client:
                    with tempfile.TemporaryDirectory(dir=mount) as scratch:
                        exercise(Path(client), Path(scratch), "mounted")
            else:
                exercise(work, mount, "mounted")
            subprocess.run(["umount", mount], check=True, timeout=60)
            check(not mounted(mount), "mount remained active")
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
