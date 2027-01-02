"""Private BTFS qualification, never accepts remote addresses or credentials."""
import argparse
from pathlib import Path
import os
import subprocess
import tempfile
import threading

import gcs
import s3

ROOT = Path(__file__).resolve().parents[2]
SOURCES = sorted((ROOT / "apps/btfs/locations").glob("*.swift"))


def cloud(folder, provider):
    module = gcs if provider == "GCS" else s3
    module.build(folder, btfs_sources=SOURCES)
    if provider == "S3":
        s3.local(folder, lambda root, origin, env: s3.exercise(root, origin, env, btfs=True))
        return
    with gcs.Server(("127.0.0.1", 0), gcs.Handler) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            gcs.Job(server, folder).run("read", "held", 2)
            job = gcs.Job(server, folder)
            job.ordered = True
            job.run("read", "read 9007199254740993")
            gcs.check((job.folder / "copy").read_bytes() == b"123456789", "GCS content")
            job = gcs.Job(server, folder, "raced")
            job.ordered = True
            job.run("read", "conflict", 2)
            gcs.Job(server, folder, "cycle").run("read", "held", 2)
            gcs.Job(server, folder).upload().run("upload", "verified")
            job = gcs.Job(server, folder, "race-final").upload(gcs.BLOCK + 9)
            job.run("upload", "conflict", 2)
            gcs.check(job.versions == 0, "race committed")
            print("BTFS GCS loopback · read, upload, pagination and generation conflicts OK")
        finally:
            server.shutdown()
            thread.join()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--large", action="store_true")
    parser.add_argument("--minio", action="store_true")
    args = parser.parse_args()
    os.umask(0o077)
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        binary = root / "locations"
        subprocess.run(["swiftc", "-O", "-D", "BTFS_QUALIFICATION", "-warnings-as-errors",
                        *SOURCES, ROOT / "tests/macos/LocationsProbe.swift", "-o", binary], check=True)
        subprocess.run([binary, *(["--large"] if args.large else [])], cwd=root,
                       env=dict(HOME=temp, TMPDIR=temp, CFFIXED_USER_HOME=temp), check=True)
    for provider in (["GCS", "S3"] if args.minio else ["GCS"]):
        with tempfile.TemporaryDirectory() as temp:
            cloud(Path(temp), provider)


if __name__ == "__main__":
    main()
