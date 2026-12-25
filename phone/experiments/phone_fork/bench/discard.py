"""Loopback fixtures for background tab eligibility and activation.

Open /plain, /form, the empty POST from /form, /hold1, /hold2 and /front.
Extra background pages /hold3 through /hold5 can be opened before /front.
Only fixture identities, methods, discard and visibility flags are printed.
"""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import re
import threading


PORT = 18788
HOST = f'127.0.0.1:{PORT}'
GET_PAGE = r'plain|form|hold[1-5]|front'
EVENT_LOCK = threading.Lock()
FORM = """
<label>未提交的测试输入 <input id="note" autocomplete="off"></label>
<form method="post" action="/post" target="_blank" rel="noopener">
  <button>打开空 POST 测试页</button>
</form>
"""
PAGE = """<!doctype html>
<html lang="zh-CN">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Local discard __NAME__</title>
<link rel="icon" href="data:,">
<style>
body {margin:1em; font:18px sans-serif; background:#eef2f5; color:#16324b}
h1 {font-size:24px}
input,button {font:inherit; display:block; padding:.5em; margin:1em 0}
</style>
<h1>Local discard __NAME__</h1>
__FORM__
<p></p>
<script>
'use strict';
if (location.pathname === '/plain') {
  window.payload = new Uint8Array(48 * 1024 * 1024);
  for (let i = 0; i < window.payload.length; i += 4096) window.payload[i] = 1;
}
function report(stage) {
  const discarded = document.wasDiscarded === undefined ? -1 : Number(document.wasDiscarded);
  const visible = Number(document.visibilityState === 'visible');
  document.querySelector('p').textContent = 'discarded=' + discarded + ' visible=' + visible;
  fetch('/status/__NAME__/' + stage + '/' + discarded + '/' + visible,
        {method:'POST', keepalive:true});
}
window.addEventListener('load', () => {
  report('ready');
  document.addEventListener('visibilitychange', () => report('visibility'));
});
</script>
</html>
"""


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, body=b''):
        self.send_response(code)
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; "
                         "img-src data:; connect-src 'self'; form-action 'self'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(body)

    def page(self, name):
        body = PAGE.replace('__NAME__', name).replace('__FORM__', FORM if name == 'form' else '')
        with EVENT_LOCK:
            print(self.command, name, flush=True)
        self.reply(200, body.encode())

    def do_GET(self):
        match = re.fullmatch(f'/({GET_PAGE})', self.path)
        if (self.headers.get('Host') != HOST or not match or
                self.headers.get('Origin') not in (None, 'http://' + HOST) or
                self.headers.get('Sec-Fetch-Site') not in (None, 'none', 'same-origin')):
            return self.reply(404)
        self.page(match[1])

    def do_POST(self):
        if (self.headers.get('Host') != HOST or self.headers.get('Origin') != 'http://' + HOST or
                self.headers.get('Content-Length') != '0' or self.headers.get('Transfer-Encoding')):
            return self.reply(403)
        if self.path == '/post':
            return self.page('post')
        match = re.fullmatch(f'/status/({GET_PAGE}|post)/(ready|visibility)/(-1|0|1)/([01])', self.path)
        if not match:
            return self.reply(404)
        with EVENT_LOCK:
            print(match[2], match[1], 'discarded=' + match[3], 'visible=' + match[4], flush=True)
        self.reply(204)


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
