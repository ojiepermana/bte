"""Check the Blood workspace or one independent target without launching UI."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TARGETS = ("bte", "bdsm", "btfs", "workspace")


def check(target, folder):
    env = dict(os.environ, BLOOD_NO_VERDICT_CACHE="1")
    stage = "prepare"
    try:
        if target == "bte":
            cwd = folder / "bte"
            shutil.copytree(ROOT / "packages/bte", cwd, ignore=shutil.ignore_patterns(".blood"))
            env.update(BLOOD_OFFLINE="1", BLOOD_PKG_CACHE=str(folder / "cache"))
        else:
            cwd = folder
            members = ("apps", "packages", "shared")
            if target == "workspace":
                shutil.copyfile(ROOT / "workspace.blood", cwd / "workspace.blood")
            else:
                members = [f"apps/{target}", "shared/desktop"]
                if target == "bdsm":
                    members.append("packages/bte")
                (cwd / "workspace.blood").write_text(
                    'Workspace { toolchain: "0.0.23"\n'
                    f'    members: {json.dumps(members)}\n}}\n')
            for member in members:
                shutil.copytree(ROOT / member, cwd / member, ignore=shutil.ignore_patterns(".blood"))
            lock = (ROOT / "package.lock").read_bytes()
            (cwd / "package.lock").write_bytes(lock)

        commands = [("check",), ("lint",)]
        if target == "bte":
            commands.append(("test",))
        else:
            entry = "probe" if target == "workspace" else target
            commands.append(("build", entry + ".main", "-o", str(folder / "binary")))
        for command in commands:
            stage = command[0]
            print(f"[{target}] {' '.join(command[:2])}", flush=True)
            subprocess.run(["blood", *command], cwd=cwd, env=env, check=True, timeout=180)
            if target != "bte" and (cwd / "package.lock").read_bytes() != lock:
                raise ValueError("package.lock changed")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"FAIL [{target}] {stage}: {error}", file=sys.stderr)
        return False
    print(f"PASS [{target}]", flush=True)
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", nargs="?", default="all", choices=("all", *TARGETS))
    args = parser.parse_args()
    try:
        version = subprocess.check_output(["blood", "version"], text=True, timeout=15)
        if version.split()[:2] != ["blood", "0.0.23"]:
            raise ValueError("expected Blood 0.0.23")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(f"FAIL [{args.target}] version: {error}")
    for target in TARGETS if args.target == "all" else (args.target,):
        with tempfile.TemporaryDirectory() as temp:
            if not check(target, Path(temp)):
                return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
