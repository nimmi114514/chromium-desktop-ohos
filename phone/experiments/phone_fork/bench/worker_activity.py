"""Serve a bounded loopback Worker activity experiment. See worker_activity.md."""

import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import secrets
from threading import Lock
from time import sleep


PORT = 18795
TASK_SECONDS = 12
MAX_TASK_SECONDS = 80
FORWARDED = ('forward', 'forwardshared', 'forwardpair')
KINDS = ('dedicated', 'shared', 'service', 'after', *FORWARDED)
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
        if path in ('owner/', 'owner/peer', 'front/'):
            self.server.event('get', 'peer' if path == 'owner/peer' else path.rstrip('/'))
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
        if path == 'owner/accepted/after':
            self.server.event('owner', 'accepted', 'after', '202')
            return self.reply(204)
        relay = self.headers.get_all('X-Worker-Relay', []) == ['1']
        outcome = path.removeprefix('service/after/')
        if path == f'service/after/{outcome}' and outcome in ('empty', 'present', 'unknown', 'failed'):
            if not relay:
                return self.reply(403)
            if outcome == 'failed':
                self.server.event('service', 'failed', 'after')
            else:
                self.server.event('service', 'received', 'after', outcome)
            return self.reply(204)
        for prefix, client in (('owner/', 'owner'), ('owner/peer/', 'peer')):
            if not path.startswith(prefix):
                continue
            route = path.removeprefix(prefix)
            if route in ('loaded/0', 'loaded/1'):
                self.server.event(client, 'wasDiscarded', route[-1])
                return self.reply(204)
            if route == 'connected/forwardpair':
                self.server.event(client, 'connected', 'forwardpair')
                return self.reply(204)
            receipt = route.removeprefix('received/')
            if (route == f'received/{receipt}' and receipt in FORWARDED and
                    (client == 'owner' or receipt == 'forwardpair')):
                self.server.event(client, 'received', receipt)
                return self.reply(204)
        kind = path.removeprefix('task/')
        if path != f'task/{kind}' or kind not in KINDS:
            return self.reply(404)
        # A direct fetch from the originating worker must never pass a relay trial.
        if (kind in FORWARDED or kind == 'after') and not relay:
            self.server.event('task', 'rejected', kind)
            return self.reply(403)
        with self.server.task_lock:
            if kind in self.server.pending:
                return self.reply(409)
            self.server.pending.add(kind)
        try:
            self.server.event('task', 'started', kind)
            sleep(self.server.task_seconds)
            self.server.event('task', 'response', kind)
            self.reply(204)
        finally:
            with self.server.task_lock:
                self.server.pending.remove(kind)


class TrialServer(ThreadingHTTPServer):
    def __init__(self, port, *, task_seconds=None):
        if task_seconds is None:
            task_seconds = TASK_SECONDS
        if type(task_seconds) is not int or not 1 <= task_seconds <= MAX_TASK_SECONDS:
            raise ValueError(f'task duration must be 1 to {MAX_TASK_SECONDS} seconds')
        self.task_seconds = task_seconds
        self.scope = f'/worker-activity/{secrets.token_hex(16)}/'
        self.page = (ROOT / 'worker_activity.html').read_bytes().replace(
            b'{{TASK_SECONDS}}', str(task_seconds).encode('ascii'))
        self.page_script = (ROOT / 'worker_activity.page.js').read_bytes()
        self.worker_script = (ROOT / 'worker_activity.worker.js').read_bytes()
        self.worker_paths = {f'owner/{kind}.js' for kind in KINDS}
        self.worker_paths.update(('owner/relay.js', 'owner/relayshared.js',
                                  'owner/relaypair.js', 'owner/relayafter.js'))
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
    parser.add_argument('--task-seconds', type=int, default=TASK_SECONDS,
                        help='Delay the loopback POST response (default %(default)s seconds)')
    args = parser.parse_args()
    if not 0 <= args.port <= 65535:
        parser.error('--port must be between 0 and 65535')
    if not 1 <= args.task_seconds <= MAX_TASK_SECONDS:
        parser.error(f'--task-seconds must be between 1 and {MAX_TASK_SECONDS}')
    with TrialServer(args.port, task_seconds=args.task_seconds) as server:
        base_url = f'http://127.0.0.1:{server.server_port}{server.scope}'
        print('Owner', base_url + 'owner/#dedicated', flush=True)
        print('Observer', base_url + 'front/#dedicated', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
