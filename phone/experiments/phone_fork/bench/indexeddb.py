"""Loopback IndexedDB upgrade trial in an isolated, disposable profile.

Open /hold1, /hold2, /hold3, /owner, /blocker, /front in order, waiting for
each ready event. Run one trial at a time. Keep /front visible and wait for
both change events, blocked, and a scan with no eligible candidate.

In /front only, call window.releaseOwner(1) and wait for owner closed1.
Keep the second connection open in the control trial. In the release trial,
call window.releaseOwner(2) and require both owner closed2 and blocker
upgraded. A true return only confirms dispatch. Reject any error event.
Check the browser's own scan results and the original owner on activation.
"""
from base64 import b64encode
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import re
import secrets
import threading


PORT = 18790
HOST = f'127.0.0.1:{PORT}'
PAGES = {'hold1', 'hold2', 'hold3', 'owner', 'blocker', 'front'}
COMMON = {'ready', 'hidden', 'shown', 'error'}
SPECIAL = {'owner': {'change1', 'change2', 'closed1', 'closed2'},
           'blocker': {'blocked', 'upgraded'}}
REPORT = re.compile(r'/event/([a-z0-9]+)/([a-z0-9]+)/([01])/([01])/([0-9]{1,8})')
HTML = Path(__file__).with_suffix('.html').read_bytes()
LOCK = threading.Lock()


def event(*fields):
    with LOCK:
        print(*fields, flush=True)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, body=b''):
        self.send_response(code)
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        if body:
            # HTML parsing normalizes CRLF and lone CR before checking the CSP hash.
            body = body.replace(b'\r\n', b'\n').replace(b'\r', b'\n')
            script = body.split(b'<script>')[1].split(b'</script>')[0]
            digest = b64encode(sha256(script).digest()).decode('ascii')
            self.send_header('Content-Security-Policy',
                             "default-src 'none'; connect-src 'self'; img-src data:; "
                             "frame-ancestors 'none'; base-uri 'none'; "
                             f"script-src 'sha256-{digest}'")
        if code != 204:
            self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def valid_request(self):
        post = self.command == 'POST'
        origins = self.headers.get_all('Origin', [])
        lengths = self.headers.get_all('Content-Length', [])
        return (self.requestline.split()[1] == self.path and not self.headers.defects and
                self.headers.get_all('Host', []) == [HOST] and
                (origins == ['http://' + HOST] or (not post and not origins)) and
                self.headers.get_all('Sec-Fetch-Site', []) in ([], ['none'], ['same-origin']) and
                (lengths == ['0'] or (not post and not lengths)) and
                'Transfer-Encoding' not in self.headers)

    def do_GET(self):
        page = self.path[1:]
        if not self.valid_request() or not self.path.startswith('/') or page not in PAGES:
            return self.reply(404)
        # A fresh owner gives the following blocker/front a unique database
        # and channel. Never enumerate or delete existing databases.
        with LOCK:
            if page == 'owner' or not hasattr(self.server, 'trial_id'):
                self.server.trial_id = secrets.token_hex(16).encode('ascii')
            body = HTML.replace(b'__RUN__', self.server.trial_id)
        event('get', page)
        self.reply(200, body)

    def do_POST(self):
        if not self.valid_request():
            return self.reply(403)
        match = REPORT.fullmatch(self.path)
        if not match:
            return self.reply(404)
        page, stage, discarded, visible, stamp = match.groups()
        if (page not in PAGES or
                (stage not in COMMON and stage not in SPECIAL.get(page, ())) or
                (stage == 'hidden' and visible != '0') or
                (stage == 'shown' and visible != '1') or int(stamp) >= 86400000):
            return self.reply(404)
        event(page, stage, discarded, visible, stamp)
        self.reply(204)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
