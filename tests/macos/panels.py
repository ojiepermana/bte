"""Scope 011. Real IPC, local volumes and native controls, disposable profiles only."""
import hashlib
import json
import os
from pathlib import Path
import signal
import sqlite3
import subprocess
import sys
import tempfile
from contextlib import closing

sys.dont_write_bytecode = True
from file_worker import Profile, ROOT, require, until, wait_stopped


def request(p, op, **fields):
    return json.loads(p.request(b"1 panels\n" + json.dumps(dict(op=op, **fields)).encode()))


def tab(path, name=""):
    return dict(dir=str(path), history=[str(path)], at=0, filter="", reverse=False, scroll=0, choice=name)


def fixture(p):
    left, right = p.root / "left", p.root / "right"
    left.mkdir()
    right.mkdir()
    source = left / "contoh.bin"
    source.write_bytes(bytes(range(256)) * 12001)
    state = dict(active=0, marks=[], pairs=[], panels=[
        dict(index=0, tabs=[tab(left, source.name), tab(left)]), dict(index=0, tabs=[tab(right)])])
    return source, right, state


def copy_case(p):
    source, right, state = fixture(p)
    data = source.read_bytes()
    target = right / source.name
    with p.worker():
        require(request(p, "load") == {"v": 0}, "not fresh")
        v = request(p, "save", v=0, state=state)["v"]
        require("error" in request(p, "save", v=0, state=state), "lost update")
        before = p.query("SELECT * FROM workspace")
        preview = request(p, "preview", v=v)
        require(preview["plan"]["size"] == len(data) and not list(right.iterdir()) and
                not (p.root / "shared").exists() and not p.query("SELECT * FROM local_copies")
                and before == p.query("SELECT * FROM workspace"), "preview changed data")
        source.write_bytes(b"x" * len(data))
        require("error" in request(p, "confirm", v=v, token=preview["token"]), "stale revision")
        source.write_bytes(data)
        os.link(source, target)
        require("error" in request(p, "preview", v=v), "alias got suffix")
        target.unlink()
        target.symlink_to(source)
        require("error" in request(p, "preview", v=v), "symlink followed")
        target.unlink()
        preview = request(p, "preview", v=v)
        variant = right / "Contoh.bin"
        variant.write_bytes(b"existing")
        require("error" in request(p, "confirm", v=v, token=preview["token"]), "slot changed")
        plan = request(p, "preview", v=v)
        require(plan["plan"]["result"] == "contoh (2).bin", plan)
        require(request(p, "confirm", v=v, token=plan["token"]).get("accepted"), "confirmation")
        state["panels"][0]["tabs"].pop(0)
        request(p, "save", v=v, state=state)
        until(lambda: "Terverifikasi" in str(request(p, "drawer")), "verification")
        require("error" in request(p, "confirm", v=v, token=plan["token"]), "replayed")
        require(variant.read_bytes() == b"existing" and (right / "contoh (2).bin").read_bytes() ==
                source.read_bytes() == data and len(list(right.iterdir())) == 2, "copy mismatch")
        require(p.query("SELECT digest FROM local_copies") == [(hashlib.sha256(data).hexdigest(),)], "hash")
        p.quit()
    with p.worker():
        require(request(p, "load")["state"] == state, "tabs not restored")
        require("contoh (2).bin" in str(request(p, "drawer")), "drawer")
        require(len(list(right.iterdir())) == 2, "restart replay")
        p.quit()
    print("AC-2/3/4", len(data), "bytes · immutable preview, revision, alias, symlink, conflict, SHA256, restart")


def blocked(p):
    source, right, state = fixture(p)
    p.env["BTFS_TEST_SPACE"] = "10"
    with p.worker():
        v = request(p, "save", v=0, state=state)["v"]
        reply = request(p, "preview", v=v)
        require("token" not in reply and reply["free"] == 10 and not list(right.iterdir()), reply)
        p.quit()
    del p.env["BTFS_TEST_SPACE"]
    with p.worker():
        right.chmod(0o500)
        try:
            require("error" in request(p, "preview", v=v), "read only")
        finally:
            right.chmod(0o700)
        approval = request(p, "preview", v=v)
        right.rename(p.root / "old")
        right.mkdir()
        require("error" in request(p, "confirm", v=v, token=approval["token"]), "new directory")
        p.quit()
    print("AC-3 limited capacity, permissions and replaced directory held")


