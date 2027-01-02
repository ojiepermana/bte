"""Small, flat, single-writer loopback roots for local qualification only."""
import re
from http.client import HTTPConnection
from urllib.parse import unquote
from defusedxml.ElementTree import fromstring

LIMIT = 2 * 1024 * 1024


def leaf(name):
    if (not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_.-]{0,119}', name)
            or name.endswith('.') or re.fullmatch(
                r'CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9]', name.split('.')[0], re.I)):
        raise ValueError("outside portable flat namespace")
    return name


class LocalHTTP:
    def __init__(self, port):
        if type(port) != int or not 1024 <= port <= 65535:
            raise ValueError("local fixture port")
        self.port = port
        self.origin = f'http://127.0.0.1:{port}'

    def request(self, method, path, data=None, headers=None, codes=(200,)):
        conn = HTTPConnection("127.0.0.1", self.port, timeout=6)
        try:
            conn.request(method, path, data, headers or {})
            reply = conn.getresponse()
            body = reply.read(LIMIT + 1)
            if reply.status not in codes or len(body) > LIMIT:
                raise IOError(method, reply.status)
            return body, reply.headers
        finally:
            conn.close()


class WebDAV(LocalHTTP):
    service = "dav"

    def inventory(self):
        body, _ = self.request('PROPFIND', '/', headers={'Depth': '1'}, codes=(207,))
        items = {}
        for row in fromstring(body).findall('{DAV:}response'):
            path = unquote(row.findtext('{DAV:}href'))
            if path == '/':
                continue
            if not path.startswith('/') or path[1:] in items:
                raise IOError("unexpected DAV member")
            rev = row.findtext('.//{DAV:}getetag')
            if not rev or rev.startswith("W/"):
                raise IOError("missing strong revision")
            items[leaf(path[1:])] = rev.strip('"')
        return items

    def read(self, name, rev, start):
        headers = {'If-Match': f'"{rev}"'}
        if start:
            headers['Range'] = f'bytes={start}-'
        data, meta = self.request('GET', '/' + leaf(name), headers=headers,
                                  codes=(206,) if start else (200,))
        if start and not meta.get("Content-Range", "").startswith(f"bytes {start}-"):
            raise IOError("range mismatch")
        return data

    def create(self, name, data):
        _, meta = self.request("PUT", "/" + leaf(name), data,
                               {"If-None-Match": "*"}, (201,))
        return meta.get("ETag", "").strip('"')

    def delete(self, name, rev):
        self.request("DELETE", "/" + leaf(name), headers={"If-Match": f'"{rev}"'},
                     codes=(204,))


class SMB(LocalHTTP):
    service = "smb"
    root = r"\\127.0.0.1\lab"

    def __init__(self, port):
        super().__init__(port)
        import smbclient
        self.client = smbclient
        self.client.ClientConfig(skip_dfs=True)
        self.options = dict(port=port, username="local038", password="fixture038",
                            connection_cache={}, auth_protocol="ntlm")

    def close(self):
        self.client.reset_connection_cache(connection_cache=self.options['connection_cache'])

    def path(self, name):
        return self.root + "\\" + leaf(name)

    def version(self, name):
        info = self.client.lstat(self.path(name), **self.options)
        if info.st_file_attributes & 0x410:
            raise IOError("directory or reparse point")
        return f"{info.st_ino}.{info.st_mtime_ns}.{info.st_size}"

    def inventory(self):
        return {n: self.version(n) for n in self.client.listdir(self.root, **self.options)}

    def read(self, name, rev, start):
        if self.version(name) != rev:
            raise IOError("revision changed")
        with self.client.open_file(self.path(name), 'rb', **self.options) as f:
            f.seek(start)
            return f.read(LIMIT + 1)

    def create(self, name, data):
        with self.client.open_file(self.path(name), 'xb', **self.options) as f:
            f.write(data)
        return self.version(name)

    def delete(self, name, rev):
        if self.version(name) != rev:
            raise IOError("revision changed")
        self.client.remove(self.path(name), **self.options)

    def stage(self, name, prefix, total):
        from uuid import uuid4
        part = 'work-' + uuid4().hex
        return [part, self.create(part, prefix)]

    def finish(self, name, token, prefix, tail):
        part, rev = token
        if self.read(part, rev, 0) != prefix:
            raise IOError("staging prefix changed")
        with self.client.open_file(self.path(part), "r+b", **self.options) as f:
            f.seek(len(prefix))
            f.write(tail)
        # The fixed lab share needs no DFS lookup of the absent destination.
        from smbclient._io import SMBFileTransaction, SMBRawIO, set_info
        from smbprotocol.file_info import FileRenameInformation
        from smbprotocol.open import CreateOptions, FilePipePrinterAccessMask

        rename = FileRenameInformation()
        rename["replace_if_exists"] = False
        rename["file_name"] = leaf(name)
        with SMBRawIO(self.path(part), desired_access=FilePipePrinterAccessMask.DELETE,
                      create_options=CreateOptions.FILE_OPEN_REPARSE_POINT,
                      share_access="rwd", **self.options) as raw:
            with SMBFileTransaction(raw) as transaction:
                set_info(transaction, rename)
        return self.version(name)
