"""017. Real worker, private synthetic trees and native controls."""
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
from connections import action, denied
from panels import Profile, ROOT, fixture, request, require


def scan(p, root):
    result = request(p, "scan", path=str(root), page=1, recursive=True)
    rows = result["rows"]
    while result["more"]:
        result = request(p, "page", id=result["id"], page=result["page"]+1)
        rows.extend(result["rows"])
    require(len(rows) == len({r["path"] for r in rows}), "duplicate path across pages")
    return result, {r["path"]: r for r in rows}


def sample(p):
    source, right, state = fixture(p)
    with p.worker():
        result, rows = scan(p, source.parent)
        require(result["complete"] and rows[source.name]["size"] == source.stat().st_size, result)
        digest = request(p, "digest", id=result["id"], path=source.name)
        require(digest.get("sha256") == hashlib.sha256(source.read_bytes()).hexdigest(), digest)
        p.quit()
    print("AC-1/3 real file, size and SHA256")


def exceptions(p):
    source, right, state = fixture(p)
    root = source.parent
    for i in range(36):
        (root / str(i)).touch()
    with p.worker():
        action(p, root, 0, production=False)
        action(p, root, 1, production=False, writable=True)
        result, _ = scan(p, root)
        create = dict(action="mkdir", path="", name="probe")
        require(request(p, "prepareFile", id=result["id"], **create)["token"], "writable control")
        for op in ("cancel", "page"):
            first = request(p, "scan", path=str(root), recursive=True, page=1)
            require(first["more"] and not first["complete"], first)
            denied(request(p, "prepareFile", id=first["id"], **create))
            last = request(p, op, id=first["id"], page=3)
            denied(request(p, "prepareFile", id=last["id"], **create))
            require(not last["complete"] and not last["more"] and last["reason"], last)
        first = request(p, "scan", path=str(root), recursive=True, page=1)
        (root / first["rows"][0]["path"]).write_bytes(b"changed")
        while first["more"]:
            first = request(p, "page", id=first["id"], page=first["page"]+1)
        require(not first["complete"] and "berubah" in first["reason"], first)
        (root / "link").symlink_to(right)
        (right / "outside").touch()
        (root / "private").mkdir(mode=0o100)
        (root / "\u1fb3\u0300").touch(exist_ok=False)
        (root / "\u03b1\u03b9\u0300").touch(exist_ok=False)
        try:
            result, rows = scan(p, root)
            require(not result["complete"] and "link/outside" not in rows and rows["link"]["issue"]
                    and rows["private"]["kind"] == "Folder" and rows["private"]["issue"]
                    and any("conflict" in r for r in rows.values()), rows.keys())
            denied(request(p, "prepareFile", id=result["id"], action="delete", path=source.name))
        finally:
            (root / "private").chmod(0o700)
        p.quit()
    print("AC-1/2 interrupted pages, cancel, revision, symlink, collision, unreadable")


def changes(p):
    source, right, state = fixture(p)
    root = source.parent

    def prepare(op, path="", name=""):
        result, _ = scan(p, root)
        return request(p, "prepareFile", id=result["id"], action=op, path=path, name=name), result["id"]

    def apply(pair, **changes):
        plan, key = pair
        fields = dict(id=key, token=plan["token"], approved=True, alias="Sumber", count="1", delete=True)
        return request(p, "applyFile", **{**fields, **changes})

    with p.worker():
        require(action(p, root, 0)["version"] == 1, "profile")
        denied(prepare("delete", source.name)[0])
        require(action(p, root, 1, writable=True)["version"] == 2, "access")
        for path in ("", ".", "../right", str(root), "a/../contoh.bin"):
            denied(prepare("delete", path)[0])
        for name in ("", "..", "../escape", source.name, "a/b"):
            denied(prepare("rename", source.name, name)[0])
        denied(apply(prepare("mkdir", name="sub"), alias="wrong"))
        require(apply(prepare("mkdir", name="sub"))["done"] and (root / "sub").is_dir(), "mkdir")
        nested = root / "sub/new"
        nested.touch()
        for start, path in ((root, "sub/new"), (root / "sub", "new")):
            result, _ = scan(p, start)
            plan = request(p, "prepareFile", id=result["id"], action="rename", path=path, name="renamed")
            root.chmod(0o770)
            try:
                denied(apply((plan, result["id"])))
                require(nested.exists(), "ancestor changed")
            finally:
                root.chmod(0o700)
        nested.unlink()
        stale = prepare("delete", source.name)
        source.write_bytes(b"fresh")
        denied(apply(stale))
        require(source.read_bytes() == b"fresh", "replacement deleted")
        require(apply(prepare("rename", source.name, "new"))["done"], "rename")
        target = root / "new"
        review = prepare("delete", "new")
        plan = review[0]
        require(plan["bytes"] == 5 and plan["count"] == 1 and plan["profile"]["uid"] == os.geteuid()
                and plan["root"] == str(root) and plan["recovery"], plan)
        denied(apply(review, delete=False))
        denied(apply(review))
        denied(apply(prepare("delete", "new"), count="2"))
        stale = prepare("delete", "new")
        action(p, root, 2, writable=False)
        denied(apply(stale))
        action(p, root, 3, writable=True)
        require(target.read_bytes() == b"fresh", "deleted without approval")
        require(apply(prepare("delete", "new"))["done"] and not target.exists(), "delete")
        require(apply(prepare("delete", "sub"))["done"] and not list(root.iterdir()), "empty folder")
        p.quit()
    print("AC-3/4 mkdir, rename, delete, root, escape, stale, production, replay, access")


