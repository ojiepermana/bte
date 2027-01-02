"""Exercise the operator path on private images only, never on an existing device."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from volumes import check, operator_test


def rejected(action, reason):
    try:
        action()
    except RuntimeError as error:
        check(reason in str(error), str(error))
        return
    raise AssertionError("unexpected acceptance")


def exercise(work):
    def run(name, parent, kind, prompt):
        client = work / name
        client.mkdir()
        operator_test(client, parent, kind, prompt)

    ordinary = work / "ordinary"
    ordinary.mkdir()
    for kind in ("disk", "mounted"):
        before = ordinary.stat().st_mtime_ns
        rejected(lambda: run(kind, ordinary, kind, None), "identify rejected")
        check(not list(ordinary.iterdir()) and ordinary.stat().st_mtime_ns == before, "early write")
    print("ordinary folder rejected before scratch creation for both profiles", flush=True)
    disk = work / "mount"
    parent = disk / "private"
    for name in ("original", "replacement"):
        subprocess.run(["hdiutil", "create", "-size", "96m", "-fs", "APFS", "-type", "SPARSE",
                        "-volname", "Test015", work / name], check=True, timeout=90,
                       stdout=subprocess.DEVNULL)

    def attach(name):
        subprocess.run(["hdiutil", "attach", "-nobrowse", "-mountpoint", disk,
                        work / (name + ".sparseimage")], check=True, timeout=60,
                       stdout=subprocess.DEVNULL)
        check(disk.is_mount(), "image not mounted")

    def detach():
        subprocess.run(["hdiutil", "detach", disk], check=True, timeout=60, stdout=subprocess.DEVNULL)

    def cycle(phase, direction):
        if phase == "detach":
            detach()
        elif phase == "attach":
            attach("original")

    def replace(phase, direction):
        if phase == "detach":
            name[0] = next(parent.iterdir()).name
            detach()
        elif phase == "attach":
            attach("replacement")
            parent.mkdir()
            scratch = parent / name[0]
            scratch.mkdir()
            (scratch / "part").write_bytes(b"keep")

    name = [None]
    attach("original")
    try:
        parent.mkdir()
        alias = work / "alias"
        alias.symlink_to(parent)
        rejected(lambda: run("linked", alias, "fixtureImage", None), "identify rejected")
        run("roundtrip", parent, "fixtureImage", cycle)
        check(not list(parent.iterdir()), "test scratch not removed")
        rejected(lambda: run("still-live", parent, "fixtureImage", lambda *_: None), "absent rejected")
        retained = next(parent.iterdir())
        check((retained / "part").stat().st_size == 1 << 20, "unexpected cleanup on failure")
        retained.rename(disk / "retained")
        rejected(lambda: run("swap", parent, "fixtureImage", replace), "volume or directory replaced")
        check((parent / name[0] / "part").read_bytes() == b"keep", "foreign scratch changed")
        print("attached, symlink and substituted volume refused, foreign file preserved")
    finally:
        if disk.is_mount():
            detach()


if __name__ == "__main__":
    os.umask(0o077)
    folder = Path(tempfile.mkdtemp(dir="/private/tmp"))
    try:
        exercise(folder)
    finally:
        if not (folder / "mount").is_mount():
            shutil.rmtree(folder)
