"""Provider-specific local HTTP contracts. No external endpoints or credentials."""
from uuid import uuid4
import hashlib
import json
import re
from urllib.parse import urlencode

from .direct import LocalHTTP, LIMIT, leaf


def opaque(value):
    if not isinstance(value, str) or not re.fullmatch(r'[A-Za-z0-9_!.-]{1,256}', value) or value in ('.', '..'):
        raise IOError("bad fixture identifier")
    return value


def index(rows, key, revision):
    items = {}
    for row in rows:
        name = leaf(row[key])
        if name in items:
            raise IOError("ambiguous name")
        items[name] = revision(row)
    return items


class API(LocalHTTP):
    def rpc(self, path, payload=None):
        body = None if payload is None else json.dumps(payload).encode()
        raw, _ = self.request("GET" if body is None else "POST", path, body,
                              {"Content-Type": "application/json"}, (200, 201))
        return json.loads(raw)

    def session(self, url):
        if not url.startswith(self.origin + "/session/"):
            raise IOError("outside fixture")
        return "/session/" + opaque(url[len(self.origin + "/session/"):])

    def download(self, path, start, headers=None, method='GET'):
        options = dict(headers or {})
        if start:
            options['Range'] = f'bytes={start}-'
        body, meta = self.request(method, path, headers=options, codes=(206,) if start else (200,))
        if start and not meta.get('Content-Range', '').startswith(f'bytes {start}-'):
            raise IOError("wrong byte range")
        return body


class Drive(API):
    service = "drive"
    quantum = 256 * 1024

    def revision(self, item):
        return json.dumps([opaque(item['id']), opaque(item['version'])])

    def inventory(self):
        query = urlencode(dict(q="'root' in parents and trashed=false",
                               fields="nextPageToken,incompleteSearch,files(id,name,version)"))
        page = self.rpc('/drive/v3/files?' + query)
        if page.get("nextPageToken") or page.get("incompleteSearch"):
            raise IOError("partial listing")
        return index(page["files"], "name", self.revision)

    def read(self, name, rev, start):
        ident, _ = json.loads(rev)
        return self.download('/drive/v3/files/' + opaque(ident) + '?alt=media', start)

    def begin(self, name, total, staging=False):
        _, headers = self.request('POST', '/upload/drive/v3/files?uploadType=resumable&fields=id,version',
                                  json.dumps({'name': leaf(name), 'parents': ['staging' if staging else 'root']}).encode(),
                                  {'Content-Type': 'application/json', 'X-Upload-Content-Length': str(total)})
        return self.session(headers["Location"])

    def chunk(self, path, start, data, total, codes):
        return self.request('PUT', path, data, {
            'Content-Range': f'bytes {start}-{start + len(data) - 1}/{total}'}, codes)

    def create(self, name, data):
        return self.complete(self.begin(name, len(data)), 0, data)

    def complete(self, path, start, tail):
        raw, _ = self.chunk(path, start, tail, start + len(tail), (200, 201))
        return self.revision(json.loads(raw))

    def stage(self, name, prefix, total):
        if len(prefix) % self.quantum:
            raise ValueError("unaligned chunk")
        path = self.begin(uuid4().hex, total, staging=True)
        self.chunk(path, 0, prefix, total, (308,) if self.service == 'drive' else (202,))
        return path

    def finish(self, name, token, prefix, tail):
        path = self.session(self.origin + token)
        self.confirm(path, len(prefix), len(prefix) + len(tail))
        receipt = self.complete(path, len(prefix), tail)
        if self.read(name, receipt, 0) != prefix + tail:
            raise IOError("changed session bytes")
        return self.publish(name, receipt)

    def publish(self, name, receipt):
        ident, _ = json.loads(receipt)
        path = f'/drive/v3/files/{opaque(ident)}?addParents=root&removeParents=staging&fields=id,version'
        raw, _ = self.request('PATCH', path, json.dumps({'name': leaf(name)}).encode(),
                              {'Content-Type': 'application/json'})
        return self.revision(json.loads(raw))

    def confirm(self, path, count, total):
        _, meta = self.request('PUT', path, b'', {'Content-Range': f'bytes */{total}'}, (308,))
        if meta.get('Range') != f'bytes=0-{count-1}':
            raise IOError("changed Drive offset")


