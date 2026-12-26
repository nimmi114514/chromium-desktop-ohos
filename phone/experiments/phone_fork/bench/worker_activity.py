"""Serve a bounded loopback Worker activity experiment. See worker_activity.md."""

import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import secrets
from threading import Lock
from time import sleep


PORT = 18795
TASK_SECONDS = 12
KINDS = ('dedicated', 'shared', 'service')
ROOT = Path(__file__).parent


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def allows_request(self):
        host = f'127.0.0.1:{self.server.server_port}'
        expected_origin = f'http://{host}'
        origins = self.headers.get_all('Origin', [])
        expected_lengths = ['0'] if self.command == 'POST' else []
        return (self.client_address[0] == '127.0.0.1' and
                self.requestline.split()[1] == self.path and not self.headers.defects and
                self.headers.get_all('Host', []) == [host] and
                (origins == [expected_origin] or (self.command == 'GET' and not origins)) and
                self.headers.get_all('Sec-Fetch-Site', []) in ([], ['none'], ['same-origin']) and
                self.headers.get_all('Content-Length', []) == expected_lengths and
                'Transfer-Encoding' not in self.headers)

    def reply(self, status, body=b'', mime='text/plain', directives=''):
        self.send_response(status)
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Type', mime + '; charset=utf-8')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Referrer-Policy', 'no-referrer')
        self.send_header('Cross-Origin-Resource-Policy', 'same-origin')
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; base-uri 'none'; frame-ancestors 'none'" + directives)
        if status != 204:
            self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        if body:
            try:
                self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError):
                pass

    def do_GET(self):
        if not self.allows_request():
            return self.reply(403)
        path = self.path.removeprefix(self.server.scope)
        if path in ('owner/', 'front/'):
            self.server.event('get', path.rstrip('/'))
            return self.reply(200, self.server.page, 'text/html',
                              "; script-src 'self'; worker-src 'self'; connect-src 'self'")
        if path == 'activity.js':
            return self.reply(200, self.server.page_script, 'text/javascript')
        if path in self.server.worker_paths:
            return self.reply(200, self.server.worker_script, 'text/javascript', "; connect-src 'self'")
        self.reply(404)

    def do_POST(self):
        if not self.allows_request():
            return self.reply(403)
        path = self.path.removeprefix(self.server.scope)
        if path in ('owner/loaded/0', 'owner/loaded/1'):
            self.server.event('owner', 'wasDiscarded', path.rsplit('/', 1)[1])
            return self.reply(204)
        kind = path.removeprefix('task/')
        if path != f'task/{kind}' or kind not in KINDS:
            return self.reply(404)
        with self.server.task_lock:
            if kind in self.server.pending:
                return self.reply(409)
            self.server.pending.add(kind)
        try:
            self.server.event('task', 'started', kind)
            sleep(TASK_SECONDS)
            self.server.event('task', 'response', kind)
            self.reply(204)
        finally:
            with self.server.task_lock:
                self.server.pending.remove(kind)


class TrialServer(ThreadingHTTPServer):
    def __init__(self, port):
        self.scope = f'/worker-activity/{secrets.token_hex(16)}/'
        self.page = (ROOT / 'worker_activity.html').read_bytes()
        self.page_script = (ROOT / 'worker_activity.page.js').read_bytes()
        self.worker_script = (ROOT / 'worker_activity.worker.js').read_bytes()
        self.worker_paths = {f'owner/{kind}.js' for kind in KINDS}
        self.pending = set()
        self.task_lock = Lock()
        self.log_lock = Lock()
        super().__init__(('127.0.0.1', port), Handler)

    def event(self, *fields):
        with self.log_lock:
            print(*fields, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=PORT)
    args = parser.parse_args()
    if not 0 <= args.port <= 65535:
        parser.error('--port must be between 0 and 65535')
    with TrialServer(args.port) as server:
        base_url = f'http://127.0.0.1:{server.server_port}{server.scope}'
        print('Owner', base_url + 'owner/#dedicated', flush=True)
        print('Observer', base_url + 'front/#dedicated', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
