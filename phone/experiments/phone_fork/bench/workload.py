"""Loopback-only /js and /scroll workloads. One foreground run at a time.

Each run prints a JSON ready event and a done or invalid summary. Start PSS
sampling at ready. No logs or page data are kept. Use ?i=2 for a fresh run.
"""
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import re
import secrets
import threading

from retention import Handler as LocalHandler


PORT = 18787
HOST = f'127.0.0.1:{PORT}'
PAGE = Path(__file__).with_suffix('.html').read_bytes()
METRICS = 'width height dpr elapsed_ms frames p50_ms p95_ms p99_ms max_ms over25 over50'.split()
EXTRA = {'js': 'batches alloc_ms batch_p95_ms batch_max_ms checksum'.split(),
         'scroll': ['updates', 'peak_px']}


def validate(mode, result):
    if result in ({'phase': 'ready'}, {'phase': 'invalid'}):
        return
    if (not isinstance(result, dict) or result.get('phase') != 'done' or
            result.keys() != set(METRICS + EXTRA[mode] + ['phase'])):
        raise ValueError()
    for field in METRICS + EXTRA[mode]:
        value = result[field]
        if type(value) not in (int, float) or not 0 <= value <= 2**32:
            raise ValueError()
    if not (0 < result['p50_ms'] <= result['p95_ms'] <= result['p99_ms'] <= result['max_ms']
            <= result['elapsed_ms'] and result['over50'] <= result['over25'] <= result['frames']):
        raise ValueError()
    if mode == 'js':
        if (result['batches'] != 400 or result['checksum'] != 398364 or
                result['elapsed_ms'] < 16000):
            raise ValueError()
    elif result['peak_px'] < 17000 or result['elapsed_ms'] < 12000 or result['updates'] < 1:
        raise ValueError()


class Handler(LocalHandler):
    def do_GET(self):
        match = re.fullmatch(r'/(js|scroll)(?:\?i=[0-9]{1,8})?', self.path)
        if not match or self.headers.get('Host') != HOST:
            return self.reply(404)
        key = secrets.token_hex(16)
        with self.server.lock:
            self.server.run = (key, match[1], False)
        self.reply(200, PAGE.replace(b'__KEY__', key.encode()))

    def do_POST(self):
        if self.headers.get('Host') != HOST or self.headers.get('Origin') != 'http://' + HOST:
            return self.reply(403)
        size = self.headers.get('Content-Length', '')
        if not re.fullmatch(r'[0-9]{1,3}', size):
            return self.reply(400)
        try:
            result = json.loads(self.rfile.read(int(size)))
            with self.server.lock:
                key, mode, ready = self.server.run
                if not key or self.path != '/save/' + key:
                    return self.reply(403)
                validate(mode, result)
                if (ready and result['phase'] == 'ready') or (not ready and result['phase'] == 'done'):
                    return self.reply(409)
                self.server.run = (key, mode, True) if result['phase'] == 'ready' else (None, None, False)
                print(json.dumps(dict(mode=mode, **result)), flush=True)
        except (ValueError, TypeError, RecursionError):
            return self.reply(400)
        self.reply(204)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        server.lock = threading.Lock()
        server.run = (None, None, False)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
