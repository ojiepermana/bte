"""Exercise native accessibility in the two test processes only."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        driver = folder / "desktop.dylib"
        subprocess.run(["clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                        ROOT / "tests/macos/desktop.m", "-o", driver], check=True)
        for host in ("bdsm", "btfs"):
            binary = folder / host
            subprocess.run(["blood", "build", host + ".main", "-o", binary],
                           cwd=ROOT, check=True)
            result = subprocess.run(
                [binary], cwd=folder, timeout=15, check=True, stdout=subprocess.PIPE, text=True,
                env=dict(os.environ, BDSM_DEMO="1", BTFS_DEMO="1", DYLD_INSERT_LIBRARIES=str(driver)))
            print(result.stdout, end="")
            if "AX complete" not in result.stdout.splitlines():
                raise RuntimeError(f"{host} closed before completing AX checks")


if __name__ == "__main__":
    main()