def contention(p):
    source, right, state = fixture(p)
    with p.worker(stop="readback") as worker:
        v = request(p, "save", v=0, state=state)["v"]
        token = request(p, "preview", v=v)["token"]
        require(request(p, "confirm", v=v, token=token)["accepted"], "start")
        wait_stopped(worker)
        # A nonparticipating writer takes the agreed name just before publication.
        (right / source.name).write_bytes(b"rival")
        worker.send_signal(signal.SIGCONT)
        until(lambda: "Periksa" in str(request(p, "drawer")), "rival undetected")
        require((right / source.name).read_bytes() == b"rival", "rival overwritten")
        p.quit()
    (right / source.name).unlink()
    before = set(right.iterdir())
    with p.worker():
        denied = request(p, "preview", v=v)
        require("token" not in denied and "dipesan" in denied["error"], "reserved slot")
        require(len(p.query("SELECT token FROM local_copies")) == 1, "new job for reserved slot")
        require(before == set(right.iterdir()), "reservation refusal left a partial")
        p.quit()
    print("AC-3/4 rival preserved, existing claim prevented a second partial")


def migration(p):
    with p.worker():
        p.quit()
    with closing(sqlite3.connect(p.db)) as db, db:
        db.executescript("DROP TABLE probes; DROP TABLE roots; DROP VIEW blocked_access; DROP TRIGGER version_alias;"
                         "DROP TABLE local_copies; DROP TABLE workspace; PRAGMA user_version=2;")
        key = db.execute("SELECT profile_key FROM settings").fetchone()
    with p.worker():
        require(p.query("PRAGMA user_version") == [(4,)] and p.query("SELECT profile_key FROM settings") == [key],
                "profile not preserved")
        p.quit()
    print("v2 to v4 preserved existing profile")


def interrupted(p):
    source, right, state = fixture(p)
    with p.worker(stop="readback") as worker:
        v = request(p, "save", v=0, state=state)["v"]
        token = request(p, "preview", v=v)["token"]
        require(request(p, "confirm", v=v, token=token)["accepted"], "start")
        wait_stopped(worker)
        worker.kill()
        worker.wait()
    with p.worker():
        require("interupsi" in str(request(p, "drawer")) and not (right / source.name).exists(), "replay")
        p.quit()
    print("AC-4 SIGKILL before publication, no automatic replay")


def native(p):
    source, right, state = fixture(p)
    for i in range(40):
        (source.parent / f"contoh-{i}").touch()
    state["panels"][0]["tabs"][0].update(filter="contoh", reverse=True, scroll=100,
        history=[str(source.parent.parent), str(source.parent)], at=1)
    driver = p.folder / "panels.dylib"
    subprocess.run(["clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                    "tests/macos/panels_ui.m", "-o", driver], check=True, cwd=ROOT)
    for launch in range(2):
        with p.worker():
            if not launch:
                request(p, "save", v=0, state=state)
            env = dict(p.env, DYLD_INSERT_LIBRARIES=str(driver))
            if launch:
                env["PANEL_REOPEN"] = "1"
            result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, text=True, timeout=25)
            require(result.returncode == 0 and result.stdout.strip(), (result.returncode, result.stderr[:1800]))
            print("AC-1/2/4 native", result.stdout.strip())
            saved = request(p, "load")["state"]
            require(saved["active"] == 1 and saved["marks"] and saved["pairs"] and
                    saved["panels"][1]["tabs"][0]["filter"] == "contoh" and
                    saved["panels"][1]["tabs"][0]["reverse"] and
                    saved["panels"][1]["tabs"][0]["at"] == 1 and
                    saved["panels"][1]["tabs"][0]["scroll"] == 255, saved)
            require((right / source.name).read_bytes() == source.read_bytes() and len(list(right.iterdir())) == 1, "UI copy")
            p.quit()


def close_active(p):
    source, right, state = fixture(p)
    (p.root / "hold-copy").touch()
    with p.worker():
        request(p, "save", v=0, state=state)
        env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "panels.dylib"), PANEL_CLOSE="1")
        result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, text=True, timeout=25)
        require(result.returncode == 0 and "closed while copying" in result.stdout,
                (result.returncode, result.stderr[:900]))
        require(len(request(p, "load")["state"]["panels"][0]["tabs"]) == 1, "tab still open")
        require((right / source.name).read_bytes() == source.read_bytes(), "cancelled")
        print("AC-2", result.stdout.strip())
        p.quit()


