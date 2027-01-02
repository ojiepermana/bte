"""AC-1. Use operator options only with an exclusively controlled test location."""
import argparse
import hashlib
import json
import os
import secrets
import stat
from contextlib import contextmanager
from pathlib import Path
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]


def check(ok, message):
    if not ok:
        raise RuntimeError(message)


def build(work):
    binary = work / "probe"
    src = ROOT / "shared/macos"
    btfs = ROOT / "apps/btfs/locations"
    extra = ["-D", "BTFS_VOLUME", btfs / "Locations.swift", btfs / "Volumes.swift",
             btfs / "LocationPanel.swift", btfs / "LocationWorkspace.swift"] if os.getenv("BTFS_VOLUME") == "1" else []
    subprocess.run(["swiftc", *extra, "-D", "TEST_IMAGE", "-warnings-as-errors", src / "Reservations.swift",
                    src / "LocalPath.swift", src / "volumes/Volume.swift",
                    ROOT / "tests/macos/VolumeProbe.swift", "-o", binary], check=True, timeout=90)


def wait_webdav_revision(source):
    # After a write or rename the macOS client can report local nanoseconds
    # until it reads the whole second timestamps from the loopback server.
    deadline = time.monotonic() + 10
    while True:
        check(source.name in os.listdir(source.parent), "missing WebDAV source")
        info = source.stat()
        if info.st_mtime_ns % 1_000_000_000 == 0 and info.st_ctime_ns % 1_000_000_000 == 0:
            return
        check(time.monotonic() < deadline, "WebDAV source revision did not settle")
        time.sleep(0.05)


def exercise(work, mounted, kind):
    build(work)
    binary = work / "probe"
    local = work / "local"
    local.mkdir()
    mount = mounted or work / "disk"
    remote = mount / "tree"
    payload = bytes(range(256)) * 10001
    expected = hashlib.sha256(payload).hexdigest()

    def run(command, direction="upload", code=0):
        result = subprocess.run([binary, command, kind, remote, direction],
                                cwd=work, capture_output=True, text=True, timeout=45,
                                env=dict(os.environ, CFFIXED_USER_HOME=str(work), HOME=str(work)))
        check(result.returncode == code, (command, direction, result.returncode, result.stdout, result.stderr))
        return result.stdout.strip()

    def attach(image="volume"):
        subprocess.run(["hdiutil", "attach", "-nobrowse", "-mountpoint", mount,
                        work / (image + ".sparseimage")], check=True, timeout=60, stdout=subprocess.DEVNULL)

    def detach():
        subprocess.run(["hdiutil", "detach", mount], check=True, timeout=60, stdout=subprocess.DEVNULL)

    def image(name):
        subprocess.run(["hdiutil", "create", "-size", "96m", "-fs", "APFS", "-type", "SPARSE",
                        "-volname", "Test015", work / name], check=True, timeout=90,
                       stdout=subprocess.DEVNULL)

    if not mounted:
        image("volume")
        attach()
    try:
        remote.mkdir()
        (local / "source").write_bytes(payload)
        run("start", code=3)
        part = remote / "part"
        prefix = part.read_bytes()
        check(prefix == payload[:1 << 20], "checkpoint")
        if os.getenv("BTFS_VOLUME") == "1":
            run("swapped", code=2)
        run("uncontrolled", code=2)
        run("denied", code=2)
        if not mounted:
            detach()
            run("resume", code=2)
            check(not remote.exists(), "replacement directory")
            image("replacement")
            attach("replacement")
            remote.mkdir()
            part.write_bytes(prefix)
            run("resume", code=2)
            check(part.read_bytes() == prefix, "replacement disk")
            detach()
            attach()
        remote.rename(mount / "old")
        remote.mkdir()
        run("resume", code=2)
        check(not part.exists(), "replacement parent")
        remote.rmdir()
        (mount / "old").rename(remote)
        part.rename(remote / "saved")
        part.write_bytes(prefix)
        run("resume", code=2)
        check(part.read_bytes() == prefix, "foreign part")
        part.unlink()
        (remote / "saved").rename(part)
        part.write_bytes(b"x" + prefix[1:])
        run("resume", code=2)
        part.write_bytes(prefix)
        check(run("resume") == expected and part.read_bytes() == payload, "upload")
        check("part" in run("list").splitlines(), "list")
        print("AC-1 upload, list, owner, rights, replacement, prefix, full readback", flush=True)
        part.rename(remote / "source")
        if mounted:
            wait_webdav_revision(remote / "source")
        run("start", "download", code=3)
        if not mounted:
            detach()
            run("resume", code=2)
            attach()
        check(run("resume", "download") == expected and (local / "part").read_bytes() == payload, "download")
        check((remote / "source").read_bytes() == payload, "source changed")
        print("AC-1 download, restart, source preserved", expected)
    finally:
        if not mounted and mount.is_mount():
            detach()


def operator_prompt(phase, direction):
    instructions = {
        "ready": "Confirm exclusive control of this isolated test location. Type READY",
        "detach": "Safely unmount the test volume now. Leave it detached. Type DETACH",
        "attach": "Remount and authenticate the same test volume at its original path. Type ATTACH",
    }
    check(input(f"{direction}: {instructions[phase]}: ") == phase.upper(), "operator stopped")


