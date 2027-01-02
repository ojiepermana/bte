"""024. Worker loopback and native dispatch against a disposable profile."""
from collections import defaultdict
from contextlib import closing
from email.utils import formatdate
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import sqlite3
import subprocess
import tempfile
import threading
import time

from download import fetch
from segments import control
from worker import ROOT, Profile, require, until, kill_stopped

BODY = bytes(range(256)) * 128


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        calls = self.server.calls[self.path]
        calls.append(time.monotonic())
        if self.path in ('/parallel401', '/parallel403'):
            start = int(self.headers['Range'][6:].split('-')[0])
            if not start:
                self.send_response(206)
                self.send_header('Content-Range', 'bytes 0-1048575/3145728')
                self.send_header('Content-Length', '1048576')
                self.send_header('ETag', '"parallel"')
                self.end_headers()
                self.wfile.write(bytes(1048576))
            elif len(calls) <= self.server.failures + 2:
                if len(calls) <= 3:
                    self.server.initial.wait(5)
                self.send_error(503)
            elif start == 1048576:
                self.server.first.set()
                self.server.release.wait(8)
            else:
                self.server.first.wait(5)
                self.send_error(int(self.path[-3:]))
            return
        if self.path == '/saturated' and len(calls) == 1:
            self.send_error(503)
            return
        if self.path in ('/range', '/resume-rate'):
            first = int(self.headers['Range'][6:].split('-')[0])
            if self.path == '/range':
                self.server.ranges.append((first, self.headers.get('If-Range')))
            if self.path == '/range' and first and len(calls) == 2:
                self.send_error(503)
                return
            size = 1048576 if first == 0 else len(BODY)
            self.send_response(206)
            self.send_header('Content-Length', str(size))
            self.send_header('ETag', '"stable"')
            self.send_header('Content-Range', f'bytes {first}-{first+size-1}/{1048576+len(BODY)}')
            self.end_headers()
            self.wfile.write(BODY if first else bytes(size))
            return
        if self.path.startswith('/slot'):
            self.server.release.wait(15)
        if self.path == '/timeout' and len(calls) == 1:
            time.sleep(2)
            return
        if self.path in ('/login1', '/login2'):
            self.send_error(503 if len(calls) <= int(self.path[-1]) else 401)
            return
        if self.path == '/login':
            self.send_error(401)
            return
        if self.path == '/always' or (len(calls) == 1 and self.path in ('/busy', '/date', '/pause')):
            self.send_response(503 if self.path in ('/date', '/always') else 429)
            self.send_header('Content-Type', 'text/html')
            if self.path != '/always':
                self.send_header('Retry-After', formatdate(time.time()+4, usegmt=True)
                                 if self.path == '/date' else '3')
            self.end_headers()
            self.wfile.write(b'<html>busy</html>')
            return
        self.send_response(200)
        self.send_header('Content-Length', str(len(BODY)))
        self.end_headers()
        try:
            self.wfile.write(BODY)
        except (BrokenPipeError, ConnectionResetError):
            pass


def retry(root, server):
    p = Profile(root, 'retry')
    p.env['BDSM_TEST_TIMEOUT'] = '1'
    with p.worker():
        for name in ('busy', 'date', 'timeout'):
            fetch(p, server.url + '/' + name, name)
            until(lambda: (root / name).exists(), name)
            calls = server.calls['/' + name]
            require(len(calls) == 2 and calls[1]-calls[0] >= (1.9 if name == 'timeout' else 2.99), calls)
            require((root / name).read_bytes() == BODY, name)
            print(name, 'two GETs, seconds', round(calls[1]-calls[0], 3), flush=True)
        require(p.query('SELECT slots FROM host_limits') == [(1,)], 'concurrency')
        fetch(p, server.url + '/login', 'login.bin')
        until(lambda: p.query("SELECT reason FROM downloads WHERE id=4") == [('login',)], 'login')
        require(p.query('SELECT attempts FROM http_queue ORDER BY download') == [(1,), (1,), (1,), (0,)], 'attempts')
        p.quit()


def login_wait(root, server):
    p = Profile(root, 'reauth')
    with p.worker():
        for i in (1, 2):
            fetch(p, server.url + f'/login{i}', f'login{i}.bin')
            until(lambda: p.query(f'SELECT reason FROM downloads WHERE id={i}') == [('login',)], 'login')
            require(p.query(f'SELECT attempts,due FROM http_queue WHERE download={i}') == [(i-1, 0)],
                    'login consumed retry')
            require(len(server.calls[f'/login{i}']) == i+1, 'unexpected request')
        p.quit()
    print('PASS login waits after 503, attempts 0 and 1')