def session(p, replace):
    _, _, state = fixture(p)
    env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "panels.dylib"), PANEL_SESSION="1")
    if replace:
        env["PANEL_REPLACED"] = "1"
    with p.worker() as original:
        v = request(p, "save", v=0, state=state)["v"]
        window = subprocess.Popen([p.binary], env=env, cwd=p.root, stdout=subprocess.PIPE)
        try:
            wait_stopped(window)
            if replace:
                original.kill()
                original.wait(timeout=5)
                with p.worker():
                    window.send_signal(signal.SIGCONT)
                    require(window.communicate(timeout=6)[0].strip() == b"detached", "old panel connected")
                    require(request(p, "load") == dict(v=v, state=state), "stale window changed successor")
                    p.quit()
            else:
                p.quit()
                window.send_signal(signal.SIGCONT)
                require(window.wait(timeout=6) == 0, "modal blocked quit")
        finally:
            if window.poll() is None:
                window.kill()
            window.wait(timeout=5)
    print("AC-1 modal session", "replacement fenced" if replace else "global quit")


def frame_limit(p):
    _, _, state = fixture(p)
    with p.worker():
        request(p, "save", v=0, state=state)
        env = dict(p.env, DYLD_INSERT_LIBRARIES=str(p.folder / "panels.dylib"), PANEL_LIMIT="1")
        result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, text=True, timeout=25)
        require(result.returncode == 0 and "limit recovered" in result.stdout,
                (result.returncode, result.stderr[:900]))
        print("AC-1", result.stdout.strip())
        p.quit()


def name_limit(p):
    source, right, state = fixture(p)
    limit = min(255, os.pathconf(right, "PC_NAME_MAX"))
    with p.worker():
        v = 0
        for length in (limit, limit-3, limit-4):
            name = "a" * length
            source = source.rename(source.with_name(name))
            (right / name).write_bytes(b"rival")
            state["panels"][0]["tabs"][0]["choice"] = name
            v = request(p, "save", v=v, state=state)["v"]
            plan = request(p, "preview", v=v)
            if length + 4 > limit:
                require("token" not in plan and "panjang" in plan["error"] and
                        not p.query("SELECT token FROM local_copies"), plan)
                continue
            require(len(plan["plan"]["result"]) == limit, plan)
            token = plan["token"]
            require(request(p, "confirm", v=v, token=token)["accepted"], "valid suffix")
            until(lambda: "Terverifikasi" in str(request(p, "drawer")), "limit verification")
            require(request(p, "load")["v"] == v and "error" in request(p, "confirm", v=v, token=token),
                    "same-version replay")
            require(p.query("SELECT token FROM local_copies") == [(token,)] and len(list(right.iterdir())) == 4
                    and (right / plan["plan"]["result"]).read_bytes() == source.read_bytes(), "duplicate")
        p.quit()
    print("AC-3/4 component limit", limit, "and same-version replay")


def main(folder):
    subprocess.run(["blood", "build", "btfs.main", "-o", folder / "btfs"], cwd=ROOT, check=True)
    native(Profile(folder, "native"))
    session(Profile(folder, "replaced"), True)
    session(Profile(folder, "quit"), False)
    frame_limit(Profile(folder, "limit"))
    close_active(Profile(folder, "active"))
    name_limit(Profile(folder, "length"))
    copy_case(Profile(folder, "copy"))
    blocked(Profile(folder, "blocked"))
    contention(Profile(folder, "contention"))
    migration(Profile(folder, "migration"))
    interrupted(Profile(folder, "interrupted"))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir="/private/tmp") as temp:
        main(Path(temp))