def snapshot(path):
    info = path.lstat()
    check(stat.S_ISREG(info.st_mode) and info.st_nlink == 1, "unexpected file type")
    return info.st_ino, info.st_size, info.st_mtime_ns, hashlib.sha256(path.read_bytes()).hexdigest()


def offline_state(mount, remote):
    # Include every ancestor below the old mount, even when the OS leaves
    # an empty mountpoint behind. Only ENOENT is evidence of absence.
    state = []
    path = mount
    for name in ("", *remote.relative_to(mount).parts):
        path = path / name
        try:
            info = path.lstat()
        except FileNotFoundError:
            state.append(None)
            continue
        check(path != remote and stat.S_ISDIR(info.st_mode), "replacement at scratch path")
        state.append((info.st_dev, info.st_ino, info.st_mtime_ns, info.st_ctime_ns))
    return state


def operator_test(work, parent, kind, prompt):
    """Caller controls an exclusive test tree. No device management or recursive deletion."""
    build(work)
    check(parent.is_absolute() and ".." not in parent.parts, "absolute physical path required")
    binary = work / "probe"
    remote = parent / ("bte015-" + secrets.token_hex(16))

    def run(action, path=remote, direction="upload", code=0):
        result = subprocess.run([binary, action, kind, path, direction], cwd=work,
                                capture_output=True, text=True, timeout=45)
        check(result.returncode == code, f"{action} rejected or unexpected exit {result.returncode}")
        return result.stdout.strip()

    def identity(path):
        return json.loads(run("identify", path))

    @contextmanager
    def pinned(path, expected):
        fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
        try:
            check(identity(path) == expected and os.path.samestat(os.fstat(fd), path.lstat())
                  and os.fstat(fd).st_ino == int(expected["inode"]), "directory changed")
            yield fd
        finally:
            os.close(fd)

    root = identity(parent)
    mount = Path(root["mount"])
    check(mount == parent or mount in parent.parents, "outside mount")
    prompt("ready", kind)
    payload = bytes(range(256)) * 10001
    digest = hashlib.sha256(payload).hexdigest()
    local = work / "local"
    local.mkdir()
    (local / "source").write_bytes(payload)
    with pinned(parent, root) as fd:
        os.mkdir(remote.name, 0o700, dir_fd=fd)
    print("Private test directory:", remote.name, flush=True)
    tree = identity(remote)
    check(tree["volume"] == root["volume"] and tree["mount"] == root["mount"], "unexpected subtree")
    part = remote / "part"
    receipt = work / "receipt"

    def verify_tree():
        check(identity(parent) == root and identity(remote) == tree, "volume or directory replaced")

    for direction in ("upload", "download"):
        verify_tree()
        run("start", direction="downloadPart" if direction == "download" else direction, code=3)
        partial = part if direction == "upload" else local / "part"
        check(partial.read_bytes() == payload[:1 << 20], "wrong checkpoint")
        journal = receipt.read_bytes()
        record = json.loads(journal)
        check(record["end"] == 1 << 20 and record["sha256"] == digest, "wrong receipt")
        frozen = snapshot(part)
        check(frozen[0] == record["partID" if direction == "upload" else "sourceID"],
              "unexpected remote object")
        local_state = {item.name: snapshot(item) for item in local.iterdir()}
        prompt("detach", direction)
        run("absent", mount)
        offline = offline_state(mount, remote)
        run("resume", code=2)
        run("absent", mount)
        check(offline_state(mount, remote) == offline, "replacement directory")
        check(receipt.read_bytes() == journal and local_state ==
              {item.name: snapshot(item) for item in local.iterdir()}, "offline mutation")
        print(direction, "detached, held, receipt and local files unchanged, no replacement", flush=True)
        prompt("attach", direction)
        verify_tree()
        check(snapshot(part) == frozen and receipt.read_bytes() == journal, "changed while detached")
        check(run("resume") == digest and partial.read_bytes() == payload, "resume mismatch")
        check(part.read_bytes() == payload and (local / "source").read_bytes() == payload,
              "source changed")
        if direction == "upload":
            check("part" in run("list").splitlines(), "listing failed")
            uploaded = snapshot(part)
        print(direction, "resumed and verified", digest, flush=True)

    # No cleanup on failure. Remove only the verified file and its empty parent.
    with pinned(parent, root) as base, pinned(remote, tree) as folder:
        check(snapshot(part) == uploaded and os.listdir(folder) == ["part"], "unexpected cleanup content")
        info = os.stat("part", dir_fd=folder, follow_symlinks=False)
        check(stat.S_ISREG(info.st_mode) and info.st_ino == uploaded[0] and info.st_nlink == 1,
              "cleanup file replaced")
        os.unlink("part", dir_fd=folder)
        verify_tree()
        check(os.path.samestat(os.fstat(folder), os.stat(remote.name, dir_fd=base, follow_symlinks=False)),
              "cleanup directory replaced")
        os.rmdir(remote.name, dir_fd=base)
    print(kind, "AC-1 operator path complete", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--external", type=Path, help="private scratch parent on a test disk")
    group.add_argument("--mounted", type=Path, help="private scratch parent on a network mount")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(dir="/private/tmp") as folder:
        if args.mounted or args.external:
            operator_test(Path(folder), args.mounted or args.external,
                          "mounted" if args.mounted else "disk", operator_prompt)
        else:
            exercise(Path(folder), None, "fixtureImage")
