"""Run from a logged-in Mac. No access to product databases or screen pixels."""
from pathlib import Path
import platform
import sqlite3
import subprocess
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

    deps = run("blood", "map", "--deps", "probe", "bte")
    libs = run("otool", "-L", folder / "probe")
    print(deps, libs, sep="\n")
    require("apps/probe -> packages/bte" in deps and "ui" not in deps.lower()
            and len(libs.splitlines()) == 2 and "/libSystem." in libs, "unexpected dependency")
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
        bad = b"invalid sqlite file" * 32
        db.write_bytes(bad)
        failed = subprocess.run([folder / name], cwd=folder, capture_output=True, timeout=10)
        print(name, failed.returncode, failed.stderr.decode().strip())
        require(failed.returncode == 1 and b"SQLite:" in failed.stderr
                and db.read_bytes() == bad, "damaged store not handled safely")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        verify(Path(directory))
    print("PASS")
