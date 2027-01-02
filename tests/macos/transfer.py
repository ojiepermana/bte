"""Scope 029. Use only a private APFS fixture and the offline BTE decision probe."""
import os
from pathlib import Path
import signal
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
HOST = ROOT / "apps/btfs"
SHARED = ROOT / "shared/macos"


def main():
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory).resolve()
        subprocess.run(["blood", "build", "probe.main", "-o", root / "policy"], check=True)
        subprocess.run(["swiftc", "-warnings-as-errors", "-D", "BTE_LOCAL_QUALIFICATION",
                        "-D", "BTFS_TRANSFER", "-D", "BTFS_QUALIFICATION",
                        *[HOST / "locations" / (name + ".swift")
                          for name in ("Locations", "Operations", "Qualification")],
                        *sorted((HOST / "transfers").glob("*.swift")),
                        *[SHARED / (name + ".swift") for name in ("Reservations", "LocalPath", "SourceCleanup")],
                        ROOT / "tests/macos/TransferProbe.swift", "-o", root / "transfer"], check=True)
        env = dict(HOME=directory, TMPDIR=directory, CFFIXED_USER_HOME=directory)
        crashed = subprocess.run([root / "transfer", "crash"], cwd=root, env=env, timeout=90)
        if crashed.returncode != -signal.SIGKILL:
            raise AssertionError("acceptance fault not reached")
        for phase in ("recover", "start", "resume", "decisions"):
            subprocess.run([root / "transfer", phase], cwd=root, check=True, timeout=90,
                           env=env)


if __name__ == "__main__":
    main()
