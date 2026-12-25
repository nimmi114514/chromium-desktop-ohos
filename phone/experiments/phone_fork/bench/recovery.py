"""Loopback pages for manual renderer recovery checks in a test profile."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = 18786
FORM = f'127.0.0.1:{PORT}'
TARGET = f'localhost:{PORT}'
HTML = """<!doctype html>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Fork test {name}</title>
<link rel="icon" href="data:,">
<style>body {{font:20px sans-serif;padding:1em}} input,button {{font:inherit}}</style>
<h1>Fork test {name}</h1>
{body}
"""
CONTROL = f"""
<label>未提交的测试输入 <input autocomplete="off"></label>
<p><a href="http://{TARGET}/page" target="_blank" rel="noopener">打开 GET 测试页</a></p>
<form action="http://{TARGET}/page" target="_blank" method="post" rel="noopener">
<button>打开 POST 测试页</button>
</form>
"""


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def page(self, name, body):
        text = HTML.format(name=name, body=body).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(text)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; style-src 'unsafe-inline'; img-src data:; "
                         f"frame-ancestors 'none'; form-action http://{TARGET}")
        self.end_headers()
        self.wfile.write(text)
        print(name, flush=True)

    def do_GET(self):
        if self.headers.get('Host') == FORM and self.path == '/control':
            return self.page('Control', CONTROL)
        if self.headers.get('Host') == TARGET and self.path == '/page':
            return self.page('GET', '后台进程退出后，切回此页时应重新加载。')
        self.send_error(404)

    def do_POST(self):
        if (self.headers.get('Host') != TARGET or self.path != '/page' or
                self.headers.get('Origin') != f'http://{FORM}' or
                self.headers.get('Content-Length') != '0' or
                self.headers.get('Transfer-Encoding')):
            return self.send_error(403)
        self.page('POST', '后台进程退出后，切回此页时不应自动重发。')


if __name__ == '__main__':
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
