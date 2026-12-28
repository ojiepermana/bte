"""013. Exercise the actual worker and its on-disk receipts over loopback."""
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import subprocess
import tempfile
import threading
import time

from download import fetch
from worker import ROOT, Profile, require, until, kill_stopped

M = 1 << 20
PAGE = (b'\xef\xbb\xbf<!-- authorization required -->\n<!-- second --> \n'
        b'<html><body><form method="post"><input type="password"></form></body></html>')


def block(index, size):
    return bytes([index % 251]) * min(M, size - index * M)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        server = self.server
        total = server.total
        start, last = self.headers['Range'][6:].split('-')
        start = int(start)
        end = min(total, int(last) + 1) if last else total
        with server.lock:
            server.calls.append((start, end, self.headers.get('If-Range')))
            server.live += 1
            server.peak = max(server.peak, server.live)
        try:
            mode = server.mode
            if mode == 'page200' or (mode == 'page206' and start):
                self.send_response(200 if not start else 206)
                if start:
                    self.send_header('ETag', '"rev1"')
                    self.send_header('Content-Range', f'bytes {start}-{end-1}/{total}')
                self.send_header('Content-Length', str(len(PAGE)))
                self.end_headers()
                at = 0
                for stop in (1, 5, PAGE.index(b'-->')+2, PAGE.index(b'<html>')+3, len(PAGE)):
                    self.wfile.write(PAGE[at:stop])
                    self.wfile.flush()
                    time.sleep(.025)
                    at = stop
                return
            if mode == 'single':
                self.send_response(200)
                self.send_header('Content-Length', '4000')
                self.end_headers()
                self.wfile.write(bytes(2000))
                server.release.wait(12)
                return
            if mode == 'blocked' or (mode == 'stall' and start == M):
                server.release.wait(12)
            elif start == M:
                time.sleep(.15)
            if mode == '416' or start == total:
                self.send_response(416)
                self.send_header('ETag', '"rev1"')
                self.send_header('Content-Range', f'bytes */{total}')
                self.end_headers()
                return
            self.send_response(200 if mode == 'full' else 206)
            self.send_header('ETag', '"rev2"' if mode == 'changed' else '"rev1"')
            if mode != 'full':
                first = start + (mode == 'bounds')
                self.send_header('Content-Range', f'bytes {first}-{end-1}/{total + (mode == "total")}')
            if mode == 'encoding':
                self.send_header('Content-Encoding', 'gzip')
            if mode == 'login':
                self.send_header('Content-Type', 'text/html')
            self.send_header('Content-Length', str(end - start))
            self.end_headers()
            body = block(start // M, total)
            if mode == 'binary' and start == M:
                body = b'\x00\xff<form>' + body[8:]
            if mode == 'form' and start:
                body = b'<html><form>login</form></html> '
            self.wfile.write(body[:-1] if mode == 'short' else body)
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            with server.lock:
                server.live -= 1


def transfer(root, server, size):
    server.total = size
    server.calls = []
    server.peak = 0
    name = f'data-{size}'
    p = Profile(root, 'profile-' + name)
    with p.worker():
        fetch(p, server.url, name)
        deadline = time.monotonic() + 240
        while time.monotonic() < deadline:
            state = p.query('SELECT state,reason,progress FROM downloads')
            if state[0][0] != 'active':
                break
            time.sleep(.05)
        require(state == [('done', None, size)], (state, server.calls[-4:]))
        p.quit()
    require(2 <= server.peak <= 8, server.peak)
    require(sorted(server.calls) == [(i, min(i+M, size), '"rev1"' if i else None)
                                     for i in range(0, size, M)], 'range coverage')
    actual, expected = hashlib.sha256(), hashlib.sha256()
    with (root / name).open('rb') as f:
        for i in range(0, size, M):
            actual.update(f.read(M))
            expected.update(block(i // M, size))
        require(not f.read(1) and actual.digest() == expected.digest(), 'hash')
    print('AC-1', size, len(server.calls), server.peak, actual.hexdigest(), flush=True)


def control(p, action, ok=True, job=1, **options):
    version = p.query(f'SELECT version FROM downloads WHERE id={job}')[0][0]
    payload = dict(action=action, version=version, http=True)
    payload.update(options)
    return p.client('--control', str(job), ok=ok, data=json.dumps(payload).encode())


def interrupted(root, server):
    p = Profile(root, 'interrupt')
    server.total = 4*M+73
    server.mode = 'stall'
    server.release.clear()
    with p.worker() as child:
        fetch(p, server.url, 'recovered')
        until(lambda: p.query('SELECT progress FROM downloads') == [(server.total-M,)], 'out of order')
        child.kill()
        child.wait()
    server.release.set()
    until(lambda: not server.live, 'pending callbacks')
    work = next((p.root / 'work').iterdir())
    frozen = work.read_bytes()
    require(frozen[M:2*M] == bytes(M) and frozen[2*M:3*M] == block(2, server.total), 'hole')
    server.calls = []
    with p.worker():
        require('fresh' in control(p, 'retry', False, url=server.url+'?new'), 'URL changed')
        require('insecure' in control(p, 'retry', False, url=server.url, http=False), 'HTTP consent')
        require(not server.calls, 'unproven URL requested')
        for mode in ('full', 'changed', 'bounds', 'total', 'encoding', 'short', 'login', '416'):
            server.mode = mode
            control(p, 'retry', url=server.url)
            until(lambda: p.query('SELECT state FROM downloads') == [('waiting',)], mode)
            require(work.read_bytes() == frozen and not p.query('SELECT * FROM artifacts'), mode)
        server.mode = ''
        control(p, 'retry', url=server.url)
        until(lambda: (root / 'recovered').exists(), 'not recovered')
        require((root / 'recovered').read_bytes() == b''.join(block(i, server.total) for i in range(5)), 'bytes')
        require(server.calls == [(M, 2*M, '"rev1"')]*9, server.calls)
        p.quit()
    print('AC-2/3 SIGKILL, eight invalid replies unchanged, only gap requested', flush=True)


def login(root, server):
    server.total = M+32
    server.mode = 'form'
    p = Profile(root, 'login')
    with p.worker():
        fetch(p, server.url, 'login.bin')
        until(lambda: p.query('SELECT state,progress FROM downloads') == [('waiting', M)], 'login accepted')
        require(not (root / 'login.bin').exists() and next((p.root / 'work').iterdir()).stat().st_size == M,
                'login bytes written')
        p.quit()
    print('AC-2 untyped HTML in later 206 refused', flush=True)


def prologues(root, server):
    for mode in ('page200', 'page206'):
        server.total = M + len(PAGE)
        server.mode = mode
        p = Profile(root, mode)
        with p.worker():
            fetch(p, server.url, mode + '.bin')
            until(lambda: p.query('SELECT state FROM downloads') == [('waiting',)], mode)
            require(not p.query('SELECT * FROM artifacts') and not (root / (mode + '.bin')).exists(), mode)
            if mode == 'page206':
                require(next((p.root / 'work').iterdir()).read_bytes() == bytes(M), 'changed partial')
            p.quit()
    print('AC-2 split BOM, comments and login tags rejected on 200 and 206', flush=True)


def binary(root, server):
    server.total = 3*M
    server.mode = 'binary'
    p = Profile(root, 'bin')
    with p.worker():
        fetch(p, server.url, 'binary.bin')
        until(lambda: (root / 'binary.bin').exists(), 'false login')
        expected = bytes(M) + b'\x00\xff<form>' + bytes([1])*(M-8) + bytes([2])*M
        require((root / 'binary.bin').read_bytes() == expected, 'binary changed')
        p.quit()
    print('AC-2 embedded binary form preserved', flush=True)


def controls(root, server):
    p = Profile(root, 'controls')
    server.mode = 'stall'
    server.release.clear()
    with p.worker():
        for job in (1, 2):
            fetch(p, server.url, f'cancel-{job}', duplicate=job-1)
        until(lambda: p.query('SELECT count(*) FROM downloads WHERE progress=size-1048576') == [(2,)], 'stall')
        require('stale' in control(p, 'pause', False, version=1), 'stale selection')
        require('stale' in control(p, 'pause', False, version=999, allowProgress=True), 'future version')
        control(p, 'pause', version=2, allowProgress=True)
        control(p, 'resume')
        require('stale' in control(p, 'pause', False, version=2, allowProgress=True), 'pause replay')
        old = p.query('SELECT version FROM downloads WHERE id=1')[0][0]
        control(p, 'first')
        require('stale' in control(p, 'pause', False, version=old, allowProgress=True), 'priority replay')
        control(p, 'last', job=2)
        require(p.query('SELECT priority FROM public_files ORDER BY download') == [('Tinggi',), ('Rendah',)], 'order')
        control(p, 'pause')
        require('state' in control(p, 'pause', False), 'double pause')
        start = time.monotonic()
        control(p, 'discard', job=2)
        require(time.monotonic()-start < 2 and len(list((p.root / 'work').iterdir())) == 1, 'cancel blocked')
        p.quit()
    server.release.set()
    server.mode = ''
    with p.worker():
        require(p.query('SELECT state,reason FROM downloads ORDER BY id') ==
                [('paused', 'manual'), ('waiting', 'cancelled')], 'pause lost')
        control(p, 'resume', url=server.url)
        until(lambda: (root / 'cancel-1').exists(), 'resume')
        require(not (root / 'cancel-2').exists(), 'cancel published')
        p.quit()
    print('AC-4 stale, priority, pause across restart, cancel stalled request, discard', flush=True)


def complete(root, server):
    p = Profile(root, 'complete')
    server.total = 777
    with p.worker(stop='segment') as child:
        fetch(p, server.url, 'complete.bin')
        kill_stopped(child)
    server.calls = []
    with p.worker():
        control(p, 'retry', url=server.url)
        until(lambda: (root / 'complete.bin').exists(), '416 complete')
        require(server.calls == [(777, 777, '"rev1"')] and (root / 'complete.bin').read_bytes() == bytes(777), '416')
        p.quit()
    print('AC-2 416 exact coverage and ETag rechecked', flush=True)


def paused_sleep(root, server):
    p = Profile(root, 'paused-sleep')
    server.mode = 'single'
    server.release.clear()
    with p.worker():
        fetch(p, server.url, 'paused-single')
        until(lambda: next((p.root / 'work').iterdir()).stat().st_size == 2000, 'single')
        p.client('--pause', '1')
        (p.root / 'simulate-sleep').touch()
        require('fresh' in control(p, 'resume', False), 'panel mixed unvalidated bytes')
        require('fresh' in p.client('--resume', '1', ok=False), 'CLI mixed unvalidated bytes')
        require('mode=ready' in p.client('--status'), 'recovery mode')
        control(p, 'last')
        p.quit()
    server.release.set()
    until(lambda: not server.live, 'single callback')
    with p.worker():
        require(p.query('SELECT state,reason,progress FROM downloads') == [('paused', 'manual', 2000)], 'sleep')
        p.quit()
    print('AC-3/4 sleep while paused, both commands retain unvalidated partial', flush=True)


def capacity(root, server):
    p = Profile(root, 'capacity')
    server.mode = 'blocked'
    server.release.clear()
    server.calls = []
    with p.worker():
        # 024 defaults to three files. Isolate the existing connection limits.
        p.client('--control', '0', data=b'{"downloads":18}')
        for i in range(18):
            host = ['127.0.0.1', 'localhost'][i // 9]
            fetch(p, server.url.replace('127.0.0.1', host) + f'?n={i}', f'queued-{i}')
        until(lambda: server.live == 16, '16 slots')
        require(len(server.calls) == 16 and not p.query('SELECT * FROM segments'), 'excess handles')
        p.client('--pause', '1')
        control(p, 'pause', job=10)
        until(lambda: len(server.calls) == 18, 'pending jobs not admitted')
        p.client('--resume', '1')
        control(p, 'resume', job=10)
        time.sleep(.1)
        require(len(server.calls) == 18, 'resume bypassed slots')
        for i in range(18, 0, -1):
            control(p, 'keep', job=i)
        require(not p.query('SELECT * FROM reservations'), 'cancel reservations')
        p.quit()
    server.release.set()
    until(lambda: not server.live, 'requests did not exit')
    require(len(list((p.root / 'work').iterdir())) == 18, 'keep removed file')
    print('AC-1/4 18 downloads, eight per host, 16 global, cancel and keep', flush=True)


def interruption(root, server, mode):
    p = Profile(root, mode)
    server.mode = 'stall'
    server.release.clear()
    server.total = 3*M
    folder = root / (mode + '-folder')
    folder.mkdir()
    with p.worker():
        fetch(p, server.url, mode + '.bin', folder=str(folder))
        until(lambda: p.query('SELECT progress FROM downloads') == [(2*M,)], 'missing receipts')
        work = next((p.root / 'work').iterdir())
        frozen = work.read_bytes()
        if mode == 'volume':
            folder.rename(root / 'old')
            folder.mkdir()
        elif mode == 'sleep':
            (p.root / 'simulate-sleep').touch()
        else:
            work.chmod(0o400)
        server.release.set()
        until(lambda: p.query('SELECT state FROM downloads') == [('waiting',)], mode)
        require(work.read_bytes() == frozen and not list(folder.iterdir()), 'write after ' + mode)
        if mode == 'volume':
            require('folder' in control(p, 'retry', False, url=server.url), 'wrong volume')
            folder.rmdir()
            (root / 'old').rename(folder)
        elif mode == 'sleep':
            (p.root / 'simulate-sleep').unlink()
        else:
            work.chmod(0o600)
        server.mode = ''
        control(p, 'retry', url=server.url)
        until(lambda: (folder / (mode + '.bin')).exists(), mode + ' recovery')
        p.quit()
    print('AC-3', mode, 'stopped before write, restored and rechecked', flush=True)


def cancel_missing(root, server):
    p = Profile(root, 'missing')
    server.mode = 'stall'
    server.release.clear()
    server.total = 3*M
    folder = root / 'destination'
    folder.mkdir()
    with p.worker():
        for i in range(2):
            fetch(p, server.url, f'gone-{i}', folder=str(folder), duplicate=i)
        until(lambda: p.query('SELECT count(*) FROM downloads WHERE progress=2097152') == [(2,)], 'pending')
        folder.rename(root / 'detached')
        control(p, 'keep')
        control(p, 'discard', job=2)
        p.quit()
    server.release.set()
    until(lambda: not server.live, 'callbacks after cancel')
    for restore in (False, True):
        if restore:
            (root / 'detached').rename(folder)
        with p.worker():
            require(p.query('SELECT reason FROM downloads') == [('cancelled',)]*2, 'cancel lost')
            require(not p.query('SELECT * FROM reservations'), 'reservation not released')
            require(len(list((p.root / 'work').iterdir())) == 1, 'discard failed')
            p.quit()
    print('AC-4 cancel without destination, keep and discard across two restarts', flush=True)


def retry_slot(root, server):
    p = Profile(root, 'conflict')
    server.mode = 'stall'
    server.release.clear()
    server.calls = []
    server.total = 3*M
    target = root / 'slot.bin'
    with p.worker():
        fetch(p, server.url, target.name)
        until(lambda: p.query('SELECT progress FROM downloads') == [(2*M,)], 'slot pending')
        target.write_bytes(b'other')
        server.release.set()
        until(lambda: p.query('SELECT reason FROM downloads') == [('slot',)], 'slot conflict')
        require('occupied' in control(p, 'retry', False), 'reported success on conflict')
        require(target.read_bytes() == b'other' and not p.query('SELECT * FROM artifacts'), 'clobbered')
        target.rename(root / 'rival')
        p.quit()
    with p.worker():
        require(not target.exists(), 'automatic retry')
        control(p, 'retry')
        require(target.read_bytes() == b''.join(block(i, server.total) for i in range(3)), 'retry content')
        p.quit()
    with p.worker():
        require(len(server.calls) == 3 and (root / 'rival').read_bytes() == b'other', 'repeated GET')
        for table in ('artifacts', 'history', 'evaluations'):
            require(p.query('SELECT count(*) FROM ' + table) == [(1,)], table)
        p.quit()
    print('AC-4 explicit retry after conflict, three GETs and one publication', flush=True)


def desktop(root, server):
    p = Profile(root, 'desktop')
    server.mode = 'stall'
    server.release.clear()
    for name, source in (('ui', 'worker_ui'), ('panel', 'download_ui')):
        subprocess.run(['clang', '-dynamiclib', '-framework', 'AppKit', '-fobjc-arc',
                        f'tests/macos/{source}.m', '-o', root / (name + '.dylib')], cwd=ROOT, check=True)
    with p.worker():
        fetch(p, server.url, 'ui-1')
        fetch(p, server.url, 'ui-2', duplicate=1)
        until(lambda: p.query('SELECT count(*) FROM downloads WHERE progress=size-1048576') == [(2,)], 'UI')
        control(p, 'pause', job=2)
        env = dict(p.env, DYLD_INSERT_LIBRARIES=f'{root}/ui.dylib:{root}/panel.dylib',
                   BDSM_AX='Kelola\n?Dijeda\nKeluar sepenuhnya')
        result = subprocess.run([p.binary], env=env, cwd=p.root, capture_output=True, timeout=25, text=True)
        require(not result.returncode and '1 diterapkan, 1 dilewati' in result.stdout, result)
    server.release.set()
    until(lambda: not server.live, 'UI requests')
    print('AC-4 AX Kelola, mixed selection, 1 applied, 1 skipped with reason', flush=True)


def main():
    with tempfile.TemporaryDirectory(dir='/tmp') as tmp:
        root = Path(tmp).resolve()
        subprocess.run(['clang', '-Wall', '-Werror', 'tests/macos/download_rate.c',
                        '-o', root / 'rate'], check=True, cwd=ROOT)
        subprocess.run([root / 'rate'], check=True)
        print('AC-1 two seconds, 4% flat, 5% increase, trial rollback, cap eight', flush=True)
        subprocess.run(['blood', 'build', 'bdsm.main', '-o', root / 'bdsm'], check=True, cwd=ROOT)
        with ThreadingHTTPServer(('127.0.0.1', 0), Handler) as server:
            server.url = f'http://127.0.0.1:{server.server_port}/source'
            server.lock = threading.Lock()
            server.live = 0
            server.release = threading.Event()
            server.mode = ''
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                transfer(root, server, 6*M+17)
                interrupted(root, server)
                controls(root, server)
                login(root, server)
                binary(root, server)
                prologues(root, server)
                server.mode = ''
                complete(root, server)
                paused_sleep(root, server)
                capacity(root, server)
                for fault in ('volume', 'sleep', 'permission'):
                    interruption(root, server, fault)
                cancel_missing(root, server)
                retry_slot(root, server)
                desktop(root, server)
                server.mode = ''
                transfer(root, server, 4096*M+17)
            finally:
                server.shutdown()


if __name__ == '__main__':
    main()