class OneDrive(Drive):
    service = 'onedrive'
    quantum = 320 * 1024

    def revision(self, item):
        if not isinstance(item["eTag"], str) or not item["eTag"]:
            raise IOError("missing Graph version")
        return json.dumps([opaque(item["id"]), item["eTag"]])

    def inventory(self):
        page = self.rpc('/v1.0/me/drive/root/children')
        if page.get('@odata.nextLink'):
            raise IOError("partial listing")
        return index(page['value'], 'name', self.revision)

    def read(self, name, rev, start):
        ident, _ = json.loads(rev)
        _, headers = self.request('GET', '/v1.0/me/drive/items/' + opaque(ident) + '/content',
                                  codes=(302,))
        return self.download(self.session(headers['Location']), start)

    def begin(self, name, total, staging=False):
        folder = 'items/staging' if staging else 'root'
        url = '/v1.0/me/drive/' + folder + ':/' + leaf(name) + ':/createUploadSession'
        reply = self.rpc(url, {'item': {'@microsoft.graph.conflictBehavior': 'fail', 'name': name}})
        return self.session(reply['uploadUrl'])

    def publish(self, name, receipt):
        ident, rev = json.loads(receipt)
        meta = {'name': leaf(name), 'parentReference': {'id': 'lab-root'}}
        raw, _ = self.request('PATCH', '/v1.0/me/drive/items/' + opaque(ident),
                              json.dumps(meta).encode(),
                              {'Content-Type': 'application/json', 'If-Match': rev})
        return self.revision(json.loads(raw))

    def confirm(self, path, count, total):
        if self.rpc(path)['nextExpectedRanges'] != [f'{count}-']:
            raise IOError("changed Graph offset")


class Dropbox(API):
    service = 'dropbox'

    def inventory(self):
        page = self.rpc('/2/files/list_folder', {'path': ''})
        if page['has_more']:
            raise IOError("partial listing")
        return index(page['entries'], 'name', lambda row: opaque(row['rev']))

    def content(self, path, args, data):
        return self.request('POST', '/2/files/' + path, data, {
            'Dropbox-API-Arg': json.dumps(args), 'Content-Type': 'application/octet-stream'})[0]

    def read(self, name, rev, start):
        return self.download('/2/files/download', start, {
            'Dropbox-API-Arg': json.dumps({'path': 'rev:' + opaque(rev)})}, 'POST')

    def commit(self, name):
        return dict(path='/' + leaf(name), mode='add', autorename=False, strict_conflict=True)

    def create(self, name, data):
        return opaque(json.loads(self.content('upload', self.commit(name), data))['rev'])

    def stage(self, name, prefix, total):
        result = self.content('upload_session/start', {'close': False}, prefix)
        return json.loads(result)['session_id']

    def finish(self, name, token, prefix, tail):
        cursor = dict(session_id=token, offset=len(prefix))
        commit = self.commit(uuid4().hex)
        commit['path'] = '/staging' + commit['path']
        result = self.content('upload_session/finish', dict(cursor=cursor, commit=commit), tail)
        rev = opaque(json.loads(result)['rev'])
        if self.read(name, rev, 0) != prefix + tail:
            raise IOError("changed session bytes")
        moved = self.rpc('/2/files/move_v2', {'from_path': commit['path'],
                                              'to_path': '/' + leaf(name), 'autorename': False})
        return opaque(moved['metadata']['rev'])


