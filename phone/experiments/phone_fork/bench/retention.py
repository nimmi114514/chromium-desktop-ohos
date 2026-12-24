"""Loopback-only manual three-tab memory test. Stores only fixture events."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import re
import secrets
import time

PORT = 18784
HOST = f'127.0.0.1:{PORT}'
PAGE = Path(__file__).with_suffix('.html').read_bytes()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, body=b''):
        self.send_response(status)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; "
                         "img-src data:; connect-src 'self'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.headers.get('Host') != HOST:
            return self.reply(404)
        match = re.fullmatch(r'/hold/([a-f0-9]{32})/([123])', self.path)
        if self.path == '/hold':
            group, index = secrets.token_hex(16), 0
            self.server.group = group
        elif match and match[1] == self.server.group:
            group, index = match[1], int(match[2])
        else:
            return self.reply(404)
        config = json.dumps(dict(group=group, index=index, mib=48 if index else 0))
        self.reply(200, PAGE.replace(b'__RETENTION_CONFIG__', config.encode()))

    def do_POST(self):
        match = re.fullmatch(r'/status/([a-f0-9]{32})/([0-3])/(ready|hidden|finished)', self.path)
        if (self.headers.get('Host') != HOST or self.headers.get('Origin') != 'http://' + HOST or
                not match or match[1] != self.server.group):
            return self.reply(403)
        print(time.monotonic_ns(), match[2], match[3], flush=True)
        self.reply(204)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        server.group = None
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
