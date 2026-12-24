"""Measure rAF stalls caused by a local cross-site iframe. Loopback only."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import secrets

home = Path(__file__).resolve().parent
page = (home / 'isolation.html').read_bytes()
port = 18783
parent = f'127.0.0.1:{port}'
child = f'localhost:{port}'


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, data=b''):
        self.send_response(code)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; "
                         f"frame-src http://{child}; frame-ancestors http://{parent}; connect-src 'self'")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        request = (self.headers.get('Host'), self.path)
        if request == (parent, '/isolation'):
            self.server.key = secrets.token_hex(16)
            self.reply(200, page.replace(b'__KEY__', self.server.key.encode()))
            print('OUTER', flush=True)
        elif request == (child, '/worker'):
            self.reply(200, page)
            print('INNER', flush=True)
        else:
            self.reply(404)

    def do_POST(self):
        if (self.headers.get('Origin') != 'http://' + parent or
                self.headers.get('Host') != parent or not self.server.key or
                self.path != '/save/' + self.server.key):
            return self.reply(403)
        try:
            size = int(self.headers['Content-Length'])
            if not 0 < size < 64000:
                raise ValueError()
            data = json.loads(self.rfile.read(size))
            if data['invalid'] is not False or len(data['rows']) != 3:
                raise ValueError()
            for row in data['rows']:
                if not 3850 <= row['elapsed'] <= 6500 or not 1 < len(row['frames']) < 1500:
                    raise ValueError()
                if not all(0 < t < 6500 for t in row['frames']):
                    raise ValueError()
                if abs(sum(row['frames']) - row['elapsed']) > 250:
                    raise ValueError()
        except (KeyError, ValueError, TypeError, RecursionError, OverflowError):
            return self.reply(400)
        self.server.key = None
        for row in data['rows']:
            frames = row['frames']
            print('frames', len(frames), 'over50', sum(t > 50 for t in frames),
                  'max_ms', round(max(frames), 1), 'elapsed_ms', round(row['elapsed']), flush=True)
        self.reply(200)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', port), Handler) as server:
        server.key = None
        server.serve_forever()