def parallel_login(root, server):
    for code, reason in ((401, 'login'), (403, 'denied')):
        p = Profile(root, f'access{code}')
        server.initial = threading.Barrier(2)
        server.failures = 1 if code == 401 else 2
        server.release = threading.Event()
        server.first = threading.Event()
        path = f'/parallel{code}'
        with p.worker():
            fetch(p, server.url + path, f'blocked{code}')
            until(lambda: p.query('SELECT attempts,due>0 FROM http_queue') == [(server.failures-1, 1)], 'no backoff')
            control(p, 'pause')
            control(p, 'resume')
            until(lambda: p.query('SELECT reason FROM downloads') == [(reason,)], 'access wait')
            require(server.first.is_set(), 'parallel request missing')
            require(p.query('SELECT attempts,due FROM http_queue') == [(server.failures-1, 0)], 'sibling lost debit')
            require(p.query('SELECT progress FROM downloads') == [(1048576,)], 'changed partial')
            server.release.set()
            p.quit()
    print('PASS parallel retry, sibling 401 and 403 after resume')


def ranges(root, server):
    p = Profile(root, 'ranges')
    server.ranges = []
    with p.worker():
        fetch(p, server.url + '/range', 'segmented')
        until(lambda: (root / 'segmented').exists(), 'range retry')
        require((root / 'segmented').read_bytes() == bytes(1048576) + BODY, 'mixed revision')
        require(server.ranges == [(0, None)] + [(1048576, '"stable"')] * 2, server.ranges)
        p.quit()
    print('PASS retained committed segment, retried only missing range')


def capacity(root, server):
    server.release = threading.Event()
    p = Profile(root, 'capacity')
    with p.worker():
        for i in range(6):
            fetch(p, server.url + f'/slot{i}', f'file{i}', priority='Tinggi' if i == 5 else 'Normal')
        until(lambda: sum(len(server.calls[f'/slot{i}']) for i in range(6)) == 3, 'three slots')
        require(p.query("SELECT id FROM downloads WHERE state='active' ORDER BY id") == [(1,), (2,), (3,)], 'overcommit')
        control(p, 'pause')
        until(lambda: server.calls['/slot3'], 'fourth turn FIFO')
        control(p, 'pause', job=2)
        until(lambda: server.calls['/slot5'], 'priority')
        require(not server.calls['/slot4'], 'priority inversion')
        control(p, 'pause', job=5)
        server.release.set()
        until(lambda: p.query("SELECT count(*) FROM downloads WHERE state='done'") == [(3,)], 'finish')
        p.quit()
    with p.worker():
        require(p.query("SELECT id FROM downloads WHERE state='paused' ORDER BY id") == [(1,), (2,), (5,)], 'restart')
        require(p.query("SELECT count(*) FROM artifacts") == [(3,)], 'duplicate')
        p.quit()
    print('PASS three downloads, FIFO, priority, queued pause, restart')


def host_wait(root, server):
    p = Profile(root, 'host')
    offline = p.root / 'offline'
    server.release.clear()
    with p.worker():
        p.client('--control', '0', data=b'{"downloads":5}')
        fetch(p, server.url + '/saturated', 'saturated')
        until(lambda: p.query('SELECT slots FROM host_limits') == [(4,)], 'host limit')
        for i in range(4):
            fetch(p, server.url + f'/slot-busy{i}', f'busy{i}')
        until(lambda: all(server.calls[f'/slot-busy{i}'] for i in range(4)), 'four busy connections')
        time.sleep(2.4)
        require(p.query('SELECT state FROM downloads WHERE id=1') == [('queued',)], 'slot held')
        offline.touch()
        server.release.set()
        until(lambda: p.query("SELECT count(*) FROM downloads WHERE state='done'") == [(4,)], 'release')
        time.sleep(.3)
        require(len(server.calls['/saturated']) == 1 and
                p.query('SELECT attempts FROM http_queue WHERE download=1') == [(0,)], 'offline retry')
        offline.unlink()
        until(lambda: (root / 'saturated').exists(), 'reconnect')
        require(len(server.calls['/saturated']) == 2 and
                p.query('SELECT attempts FROM http_queue WHERE download=1') == [(1,)], 'duplicate retry')
        p.quit()
    print('PASS host saturated, offline after deadline, one retry upon reconnect')


def backoff(root, server):
    p = Profile(root, 'backoff')
    url = server.url + '/pause'
    with p.worker():
        fetch(p, url, 'delayed')
        until(lambda: p.query("SELECT reason FROM downloads") == [('backoff',)], 'no backoff')
        control(p, 'pause')
        p.quit()
    offline = p.root / 'offline'
    offline.touch()
    with p.worker():
        control(p, 'resume', url=url)
        time.sleep(3.1)
        require(len(server.calls['/pause']) == 1 and p.query('SELECT attempts FROM http_queue') == [(0,)], 'offline')
        offline.unlink()
        until(lambda: (root / 'delayed').exists(), 'no wakeup')
        require(p.query('SELECT attempts FROM http_queue') == [(1,)], 'retry count')
        p.quit()
    print('PASS no retry during pause, restart and offline')


