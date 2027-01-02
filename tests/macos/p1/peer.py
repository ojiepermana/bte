"""Strict one-page HTTP peers for the four account-only contracts."""
from uuid import uuid4
import hashlib
import json
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, HTTPServer
from threading import Thread
from urllib.parse import parse_qs, urlsplit


@contextmanager
def peer(kind):
    objects = {}
    sessions = {}
    staged = {}
    work = set()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def reply(self, body=b'', code=200, **headers):
            if not isinstance(body, bytes):
                body = json.dumps(body).encode()
            self.send_response(code)
            for key, value in headers.items():
                self.send_header(key.replace('_', '-'), value)
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def publish(self, name, data):
            if name in objects:
                return self.reply(code=409)
            ident = uuid4().hex
            if name in work or name.startswith('staging/'):
                staged[ident] = (name, data)
                return self.reply(self.row(name, ident))
            objects[name] = (ident, data)
            self.reply(self.row(name, ident))

        def row(self, name, ident):
            return {
                'drive': dict(name=name, id=ident, version='1'),
                'onedrive': dict(name=name, id=ident, eTag='"'+ident+'"'),
                'dropbox': dict(name=name, rev=ident),
                'b2': dict(fileName=name, fileId=ident),
            }[kind.service]

        def move(self, ident, name):
            if name in objects:
                return self.reply(code=409)
            _, data = staged.pop(ident)
            objects[name] = (ident, data)
            row = self.row(name, ident)
            return self.reply({'metadata': row} if kind.service == 'dropbox' else row)

        def download(self, ident):
            if ident in staged:
                return self.reply(staged[ident][1])
            for key, data in objects.values():
                if key == ident:
                    if 'Range' in self.headers:
                        start = int(self.headers['Range'][6:-1])
                        return self.reply(data[start:], 206,
                                          Content_Range=f'bytes {start}-{len(data)-1}/{len(data)}')
                    return self.reply(data)
            self.reply(code=404)

        def do_GET(self):
            self.route('GET')

        def do_POST(self):
            self.route('POST')

        def do_PATCH(self):
            self.route('PATCH')

        def do_PUT(self):
            self.route('PUT')

        def route(self, method):
            data = self.rfile.read(int(self.headers.get('Content-Length', 0)))
            url = urlsplit(self.path)
            path = url.path
            query = parse_qs(url.query)
            rows = [self.row(n, i) for n, (i, _) in objects.items()]
            origin = remote.origin + '/session/'
            if remote.fault == 'duplicate':
                rows *= 2
            if remote.fault == 'revision' and rows:
                rows[0][{'drive':'version', 'onedrive':'eTag', 'dropbox':'rev', 'b2':'fileId'}[kind.service]] = 'changed'
            partial = remote.fault == 'partial'
            if method == 'PATCH':
                ident = path.split('/')[-1]
                item = json.loads(data)
                if (kind.service == 'drive' and path.startswith('/drive/v3/files/')
                        and query['addParents'] == ['root'] and query['removeParents'] == ['staging']):
                    return self.move(ident, item['name'])
                if (kind.service == 'onedrive' and path.startswith('/v1.0/me/drive/items/')
                        and self.headers['If-Match'] == '"' + ident + '"'
                        and item['parentReference'] == {'id': 'lab-root'}):
                    return self.move(ident, item['name'])
                return self.reply(code=400)
            if kind.service == 'b2':
                if path == '/b2api/v3/b2_download_file_by_id' and method == 'GET':
                    return self.download(query['fileId'][0])
                if method == 'POST' and path == '/session/b2':
                    if (self.headers['Authorization'] == 'fixture'
                            and self.headers['X-Bz-Content-Sha1'] == hashlib.sha1(data).hexdigest()):
                        return self.publish(self.headers['X-Bz-File-Name'], data)
                elif method == 'POST' and json.loads(data) == {'bucketId': 'lab'}:
                    if path == '/b2api/v3/b2_list_file_names':
                        return self.reply(dict(files=rows, nextFileName='more' if partial else None))
                    if path == '/b2api/v3/b2_get_upload_url':
                        return self.reply(dict(uploadUrl=origin+'b2', authorizationToken='fixture'))
            if kind.service == 'dropbox' and method == 'POST':
                if path == '/2/files/move_v2':
                    meta = json.loads(data)
                    for ident, (source, _) in staged.items():
                        if meta['from_path'] == '/' + source and not meta['autorename']:
                            return self.move(ident, meta['to_path'][1:])
                    return self.reply(code=409)
                if path == '/2/files/list_folder' and json.loads(data) == {'path': ''}:
                    return self.reply(dict(entries=rows, has_more=partial))
                args = json.loads(self.headers['Dropbox-API-Arg'])
                if path == '/2/files/download':
                    return self.download(args['path'].removeprefix('rev:'))
                if path == '/2/files/upload_session/start':
                    token = uuid4().hex
                    sessions[token] = data
                    return self.reply(dict(session_id=token))
                if path == '/2/files/upload_session/finish':
                    token = args['cursor']['session_id']
                    if token not in sessions or args['cursor']['offset'] != len(sessions[token]):
                        return self.reply(code=409)
                    args = args['commit']
                    data = sessions.pop(token) + data
                elif path != '/2/files/upload':
                    return self.reply(code=400)
                if args['mode'] == 'add' and args['strict_conflict'] and not args['autorename']:
                    return self.publish(args['path'][1:], data)
            if kind.service == 'drive':
                if method == 'GET' and path == '/drive/v3/files' and query['q'] == ["'root' in parents and trashed=false"]:
                    return self.reply(dict(files=rows, nextPageToken='next' if partial else None,
                                                incompleteSearch=remote.fault == 'incomplete'))
                if method == 'GET' and path.startswith('/drive/v3/files/') and query.get('alt') == ['media']:
                    return self.download(path.split('/')[-1])
                if method == 'POST' and path == '/upload/drive/v3/files' and query['uploadType'] == ['resumable']:
                    meta = json.loads(data)
                    if meta['parents'] == ['staging']:
                        work.add(meta['name'])
                    if meta['parents'] in (['root'], ['staging']):
                        sessions[meta['name']] = b''
                        return self.reply(Location=origin + meta['name'])
            if kind.service == 'onedrive':
                if method == 'GET' and path == '/v1.0/me/drive/root/children':
                    return self.reply({'value': rows, '@odata.nextLink': 'more' if partial else None})
                if method == 'GET' and path.startswith('/v1.0/me/drive/items/') and path.endswith('/content'):
                    return self.reply(code=302, Location=origin+'read-'+path.split('/')[-2])
                if method == 'GET' and path.startswith('/session/read-'):
                    return self.download(path.split('-')[-1])
                if method == 'POST' and path.endswith(':/createUploadSession'):
                    item = json.loads(data)['item']
                    name = item['name']
                    if path == f'/v1.0/me/drive/items/staging:/{name}:/createUploadSession':
                        work.add(name)
                    if ((name in work or path == f'/v1.0/me/drive/root:/{name}:/createUploadSession')
                            and item['@microsoft.graph.conflictBehavior'] == 'fail'):
                        sessions[name] = b''
                        return self.reply(dict(uploadUrl=origin+name))
            if path.startswith('/session/') and kind.service in ('drive', 'onedrive'):
                name = path.split('/')[-1]
                count = len(sessions[name])
                if method == 'GET' and kind.service == 'onedrive':
                    return self.reply(dict(nextExpectedRanges=[f'{count}-']))
                if method == 'PUT':
                    header = self.headers['Content-Range']
                    if not data and header.startswith('bytes */') and kind.service == 'drive':
                        return self.reply(code=308, Range=f'bytes=0-{count-1}')
                    total = int(header.split('/')[-1])
                    if header != f'bytes {count}-{count+len(data)-1}/{total}':
                        return self.reply(code=409)
                    sessions[name] += data
                    if len(sessions[name]) == total:
                        return self.publish(name, sessions.pop(name))
                    if kind.service == 'drive':
                        return self.reply(code=308, Range=f'bytes=0-{len(data)-1}')
                    return self.reply(dict(nextExpectedRanges=[f'{len(data)}-']), 202)
            self.reply(code=400)

    with HTTPServer(('127.0.0.1', 0), Handler) as server:
        remote = kind(server.server_port)
        def corrupt():
            key, = sessions
            sessions[key] = b'x' * len(sessions[key])

        remote.corrupt = corrupt
        remote.fault = None
        thread = Thread(target=server.serve_forever, args=(0.05,))
        thread.start()
        try:
            yield remote
        finally:
            server.shutdown()
            thread.join()
