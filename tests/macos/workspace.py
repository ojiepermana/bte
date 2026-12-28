"""Exercise HEAD from two clean checkouts. Only the temporary copies are edited."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def exercise(repo, *args, failure=None):
    result = subprocess.run([sys.executable, "tools/check.py", *args], cwd=repo,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(result.stdout, flush=True)
    if failure:
        if result.returncode != 1 or f"FAIL [{failure}] check" not in result.stdout:
            raise AssertionError(f"missing failure for {failure}")
        return
    result.check_returncode()
    targets = args or ("bte", "bdsm", "btfs", "workspace")
    if any(f"PASS [{target}]" not in result.stdout for target in targets):
        raise AssertionError("missing target verdict")


def main():
    with tempfile.TemporaryDirectory() as temp:
        for name in ("first", "second"):
            repo = Path(temp) / name
            subprocess.run(["git", "clone", "--quiet", "--local", str(ROOT), str(repo)], check=True)
            exercise(repo)  # AC-1
            if subprocess.check_output(["git", "status", "--porcelain"], cwd=repo):
                raise AssertionError("dirty checkout")

        # AC-2. A broken sibling must not prevent checking the healthy host.
        for target, other in (("bdsm", "btfs"), ("btfs", "bdsm")):
            source = repo / "apps" / target / "main.blood"
            original = source.read_bytes()
            source.write_bytes(original + b"\ninvalid syntax !!!\n")
            exercise(repo, target, failure=target)
            exercise(repo, other)
            source.write_bytes(original)

        # AC-3. Remove the UI, the workspace manifest and the shared lock.
        for area in ("apps", "shared"):
            shutil.rmtree(repo / area)
        for file in ("workspace.blood", "package.lock"):
            (repo / file).unlink()
        exercise(repo, "bte")
        (repo / "packages/bte/probe.blood").write_text("invalid syntax !!!")
        exercise(repo, "bte", failure="bte")


if __name__ == "__main__":
    main()