def limits(root, server):
    p = Profile(root, 'limits')
    with p.worker():
        for bad in ({'zone': 'No/Zone'}, {'file_in': -1}, {'downloads': True}, {'target': 3}, {'served': 1}):
            p.client('--control', '0', data=json.dumps(bad).encode(), ok=False)
        p.client('--control', '0', data=b'{"incoming":16384,"file_in":8192}')
        p.quit()
    with p.worker():
        start = time.monotonic()
        fetch(p, server.url + '/rate', 'limited')
        until(lambda: (root / 'limited').exists(), 'small quota stalled')
        elapsed = time.monotonic() - start
        require(elapsed >= 1.99 and (root / 'limited').read_bytes() == BODY, elapsed)
        p.quit()
    print('PASS 32768 bytes at 8192 bytes/s, elapsed', round(elapsed, 3))


def resume_limit(root, server):
    p = Profile(root, 'resume-limit')
    with p.worker():
        p.client('--control', '0', data=b'{"file_in":1048576}')
        # Match clock_gettime_nsec_np(CLOCK_MONOTONIC) used in the worker.
        clock = lambda: time.clock_gettime(time.CLOCK_MONOTONIC)
        time.sleep(1.01 - clock() % 1)
        second = int(clock())
        fetch(p, server.url + '/resume-rate', 'resume-rate.bin')
        until(lambda: p.query('SELECT progress FROM downloads') == [(1048576,)], 'first MiB')
        control(p, 'pause')
        control(p, 'resume')
        until(lambda: len(server.calls['/resume-rate']) >= 2, 'second range')
        time.sleep(.15)
        require(int(clock()) == second, 'missed same-second pause')
        require(p.query('SELECT progress FROM downloads') == [(1048576,)], 'quota reset on resume')
        target = root / 'resume-rate.bin'
        until(target.exists, 'rate wakeup')
        require(int(clock()) > second and target.read_bytes() == bytes(1048576) + BODY, 'quota or bytes')
        p.quit()
    print('PASS same-second pause and resume preserve file quota')


def exhaustion(root, server):
    p = Profile(root, 'exhaustion')
    with p.worker():
        fetch(p, server.url + '/always', 'never')
        deadline = time.monotonic() + 45
        while time.monotonic() < deadline and p.query('SELECT reason FROM downloads') != [('exhausted',)]:
            time.sleep(.1)
        calls = server.calls['/always']
        delays = [b-a for a, b in zip(calls, calls[1:])]
        require(len(calls) == 6 and p.query('SELECT attempts FROM http_queue') == [(5,)], calls)
        require(all(2**i-.01 <= delay < 2**i+1.3 for i, delay in enumerate(delays)), delays)
        require(p.query("SELECT state,reason FROM downloads") == [('waiting', 'exhausted')], 'exhaustion')
        require(not (root / 'never').exists(), 'false success')
        p.quit()
    print('PASS five retries', [round(x, 3) for x in delays])


def migration(root):
    p = Profile(root, 'migration')
    with p.worker():
        p.quit()
    with closing(sqlite3.connect(p.db)) as db, db:
        for table in ('dropbox_files', 'dropbox_accounts', 'job_windows', 'host_limits', 'http_queue', 'queue_policy'):
            db.execute(f'DROP TABLE {table}')
        db.execute('PRAGMA user_version=3')
    with p.worker(stop='queue', wait=False) as child:
        kill_stopped(child)
    marker = p.root / 'queue.pending'
    require(marker.exists(), 'missing marker')
    with closing(sqlite3.connect((p.root / 'bdsm.v3.sqlite').as_uri() + '?mode=ro', uri=True)) as db:
        require(db.execute('PRAGMA user_version').fetchone() == (3,), 'backup')
    with p.worker():
        require(not marker.exists() and p.query('PRAGMA user_version') == [(5,)], 'upgrade')
        p.integrity()
        p.quit()
    print('PASS interrupted migration 3 to 4')


def native(root):
    lib = root / 'queue.dylib'
    subprocess.run(['blood', 'build', 'bdsm.main', '--emit', 'cdylib', '-o', lib], cwd=ROOT, check=True)
    subprocess.run(['clang', '-Wl,-dead_strip', '-fobjc-arc', '-framework', 'Foundation',
                    'tests/macos/queue024.m', 'apps/bdsm/queue.m', 'apps/bdsm/store.c',
                    '-lsqlite3', lib, f'-Wl,-rpath,{root}', '-o', root / 'native'], cwd=ROOT, check=True)
    subprocess.run([root / 'native'], cwd=root, check=True)


def run():
    with tempfile.TemporaryDirectory(dir='/tmp') as tmp:
        root = Path(tmp).resolve()
        subprocess.run(['blood', 'build', 'bdsm.main', '-o', root / 'bdsm'], cwd=ROOT, check=True)
        with ThreadingHTTPServer(('127.0.0.1', 0), Handler) as server:
            server.calls = defaultdict(list)
            server.release = threading.Event()
            server.url = f'http://127.0.0.1:{server.server_port}'
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                login_wait(root, server)
                parallel_login(root, server)
                native(root)
                migration(root)
                capacity(root, server)
                host_wait(root, server)
                limits(root, server)
                resume_limit(root, server)
                backoff(root, server)
                ranges(root, server)
                retry(root, server)
                exhaustion(root, server)
            finally:
                server.release.set()
                server.shutdown()


if __name__ == '__main__':
    run()
