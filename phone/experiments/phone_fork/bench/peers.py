"""Local foreground versus same-site background tab scheduling test."""
from http.server import ThreadingHTTPServer
from pathlib import Path
import re
import secrets

from retention import Handler as LocalHandler


PORT = 18785
HOST = f'127.0.0.1:{PORT}'
PAGE = Path(__file__).with_suffix('.html').read_bytes()


class Handler(LocalHandler):
    def do_GET(self):
        if self.headers.get('Host') != HOST:
            return self.reply(404)
        if self.path == '/peers':
            self.server.token = secrets.token_hex(16)
        elif not self.server.token or self.path != '/run/' + self.server.token:
            return self.reply(404)
        self.reply(200, PAGE.replace(b'__TOKEN__', self.server.token.encode()))

    def do_POST(self):
        if (self.headers.get('Host') != HOST or self.headers.get('Origin') != 'http://' + HOST or
                not self.server.token or self.path != '/save/' + self.server.token):
            return self.reply(403)
        size = self.headers.get('Content-Length', '')
        if not re.fullmatch(r'[0-9]{1,3}', size):
            return self.reply(400)
        data = self.rfile.read(int(size))
        if not re.fullmatch(rb'[0-9]{1,4}(,[0-9]{1,4}){7}', data):
            return self.reply(400)
        gaps = [int(x) for x in data.split(b',')]
        if not all(0 < x < 1000 for x in gaps):
            return self.reply(400)
        self.server.token = None
        print('max_gaps_ms', *gaps, 'over50', sum(x > 50 for x in gaps), flush=True)
        self.reply(204)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        server.token = None
        server.serve_forever()
