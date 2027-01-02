from io import BytesIO
from contextlib import contextmanager
from threading import Thread
from tempfile import TemporaryDirectory
from wsgiref.simple_server import make_server, WSGIRequestHandler

from providers.p1.direct import WebDAV, SMB


class Quiet(WSGIRequestHandler):
    def log_message(self, *args):
        pass


@contextmanager
def direct(kind):
    with TemporaryDirectory() as root:
        if kind == WebDAV:
            from wsgidav.wsgidav_app import WsgiDAVApp
            app = WsgiDAVApp(dict(provider_mapping={"/": root}, verbose=0,
                                  simple_dc={"user_mapping": {"*": True}},
                                  logging={"enable": False}))
            def bounded(env, respond):
                size = int(env.get("CONTENT_LENGTH") or 0)
                env["wsgi.input"] = BytesIO(env["wsgi.input"].read(size))
                return app(env, respond)
            server = make_server("127.0.0.1", 0, bounded, handler_class=Quiet)
        else:
            from impacket.smbserver import SimpleSMBServer
            from impacket.ntlm import compute_lmhash, compute_nthash
            fixture = SimpleSMBServer(listenAddress="127.0.0.1", listenPort=0)
            fixture.setSMB2Support(True)
            fixture.addShare("lab", root)
            fixture.addCredential("local038", 1, compute_lmhash("fixture038"),
                                  compute_nthash("fixture038"))
            server = fixture.getServer()
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()
        adapter = kind(server.server_address[1])
        try:
            yield adapter
        finally:
            if kind == SMB:
                adapter.close()
            server.shutdown()
            server.server_close()
            worker.join()


@contextmanager
def azurite():
    import base64
    import os
    import re
    import subprocess
    from providers.p1.cloud import Azure
    key = base64.b64encode(os.urandom(32)).decode()
    with TemporaryDirectory() as root:
        proc = subprocess.Popen(['.blood/038/node_modules/.bin/azurite-blob', '--blobPort', '0',
                                 '--blobHost', '127.0.0.1', '--location', root, '--disableTelemetry'],
                                env=dict(PATH=os.environ['PATH'], HOME=root, AZURITE_ACCOUNTS='local038:'+key),
                                stdout=subprocess.PIPE, text=True)
        try:
            for line in proc.stdout:
                match = re.search(r'successfully listens on http://127\.0\.0\.1:(\d+)', line)
                if match:
                    adapter = Azure(int(match[1]), key)
                    with adapter.session, adapter.container, adapter.staging:
                        adapter.container.create_container()
                        adapter.staging.create_container()
                        yield adapter
                    return
            raise IOError("Azurite not listening")
        finally:
            proc.terminate()
            proc.wait(timeout=10)
            proc.stdout.close()