def contention(p):
    from panels import wait_stopped
    source, right, state = fixture(p)
    root = source.parent
    with p.worker(stop="readback") as worker:
        action(p, root, 0, production=False)
        action(p, root, 1, production=False, writable=True)
        v = request(p, "save", v=0, state=state)["v"]
        token = request(p, "preview", v=v)["token"]
        require(request(p, "confirm", v=v, token=token)["accepted"], "start")
        wait_stopped(worker)
        worker.kill()
        worker.wait()
    with p.worker():
        snapshot, _ = scan(p, root)
        require(snapshot["complete"], snapshot)
        for op in ("delete", "rename"):
            denied(request(p, "prepareFile", id=snapshot["id"], action=op, path=source.name, name="after"))
        require(source.exists(), "reservation ignored")
        p.quit()
    print("AC-4 active source marker after SIGKILL")


def native(p):
    source, right, state = fixture(p)
    root = source.parent
    source.write_bytes(b"1234")
    (root / "sub").mkdir()
    (root / "sub/anak.txt").write_bytes(b"123")
    driver = p.folder / "inventory.dylib"
    subprocess.run(["clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                    "tests/macos/panels_ui.m", "-o", driver], check=True, cwd=ROOT)
    with p.worker():
        request(p, "save", v=0, state=state)
        action(p, root, 0, production=False)
        action(p, root, 1, production=False, writable=True)
        env = dict(p.env, DYLD_INSERT_LIBRARIES=str(driver), PANEL_INVENTORY="1")
        result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, text=True, timeout=25)
        require(result.returncode == 0 and (root / "baru").is_dir(), (result.returncode, result.stderr[:1200]))
        print(result.stdout.strip())
        for i in range(32):
            (root / str(i)).touch()
        result = subprocess.run([p.binary], env=dict(env, PANEL_PARTIAL="1"), cwd=p.root,
                                capture_output=True, text=True, timeout=25)
        require(result.returncode == 0 and "partial cancellation" in result.stdout, result.stderr[:1200])
        print(result.stdout.strip())
        p.quit()


def verifying(p):
    source, _, _ = fixture(p)
    root = source.parent
    for i in range(530):
        (root / str(i)).touch()
    with p.worker():
        action(p, root, 0, production=False)
        action(p, root, 1, production=False, writable=True)
        for op in ("cancel", "skip", "first", "last"):
            page = request(p, "scan", path=str(root), recursive=True, page=1)
            first = page["rows"][0]["path"]
            while not page["checking"]:
                if page["rows"]:
                    last = page["rows"][-1]["path"]
                require(page["more"], "verification ended early")
                page = request(p, "page", id=page["id"], page=page["page"]+1)
            if page["rows"]:
                last = page["rows"][-1]["path"]
            require(not page["complete"], "premature completion")
            denied(request(p, "prepareFile", id=page["id"], action="mkdir", path="", name="probe"))
            if op in ("first", "last"):
                selected = root / (first if op == "first" else last)
                selected.write_bytes(b"changed" + op.encode())
            while page["more"]:
                page = request(p, "cancel" if op == "cancel" else "page", id=page["id"],
                               page=page["page"] + (2 if op == "skip" else 1))
            require(not page["complete"] and page["reason"], page)
            denied(request(p, "prepareFile", id=page["id"], action="mkdir", path="", name="probe"))
        p.quit()
    print("AC-2 verification pages: cancel, skip and changed revision held")


def deep(p):
    from time import monotonic
    source, _, _ = fixture(p)
    root = source.parent
    leaf = root
    for _ in range(300):
        leaf = leaf / "a"
        leaf.mkdir()
    for i in range(9000):
        (leaf / str(i)).touch()
    with p.worker():
        sent = monotonic()
        page = request(p, "scan", path=str(root), recursive=True, page=1)
        maximum = monotonic() - sent
        count = len(page["rows"])
        while page["more"]:
            sent = monotonic()
            page = request(p, "page", id=page["id"], page=page["page"]+1)
            maximum = max(maximum, monotonic()-sent)
            count += len(page["rows"])
        require(page["complete"] and count == 9301 and maximum < 3, (page["reason"], count, maximum))
        p.quit()
    print("AC-2 depth 300, 9301 entries, maximum IPC seconds", round(maximum, 3))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir="/private/tmp") as temp:
        folder = Path(temp)
        subprocess.run(["blood", "build", "btfs.main", "-o", folder / "btfs"], cwd=ROOT, check=True)
        sample(Profile(folder, "sample"))
        changes(Profile(folder, "changes"))
        exceptions(Profile(folder, "exceptions"))
        contention(Profile(folder, "contention"))
        native(Profile(folder, "native"))
        verifying(Profile(folder, "verifying"))
        deep(Profile(folder, "deep"))