class B2(API):
    service = 'b2'
    base = '/b2api/v3/'

    def inventory(self):
        page = self.rpc(self.base + 'b2_list_file_names', {'bucketId': 'lab'})
        if page['nextFileName'] is not None:
            raise IOError("partial listing")
        return index(page['files'], 'fileName', lambda row: opaque(row['fileId']))

    def read(self, name, rev, start):
        return self.download(self.base + 'b2_download_file_by_id?fileId=' + opaque(rev), start)

    def create(self, name, data):
        target = self.rpc(self.base + 'b2_get_upload_url', {'bucketId': 'lab'})
        raw, _ = self.request('POST', self.session(target['uploadUrl']), data, {
            'Authorization': target['authorizationToken'], 'Content-Type': 'application/octet-stream',
            'X-Bz-File-Name': leaf(name), 'X-Bz-Content-Sha1': hashlib.sha1(data).hexdigest()})
        return opaque(json.loads(raw)['fileId'])


class Azure(LocalHTTP):
    service = 'azure'

    def __init__(self, port, fixture_key):
        from azure.storage.blob import ContainerClient
        from azure.core.pipeline.transport import RequestsTransport
        import requests
        super().__init__(port)
        session = requests.Session()
        session.trust_env = False
        def container(name):
            return ContainerClient(self.origin + '/local038', name, credential=fixture_key,
                                   api_version='2025-11-05', retry_total=0, redirect_max=0,
                                   transport=RequestsTransport(session=session, session_owner=False))

        self.session = session
        self.container = container("lab")
        self.staging = container("staging")

    def inventory(self):
        def revision(item):
            # Azurite lists bare tags, while uploads and If-Match use quotes.
            tag = item.etag
            if isinstance(tag, str) and tag.startswith('"') and tag.endswith('"'):
                tag = tag[1:-1]
            return '"' + opaque(tag) + '"'

        return index(self.container.list_blobs(), 'name', revision)

    def read(self, name, rev, start):
        from azure.core import MatchConditions
        blob = self.container.get_blob_client(leaf(name))
        return blob.download_blob(offset=start, length=LIMIT+1, etag=rev,
                                  match_condition=MatchConditions.IfNotModified).readall()

    def create(self, name, data):
        return self.container.get_blob_client(leaf(name)).upload_blob(data, overwrite=False)["etag"]

    def stage(self, name, prefix, total):
        token = uuid4().hex
        scratch = self.staging.get_blob_client("work-" + token)
        scratch.stage_block(token, prefix, validate_content=True)
        return token

    def finish(self, name, token, prefix, tail):
        from azure.core import MatchConditions
        scratch = self.staging.get_blob_client(leaf("work-" + token))
        _, blocks = scratch.get_block_list('uncommitted')
        if [(b.id, b.size) for b in blocks] != [(token, len(prefix))]:
            raise IOError("changed block list")
        # Uncommitted blocks cannot be read. Materialize only in the private
        # staging namespace, then bind each observation to its exact ETag.
        missing = MatchConditions.IfMissing
        unchanged = MatchConditions.IfNotModified
        rev = scratch.commit_block_list([token], match_condition=missing)['etag']
        if scratch.download_blob(length=LIMIT+1, etag=rev, match_condition=unchanged, offset=0).readall() != prefix:
            raise IOError("changed Azure prefix")
        last = uuid4().hex
        scratch.stage_block(last, tail, validate_content=True)
        rev = scratch.commit_block_list([token, last], etag=rev, match_condition=unchanged)['etag']
        if scratch.download_blob(length=LIMIT+1, etag=rev, match_condition=unchanged, offset=0).readall() != prefix + tail:
            raise IOError("changed Azure staging")
        blob = self.container.get_blob_client(leaf(name))
        receipt = blob.start_copy_from_url(scratch.url, source_etag=rev,
                                           source_match_condition=unchanged,
                                           match_condition=missing)
        if receipt['copy_status'] != 'success':
            raise IOError("unconfirmed copy")
        scratch.delete_blob(etag=rev, match_condition=unchanged)
        return receipt['etag']
