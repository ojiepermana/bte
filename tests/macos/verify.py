"""Run from a logged-in Mac. No access to product databases or screen pixels."""
import os
from pathlib import Path
import platform
import re
import resource
import signal
import sqlite3
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
HOSTS = [("bdsm", 11, 101), ("btfs", 22, 202)]


def run(*args, cwd=ROOT, timeout=180):
    print("+", *args, flush=True)
    return subprocess.run(args, cwd=cwd, check=True, timeout=timeout,
                          stdout=subprocess.PIPE, text=True).stdout.strip()


def require(condition, error):
    if not condition:
        raise RuntimeError(error)


def launch(folder, name, expected):
    with subprocess.Popen([folder / name], cwd=folder, stdout=subprocess.PIPE,
                          text=True) as child:
        try:
            print(run(folder / "window", str(child.pid), timeout=23))
            require(child.poll() is None, "desktop exited early")
        finally:
            if child.poll() is None:
                child.terminate()
            try:
                output, _ = child.communicate(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
                raise
        print(output.strip())
        require(output.splitlines() == [f"{name.upper()} previous={expected}"],
                "unexpected restart value")


def scalar(db):
    return run("sqlite3", "-readonly", db, "SELECT marker FROM note ORDER BY id")


def limit_file_size():
    # Only the child is constrained. The low marker fits, the high one cannot.
    signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
    resource.setrlimit(resource.RLIMIT_FSIZE, (1024, 1024))


def verify_dependencies(deps, libs):
    # The count is the weight of the edge. New probe calls change it.
    edges = deps.splitlines()
    linked = libs.splitlines()
    require(len(edges) == 2 and edges[1] == "skipped=0"
            and re.fullmatch(r"apps/probe -> packages/bte \([1-9][0-9]*\)", edges[0])
            and len(linked) == 2 and linked[0].endswith("/probe:")
            and linked[1].split()[:1] == ["/usr/lib/libSystem.B.dylib"], "unexpected dependency")


def verify(folder):
    print(platform.mac_ver()[0], platform.machine(), sqlite3.sqlite_version)
    require(platform.system() == "Darwin" and platform.machine() == "arm64"
            and int(platform.mac_ver()[0].split(".")[0]) >= 15, "requires Mac arm64")
    version = run("blood", "version")
    print(version, run("clang", "--version").splitlines()[0], run("sqlite3", "-version"))
    require(version.split()[:2] == ["blood", "0.0.23"], version)
    for action in ["check", "lint", "test"]:
        print(run("blood", action))
    for target in ["probe", "bdsm", "btfs"]:
        print(run("blood", "build", target + ".main", "-o", folder / target))

    deps = run("blood", "map", "--deps", "probe")
    libs = run("otool", "-L", folder / "probe")
    print(deps, libs, sep="\n")
    verify_dependencies(deps, libs)
    require(run("blood", "map", "--deps", "bte") == "skipped=0", "core dependency")
    failed = subprocess.run([folder / "probe"], cwd=folder, capture_output=True,
                            timeout=10, text=True, preexec_fn=limit_file_size)
    print("limited probe", failed.returncode, failed.stdout.strip())
    require(failed.returncode == 1 and failed.stdout.strip() ==
            "offset=4294967313 reads=0 callbacks=0 status=-1", "native I/O failure lost")
    output = run(folder / "probe", cwd=folder, timeout=10)
    print(output)
    require(output.splitlines() == [
        "offset=4294967313 reads=2 callbacks=2 status=0",
        "offset=4294967313 reads=1 callbacks=1 status=1",
    ], "incorrect progress or cancellation")

    run("swiftc", ROOT / "tests/macos/window.swift", "-o", folder / "window")
    for name, seed, replacement in HOSTS:
        launch(folder, name, 0)
        db = folder / (name + ".sqlite3")
        require(scalar(db) == str(seed), "wrong seed")
        run("sqlite3", db, f"UPDATE note SET marker={replacement}")
    for name, _, replacement in HOSTS:
        launch(folder, name, replacement)
    for name, _, replacement in HOSTS:
        db = folder / (name + ".sqlite3")
        require(scalar(db) == str(replacement), "marker changed")
    for name, _, _ in HOSTS:
        db = folder / (name + ".sqlite3")
        run("sqlite3", db, "UPDATE note SET marker=101.5")
        invalid = subprocess.run([folder / name], cwd=folder, capture_output=True, timeout=10)
        print(name, invalid.returncode, invalid.stderr.decode().strip())
        require(invalid.returncode == 1 and b"invalid marker" in invalid.stderr
                and scalar(db) == "101.5", "fractional marker silently converted")
        bad = b"invalid sqlite file" * 32
        db.write_bytes(bad)
        failed = subprocess.run([folder / name], cwd=folder, capture_output=True, timeout=10)
        print(name, failed.returncode, failed.stderr.decode().strip())
        require(failed.returncode == 1 and b"SQLite:" in failed.stderr
                and db.read_bytes() == bad, "damaged store not handled safely")


if __name__ == "__main__":
    os.environ["BDSM_DEMO"] = "1"
    os.environ["BTFS_DEMO"] = "1"
    with tempfile.TemporaryDirectory() as directory:
        verify(Path(directory))
    print(run(sys.executable, ROOT / "tests/macos/journal.py"))
    print(run(sys.executable, ROOT / "tests/macos/desktop.py"))
    print("PASS")
