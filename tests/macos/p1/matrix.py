"""Run from repository root with PYTHONPATH=. and the private test environment."""
import json
from peer import peer
from providers.p1.cloud import B2, Drive, OneDrive, Dropbox
import time
import signal
import subprocess
import sys
from dataclasses import replace
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase, main
from unittest.mock import patch

from providers.p1.direct import SMB, WebDAV
from providers.p1.transfer import Profile, Transfer, digest
from servers import direct, azurite

ACTIONS = frozenset('list read write verify resume-read resume-write cleanup'.split())
DATA = bytes(range(256)) * 1400


class Matrix(TestCase):
    def exercise(self, adapter):
        with TemporaryDirectory() as root:
            journal = Path(root) / 'effects.sqlite'
            now = int(time.time())
            profile = Profile(adapter.service, 'local038', adapter.origin, 'v1', 's1', ACTIONS,
                              now, now + 300, exclusive=True, production=False)

            def reopen(**kwargs):
                return Transfer(adapter, replace(profile, **kwargs), journal)

            t = reopen()
            self.assertEqual(t.inventory(), {})
            for name in ('../x', '/x', 'a:b', 'a\\b', 'NUL.txt', 'x.', 'x'*121, 'a%2fb'):
                with self.assertRaises(ValueError):
                    t.upload(name, DATA)
            for changes in (dict(site=True), dict(exclusive=False), dict(production=True),
                            dict(account="other"), dict(expires=now), dict(root="wrong"),
                            dict(actions=ACTIONS-{'write'}), dict(actions=ACTIONS-{'verify'})):
                with self.assertRaises(PermissionError):
                    reopen(**changes).upload('blocked', DATA)
            self.assertEqual(t.inventory(), {})
            self.assertEqual(t.upload('first', DATA), 'verified')
            with self.assertRaises(PermissionError):
                reopen(actions=ACTIONS-{'cleanup'}).cleanup('first')
            with self.assertRaises(PermissionError):
                reopen(actions=ACTIONS-{'read'}).upload('blocked', DATA)
            with self.assertRaises(PermissionError):
                reopen(actions=ACTIONS-{'list'}).inventory()
            rev = t.inventory()['first']
            if hasattr(adapter, 'fault'):
                for failure in ['partial', 'duplicate'] + (['incomplete'] if isinstance(adapter, Drive)
                                                            and adapter.service == 'drive' else []):
                    adapter.fault = failure
                    with self.assertRaises(IOError):
                        t.upload('blocked', DATA)
                adapter.fault = None
                read = adapter.read

                def change_revision(*args):
                    data = read(*args)
                    adapter.fault = 'revision'
                    return data

                with patch.object(adapter, 'read', side_effect=change_revision):
                    with self.assertRaisesRegex(IOError, 'integrity failure'):
                        t.read('first', rev, digest(DATA))
                adapter.fault = None
                self.assertNotIn('blocked', t.inventory())
            self.assertEqual(reopen(site=True).read('first', rev, digest(DATA), DATA[:123]), DATA)
            with self.assertRaises(PermissionError):
                reopen(actions=ACTIONS-{'resume-read'}).read('first', rev, digest(DATA), DATA[:1])
            with self.assertRaises(IOError):
                t.read('first', rev, digest(DATA), b'bad')
            with self.assertRaises(IOError):
                t.read('first', 'foreign', digest(DATA))
            with self.assertRaises(FileExistsError):
                t.upload('FIRST', b'other')
            with self.assertRaises(PermissionError):
                reopen(revision='v2').reconcile('first')
            with self.assertRaises(PermissionError):
                reopen(site=True).cleanup('first')
            if hasattr(adapter, 'stage'):
                split = getattr(adapter, 'quantum', 10000)
                if hasattr(adapter, 'quantum'):
                    with self.assertRaises(ValueError):
                        t.upload('second', DATA, 1)
                self.assertEqual(t.upload('second', DATA, split), 'partial')
                if adapter.service == 'dropbox':
                    self.assertEqual(t.upload('third', DATA[::-1], split), 'partial')
                    self.assertEqual(reopen().resume('third', DATA[::-1]), 'verified')
                with self.assertRaises(IOError):
                    reopen().resume('second', DATA[:-1])
                with self.assertRaises(PermissionError):
                    reopen(actions=ACTIONS-{'resume-write'}).resume('second', DATA)
                self.assertEqual(reopen(session='s2').resume('second', DATA), 'verified')
                with self.assertRaises(IOError):
                    t.resume('second', DATA)
            else:
                with self.assertRaises(ValueError):
                    t.upload('second', DATA, 100)
            if adapter.service in ('drive', 'onedrive', 'dropbox'):
                before = t.inventory()
                t.upload('corrupt', DATA, split)
                adapter.corrupt()
                with self.assertRaisesRegex(IOError, 'changed session bytes'):
                    reopen().resume('corrupt', DATA)
                self.assertEqual(before, t.inventory())
                self.assertEqual(reopen().reconcile('corrupt'), 'uncertain')
            if adapter.service == 'azure':
                before = t.inventory()
                t.upload('corrupt', DATA, 100)
                _, token = json.loads(t._record('corrupt')[2])
                scratch = adapter.staging.get_blob_client('work-' + token)
                scratch.stage_block(token, b'z' * 100)
                with self.assertRaisesRegex(IOError, 'changed Azure prefix'):
                    reopen().resume('corrupt', DATA)
                self.assertEqual(before, t.inventory())
                self.assertEqual(reopen().reconcile('corrupt'), 'uncertain')
            create = adapter.create

            def disconnect(name, data):
                create(name, data)
                raise ConnectionResetError()

            with patch.object(adapter, 'create', side_effect=disconnect) as send:
                with self.assertRaises(ConnectionResetError):
                    t.upload('lost', DATA)
                for _ in range(2):
                    self.assertEqual(reopen().reconcile('lost'), 'uncertain')
                self.assertEqual(send.call_count, 1)
                with self.assertRaises(PermissionError):
                    t.cleanup('lost')
            # Record the intent but let an independent writer create identical bytes.
            with patch.object(adapter, 'create', side_effect=ConnectionResetError):
                with self.assertRaises(ConnectionResetError):
                    t.upload('race', DATA)
            create('race', DATA)
            self.assertEqual(reopen().reconcile('race'), 'uncertain')
            with self.assertRaises(PermissionError):
                t.cleanup('race')
            if hasattr(adapter, 'delete'):
                result = subprocess.run([sys.executable, '-B', Path(__file__).with_name('crash.py'),
                                         adapter.service, str(adapter.port), journal], timeout=30)
                self.assertEqual(result.returncode, -signal.SIGKILL)
                for _ in range(2):
                    self.assertEqual(reopen().reconcile('crash'), 'uncertain')
                self.assertEqual(t.read('crash', t.inventory()['crash'], digest(b'persisted')), b'persisted')
                with self.assertRaises(PermissionError):
                    t.cleanup('crash')
                with self.assertRaises(OSError):
                    adapter.create('first', b'collision')
                self.assertEqual(t.read('first', rev, digest(DATA)), DATA)
                t.cleanup('first')
                self.assertNotIn('first', t.inventory())
                self.assertEqual(reopen().reconcile('first'), 'removed')
            else:
                with self.assertRaises(PermissionError):
                    t.cleanup('first')
            self.assertIn('race', t.inventory())
            self.assertIn('lost', t.inventory())

    def test_drive(self):
        with peer(Drive) as remote:
            self.exercise(remote)

    def test_onedrive(self):
        with peer(OneDrive) as remote:
            self.exercise(remote)

    def test_dropbox(self):
        with peer(Dropbox) as remote:
            self.exercise(remote)

    def test_b2(self):
        with peer(B2) as remote:
            self.exercise(remote)

    def test_dav(self):
        with direct(WebDAV) as remote:
            self.exercise(remote)

    def test_smb(self):
        with direct(SMB) as remote:
            self.exercise(remote)

    def test_azure(self):
        with azurite() as remote:
            self.exercise(remote)


if __name__ == '__main__':
    main(verbosity=2)
