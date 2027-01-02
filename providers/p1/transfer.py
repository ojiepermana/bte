"""Public qualification interface. Use one private journal per exclusive root."""
import hashlib
import json
import sqlite3
import time
from contextlib import closing
from dataclasses import dataclass

from .direct import LIMIT, leaf


def digest(data):
    return hashlib.sha256(data).hexdigest()


@dataclass(frozen=True)
class Profile:
    service: str
    account: str
    root: str
    revision: str
    session: str
    actions: frozenset
    checked: int
    expires: int
    exclusive: bool = False
    site: bool = False
    production: bool = True


class Transfer:
    def __init__(self, adapter, profile, journal):
        self._remote = adapter
        self.profile = profile
        self.journal = journal
        with closing(sqlite3.connect(journal)) as db:
            db.execute("""CREATE TABLE IF NOT EXISTS intents(
                name TEXT PRIMARY KEY COLLATE NOCASE, binding TEXT NOT NULL,
                sha TEXT NOT NULL, state TEXT NOT NULL, receipt TEXT)""")

    def check(self, *actions):
        p = self.profile
        if (p.production or p.service != self._remote.service
                or p.root != self._remote.origin or p.account != 'local038'
                or not p.revision or not p.session or not 0 < p.checked <= time.time() < p.expires
                or not p.actions.issuperset(actions)):
            raise PermissionError("no current proof")
        if set(actions) & {'write', 'resume-write', 'cleanup'} and (p.site or not p.exclusive):
            raise PermissionError("exclusive destination required")
        return json.dumps([p.service, p.account, p.root, p.revision])

    def inventory(self):
        self.check('list')
        items = self._remote.inventory()
        if (len({leaf(n).lower() for n in items}) != len(items)
                or not all(isinstance(r, str) and r for r in items.values())):
            raise IOError("ambiguous inventory")
        return items

    def read(self, name, version, sha, prefix=b''):
        self.check('read', 'verify')
        if prefix:
            self.check('resume-read')
        if self.inventory().get(leaf(name)) != version or not version:
            raise IOError("stale source")
        data = prefix + self._remote.read(name, version, len(prefix))
        if len(data) > LIMIT or digest(data) != sha or self.inventory().get(name) != version:
            raise IOError("integrity failure")
        return data

    def _record(self, name):
        with closing(sqlite3.connect(self.journal)) as db:
            row = db.execute("SELECT name,binding,sha,state,receipt FROM intents WHERE name=?",
                             (leaf(name),)).fetchone()
        if not row or row[0] != name or row[1] != self.check('list'):
            raise PermissionError("foreign intent")
        return row[2:]

    def _transition(self, name, expected, state, receipt=None):
        with closing(sqlite3.connect(self.journal)) as db, db:
            result = db.execute("""UPDATE intents SET state=?, receipt=?
                WHERE name=? AND state=? AND binding=?""",
                                (state, receipt, name, expected, self.check('list')))
            if result.rowcount != 1:
                raise IOError("intent already claimed")

    def upload(self, name, data, split=0):
        binding = self.check('write', 'read', 'verify', 'list')
        if not isinstance(data, bytes) or not 0 < len(data) <= LIMIT:
            raise ValueError("small fixture required")
        if type(split) != int or split % getattr(self._remote, 'quantum', 1):
            raise ValueError("invalid chunk boundary")
        if split:
            self.check('resume-write')
            if not hasattr(self._remote, 'stage') or not 0 < split < len(data):
                raise ValueError("unsupported checkpoint")
        if leaf(name).lower() in {n.lower() for n in self.inventory()}:
            raise FileExistsError(name)
        with closing(sqlite3.connect(self.journal)) as db, db:
            db.execute("INSERT INTO intents VALUES(?,?,?,'pending',NULL)",
                       (name, binding, digest(data)))
        self.check('write')
        if split:
            token = self._remote.stage(name, data[:split], len(data))
            self._transition(name, 'pending', 'partial', json.dumps([split, token]))
            return 'partial'
        rev = self._remote.create(name, data)
        return self._finish(name, rev)

    def resume(self, name, data):
        self.check('write', 'resume-write', 'read', 'verify')
        sha, state, receipt = self._record(name)
        if state != 'partial' or digest(data) != sha:
            raise IOError("changed source or missing checkpoint")
        split, token = json.loads(receipt)
        if name.lower() in {n.lower() for n in self.inventory()}:
            raise FileExistsError(name)
        self._transition(name, 'partial', 'pending')
        self.check('write', 'resume-write')
        rev = self._remote.finish(name, token, data[:split], data[split:])
        return self._finish(name, rev)

    def _finish(self, name, rev):
        if not rev:
            return 'uncertain'
        self._transition(name, 'pending', 'published', rev)
        return self.reconcile(name)

    def reconcile(self, name):
        sha, state, rev = self._record(name)
        if state != 'published':
            return 'uncertain' if state in ('pending', 'deleting') else state
        self.read(name, rev, sha)
        return 'verified'

    def cleanup(self, name):
        self.check('cleanup')
        _, state, rev = self._record(name)
        if state != 'published' or not hasattr(self._remote, 'delete'):
            raise PermissionError("no owned cleanup")
        self.reconcile(name)
        self._transition(name, 'published', 'deleting')
        self.check('cleanup')
        self._remote.delete(name, rev)
        if name in self.inventory():
            raise IOError("cleanup incomplete")
        self._transition(name, 'deleting', 'removed')
