"""Lose a real successful response before the caller records its receipt."""
import os
import signal
import sys
import time

from providers.p1.direct import WebDAV, SMB
from providers.p1.transfer import Profile, Transfer

kind, port, journal = sys.argv[1:]
adapter = {'dav': WebDAV, 'smb': SMB}[kind](int(port))
now = int(time.time())
profile = Profile(kind, "local038", adapter.origin, "v1", "crash",
                  frozenset(("list", "read", "write", "verify")),
                  now, now + 60, exclusive=True, production=False)
create = adapter.create


def terminate(name, data):
    create(name, data)
    os.kill(os.getpid(), signal.SIGKILL)


adapter.create = terminate
Transfer(adapter, profile, journal).upload("crash", b"persisted")
