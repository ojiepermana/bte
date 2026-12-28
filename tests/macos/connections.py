"""014. Real panel IPC and disposable local roots on macOS."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import os
from pathlib import Path
import signal
import sqlite3
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
from panels import Profile, ROOT, fixture, request, require, tab, until, wait_stopped


def action(p, path, version, op="configure", **changes):
    fields = dict(path=str(path), uid=os.geteuid(), version=version)
    if op == "configure":
        fields.update(kind="local", alias="Sumber" if path.name == "left" else "Arsip", production=True, writable=False, online=True)
    return request(p, op, **{**fields, **changes})


def denied(reply):
    require("error" in reply and "token" not in reply, reply)


def profiles(p):
    source, right, state = fixture(p)
    left = source.parent
    with p.worker():
        v = request(p, "save", v=0, state=state)["v"]
        for invalid in [dict(kind="ftp"), dict(kind="sftp", hostKey="changed"), dict(writable=True),
                        dict(alias=" "), dict(uid=os.geteuid()+1), dict(online="false")]:
            denied(action(p, right, 0, **invalid))
        require(action(p, left, 0)["version"] == 1, "source")
        denied(action(p, right, 0, alias="Sumber"))
        denied(action(p, right, 0, alias="SUMBER"))
        require(action(p, right, 0)["version"] == 1, "target")
        denied(action(p, left, 0))
        result = action(p, left, 1, "probe", name=source.name)
        require(result["time"] and "Baca berhasil" in result["report"], result)
        denied(action(p, right, 1, "trial"))
        denied(request(p, "preview", v=v))
        sub = right / "sub"
        sub.mkdir()
        denied(action(p, sub, 0))
        state["panels"][1]["tabs"][0] = tab(sub)
        v = request(p, "save", v=v, state=state)["v"]
        denied(request(p, "preview", v=v))
        state["panels"][1]["tabs"][0] = tab(right)
        v = request(p, "save", v=v, state=state)["v"]
        sub.rmdir()
        require(not list(right.iterdir()), "mutation during read only")
        p.quit()
    with p.worker():
        require(request(p, "connection", path=str(left)) == result, "lost report")
        left.chmod(0o100)
        try:
            partial = action(p, left, 1, "probe", name=source.name)
            require(partial["time"] and "Daftar gagal · Baca berhasil" in partial["report"], partial)
        finally:
            left.chmod(0o700)
        require("time" not in action(p, left, 1, online=False), "stale test")
        denied(request(p, "preview", v=v))
        denied(action(p, right, 1, alias="Sumber"))
        denied(action(p, left, 2, uid=os.geteuid()+1))
        require(action(p, left, 2, alias="Masuk")["version"] == 3, "reconnect")
        third = p.root / "third"
        third.mkdir()
        require(action(p, third, 0, alias="Sumber")["version"] == 1, "released alias")
        require(action(p, right, 1, writable=True)["version"] == 2, "grant")
        consent = dict(alias="Arsip", count="1", approved=True)
        for bad in [dict(approved=False), dict(count="2"), dict(alias="Other")]:
            token = action(p, right, 2, "trial")["token"]
            denied(action(p, right, 2, "writeTest", token=token, **{**consent, **bad}))
            denied(action(p, right, 2, "writeTest", token=token, **consent))
        require(not list(right.iterdir()) and len(p.query("SELECT * FROM probes")) == 2, "unapproved test")
        token = action(p, right, 2, "trial")["token"]
        result = action(p, right, 2, "writeTest", token=token, **consent)
        require(result["report"].count("berhasil") == 6 and not list(right.iterdir()), result)
        for bad in [dict(count="2"), dict(alias="other"), dict(count=True)]:
            token = request(p, "preview", v=v)["token"]
            denied(request(p, "confirm", v=v, token=token, **{**consent, **bad}))
            denied(request(p, "confirm", v=v, token=token, **consent))
        token = request(p, "preview", v=v)["token"]
        action(p, right, 2, writable=True)
        denied(request(p, "confirm", v=v, token=token, **consent))
        right.chmod(0o500)
        try:
            denied(request(p, "preview", v=v))
            denied(action(p, right, 3, "trial"))
        finally:
            right.chmod(0o700)
        require(not list(right.iterdir()), "stale consent")
        token = request(p, "preview", v=v)["token"]
        require(request(p, "confirm", v=v, token=token, **consent)["accepted"], "copy")
        until(lambda: "Terverifikasi" in str(request(p, "drawer")), "production copy")
        require((right / source.name).read_bytes() == source.read_bytes(), "bytes")
        right.rename(p.root / "moved")
        right.mkdir()
        denied(request(p, "preview", v=v))
        denied(request(p, "connection", path=str(p.root / "moved")))
        p.quit()
    print("014 AC-1/2/3/4/5 · restart, effective rights, production consent, replay, verified bytes, moved root")


def residue(p):
    source, right, state = fixture(p)
    with p.worker(stop="probe") as worker, ThreadPoolExecutor(1) as pool:
        action(p, right, 0)
        action(p, right, 1, writable=True)
        names = []
        for i in range(2):
            before = set(right.iterdir())
            token = action(p, right, 2, "trial")["token"]
            task = pool.submit(action, p, right, 2, "writeTest", token=token, approved=True, alias="Arsip", count="1")
            wait_stopped(worker)
            item, = set(right.iterdir()) - before
            names.append(item.name)
            item.rename(right / f"retained{i}")
            item.write_bytes(b"other")
            worker.send_signal(signal.SIGCONT)
            require(task.result()["residue"] == item.name and item.read_bytes() == b"other", "replacement")
        action(p, right, 2, online=False)
        p.quit()
    with p.worker():
        latest = request(p, "connection", path=str(right))
        prior = request(p, "connection", path=str(right), before=latest["before"])
        require([prior["residue"], latest["residue"]] == names and "before" not in prior, "lost warning")
        p.quit()
    print("014 AC-2 · retained warning after restart, replacement intact")


def disconnect(p):
    source, right, state = fixture(p)
    with p.worker():
        v = request(p, "save", v=0, state=state)["v"]
        action(p, source.parent, 0)
        hold = p.root / "hold-copy"
        hold.touch()
        token = request(p, "preview", v=v)["token"]
        require(request(p, "confirm", v=v, token=token)["accepted"], "start")
        action(p, source.parent, 1, online=False)
        hold.unlink()
        until(lambda: "Menunggu akun" in str(request(p, "drawer")), "not held")
        require(not (right / source.name).exists(), "published")
        p.quit()
    print("014 AC-3 · active copy held before publication")


def legacy(p):
    with p.worker():
        p.quit()
    with closing(sqlite3.connect(p.db)) as db, db:
        db.executescript("""
            INSERT INTO connections VALUES(1,'local','a','read',1,'local',1,100);
            INSERT INTO connections VALUES(2,'local','b','write',1,'production',3,101);
            INSERT INTO profiles VALUES(1,1,1,2,'left','right',1,1);
            INSERT INTO simulations VALUES(1,1,1,'r1','selection',unixepoch()+3600);
            INSERT INTO approvals VALUES(1,1,1,unixepoch());
            INSERT INTO batches VALUES(1,1);
            INSERT INTO transfers(id,batch,revision,operation,state) VALUES
                (1,1,'r1','copy','paused'),(2,1,'r1','delete','queued');
        """)
    for mode, environment, capabilities, endpoint in [
        ("write", "production", 3, "local"), ("read", "local", 3, "local"),
        ("write", "local", 1, "local"), ("write", "local", 3, "ftp://server")]:
        with closing(sqlite3.connect(p.db)) as db, db:
            db.execute("DELETE FROM connections WHERE id=2")
            db.execute("INSERT INTO connections VALUES(2,?,'b',?,1,?,?,101)",
                       (endpoint, mode, environment, capabilities))
        with p.worker():
            require(p.client("--resume", "1", ok=False) == "1 error approval-required", "legacy resume")
            require(p.query("SELECT state FROM transfers ORDER BY id") == [("paused",), ("waiting",)], "recovery")
            p.quit()
    print("014 AC-4/5 · legacy resume held for production, read only, server denial and FTP")


def native(p):
    source, right, state = fixture(p)
    sub = source.parent / "samples"
    sub.mkdir()
    source.rename(sub / source.name)
    state["panels"][0]["tabs"][0] = tab(sub, source.name)
    driver = p.folder / "panels.dylib"
    subprocess.run(["clang", "-dynamiclib", "-framework", "AppKit", "-fobjc-arc",
                    "tests/macos/panels_ui.m", "-o", driver], check=True, cwd=ROOT)
    with p.worker():
        request(p, "save", v=0, state=state)
        action(p, source.parent, 0)
        env = dict(p.env, DYLD_INSERT_LIBRARIES=str(driver), PANEL_CONNECTION="1")
        result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, text=True, timeout=25)
        require(result.returncode == 0 and p.query("SELECT count(*) FROM probes") == [(1,)], result.stderr[-500:])
        report = p.query("SELECT report FROM probes")[0][0]
        require(str(sub) in report and "Baca berhasil" in report, report)
        denied(action(p, sub, 1, "probe", root=str(right), name=source.name))
        denied(action(p, sub, 1, "trial"))
        print("014 AC-1/5 · subfolder read verified ·", result.stdout.strip())
        action(p, right, 0)
        action(p, right, 1, writable=True)
        env.pop("PANEL_CONNECTION")
        env["PANEL_PRODUCTION"] = "1"
        result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, text=True, timeout=25)
        require(result.returncode == 0 and not list(right.iterdir()) and not p.query("SELECT * FROM local_copies"),
                result.stderr[-500:])
        print("014 AC-5 ·", result.stdout.strip())
        p.quit()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir="/private/tmp") as temp:
        folder = Path(temp)
        subprocess.run(["blood", "build", "btfs.main", "-o", folder / "btfs"], cwd=ROOT, check=True)
        for scenario in (profiles, residue, disconnect, legacy, native):
            scenario(Profile(folder, scenario.__name__))
