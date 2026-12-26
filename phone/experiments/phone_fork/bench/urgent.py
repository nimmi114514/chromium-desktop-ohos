"""Loopback pages for testing urgent tab discards in an isolated phone profile.

Open /form, submit its empty form to /post, then open /plain and /front.
Check window.marker locally before and after the pressure trial. The server
never receives the marker or input. Missing requests alone cannot prove that
the POST document survived.
"""
from base64 import b64encode
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import re
import threading


PORT = 18789
HOST = f'127.0.0.1:{PORT}'
GET_PAGES = {'/form', '/plain', '/front'}
STATUS = re.compile(r'/status/(form|post|plain|front)/(ready|visibility)/(-1|0|1)/([01])')
EVENT_LOCK = threading.Lock()

# Keep the note outside the form and give neither form control a name.
FORM = """
<label>未提交的测试输入 <input id="note" autocomplete="off"></label>
<form method="post" action="/post" target="_blank" rel="noopener">
  <button type="submit">打开空 POST 测试页</button>
</form>
"""
STYLE = """
body {margin:1em; font:18px sans-serif; background:#eef2f5; color:#16324b}
h1 {font-size:24px}
input,button {font:inherit; display:block; padding:.5em; margin:1em 0}
"""
SCRIPT = """
'use strict';
const page = location.pathname.slice(1);
window.marker = Math.floor(Math.random() * 0x7fffffff) + 1;
if (page === 'plain') {
  window.payload = new Uint8Array(48 * 1024 * 1024);
  for (let i = 0; i < window.payload.length; i += 4096) window.payload[i] = 1;
}
function report(stage) {
  const discarded = document.wasDiscarded === undefined ? -1 : Number(document.wasDiscarded);
  const visible = Number(document.visibilityState === 'visible');
  document.querySelector('p').textContent = 'discarded=' + discarded + ' visible=' + visible;
  fetch('/status/' + page + '/' + stage + '/' + discarded + '/' + visible,
        {method:'POST', keepalive:true, credentials:'omit'});
  if (page === 'front' && visible && navigator.wakeLock &&
      (!window.testWakeLock || window.testWakeLock.released)) {
    navigator.wakeLock.request('screen').then(lock => {
      window.testWakeLock = lock;
    }).catch(() => {});
  }
}
window.addEventListener('load', () => {
  report('ready');
  document.addEventListener('visibilitychange', () => report('visibility'));
});
"""


def csp_hash(source):
    return "'sha256-" + b64encode(sha256(source.encode()).digest()).decode() + "'"


CSP = ("default-src 'none'; base-uri 'none'; frame-ancestors 'none'; "
       "connect-src 'self'; form-action 'self'; img-src data:; "
       f"style-src {csp_hash(STYLE)}; script-src {csp_hash(SCRIPT)}")


def event(*fields):
    with EVENT_LOCK:
        print(*fields, flush=True)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, body=b''):
        self.send_response(code)
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Security-Policy', CSP)
        if code != 204:
            self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def valid_request(self):
        post = self.command == 'POST'
        origins = self.headers.get_all('Origin', [])
        lengths = self.headers.get_all('Content-Length', [])
        # BaseHTTPRequestHandler normalizes leading double slashes.
        return (self.requestline.split()[1] == self.path and
                self.headers.get_all('Host', []) == [HOST] and
                (origins == ['http://' + HOST] or (not post and not origins)) and
                self.headers.get_all('Sec-Fetch-Site', []) in ([], ['none'], ['same-origin']) and
                (lengths == ['0'] or (not post and not lengths)) and
                'Transfer-Encoding' not in self.headers)

    def page(self):
        name = self.path[1:]
        body = f"""<!doctype html>
<html lang="zh-CN">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Local urgent {name}</title>
<link rel="icon" href="data:,">
<style>{STYLE}</style>
<h1>Local urgent {name}</h1>
{FORM if name == 'form' else ''}
<p></p>
<script>{SCRIPT}</script>
</html>
"""
        event(self.command, name)
        self.reply(200, body.encode())

    def do_GET(self):
        if not self.valid_request() or self.path not in GET_PAGES:
            return self.reply(404)
        self.page()

    def do_POST(self):
        if not self.valid_request():
            return self.reply(403)
        if self.path == '/post':
            return self.page()
        match = STATUS.fullmatch(self.path)
        if not match:
            return self.reply(404)
        event(match[2], match[1], 'discarded=' + match[3], 'visible=' + match[4])
        self.reply(204)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
