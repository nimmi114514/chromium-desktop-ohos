"""Loopback DedicatedWorker lock experiment. See worker-locks.md for the protocol."""
import argparse
from base64 import b64encode
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import re
import secrets
import threading


PORT = 18791
PAGES = {'hold1', 'hold2', 'hold3', 'hold4', 'owner', 'front'}
COMMON = {'ready', 'hidden', 'shown', 'error'}
REPORT = re.compile(r'/event/([a-z0-9]+)/([a-z]+)/([01])/([01])/([0-9]{1,8})')
LOCK = threading.Lock()

WORKER = b"""'use strict';
self.onmessage = event => {
  self.onmessage = null;
  const {trial, idle} = event.data;
  const channel = new BroadcastChannel('worker-test-' + trial);
  const name = 'dedicated-test-' + trial;
  let releasing = 0;
  function listen(release) {
    channel.onmessage = ({data}) => {
      if (!data || !Number.isSafeInteger(data.id) || data.id <= 0 || releasing) return;
      if (data.op === 'probe') {
        channel.postMessage({id:data.id, reply:release ? 'held' : 'idle'});
      } else if (data.op === 'release' && release) {
        releasing = data.id;
        release();
      }
    };
    self.postMessage(release ? 'acquired' : 'idle');
  }
  if (idle) return listen();
  navigator.locks.request(name, {mode:'exclusive'}, lock => {
    if (!lock || lock.name !== name || lock.mode !== 'exclusive') throw new Error();
    // Only an unresolved lock callback can reply "held".
    return new Promise(listen);
  }).then(() => {
    // The promise returned by request() settles after the lock is released.
    if (!releasing) throw new Error();
    channel.postMessage({id:releasing, reply:'released'});
    channel.close();
  }).catch(() => self.postMessage('error'));
};
"""

HTML = b"""<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Local worker test</title>
<link rel="icon" href="data:,">
<h1>Dedicated worker test</h1>
<p>Starting</p>
<script>
'use strict';
const page = location.pathname.slice(1);
const trial = '__TRIAL__';
const idle = __IDLE__;
const discarded = document.wasDiscarded === true;
document.title = 'Local worker ' + page;
function report(stage) {
  const ms = Math.round(performance.timeOrigin + performance.now()) % 86400000;
  const fields = [page, stage, Number(discarded), Number(!document.hidden), ms];
  document.querySelector('p').textContent = fields.join(' ');
  fetch('/event/' + fields.join('/'), {method:'POST', keepalive:true, credentials:'omit'});
}
function fail() {
  if (page === 'front') window.workerReply = 'error';
  report('error');
}
document.addEventListener('visibilitychange', () => report(document.hidden ? 'hidden' : 'shown'));

function owner() {
  const worker = window.testWorker = new Worker('/worker.js', {type:'module', credentials:'omit'});
  let ready = false;
  worker.onerror = worker.onmessageerror = fail;
  worker.onmessage = ({data}) => {
    if (data !== (idle ? 'idle' : 'acquired') || ready) return fail();
    ready = true;
    report('ready');
  };
  worker.postMessage({trial, idle});
}

async function front() {
  const channel = new BroadcastChannel('worker-test-' + trial);
  let id = 0;
  let pending = null;
  let timer;
  window.workerReply = idle ? 'unprobed' : 'idle';
  function complete(stage) {
    clearTimeout(timer);
    pending = null;
    window.workerReply = stage;
    report(stage);
  }
  function dispatch(op) {
    if (document.hidden || pending || window.workerReply === 'released' ||
        window.workerReply === 'error' || !window.testWakeLock ||
        window.testWakeLock.released) return false;
    pending = {id:++id, op};
    window.workerReply = 'pending';
    timer = setTimeout(() => complete('timeout'), 4000);
    channel.postMessage(pending);
    return true;
  }
  channel.onmessageerror = () => complete('error');
  channel.onmessage = ({data}) => {
    if (!pending || !data || data.id !== pending.id) return;
    const expected = pending.op === 'release' ? 'released' : (idle ? 'idle' : 'held');
    complete(!document.hidden && data.reply === expected ? expected : 'error');
  };
  window.probeOwner = () => dispatch('probe');
  window.releaseOwner = () => !idle && dispatch('release');
  window.testWakeLock = await navigator.wakeLock.request('screen');
  if (document.hidden || window.testWakeLock.released) return fail();
  report('ready');
}

try {
  if (discarded) {
    // A discarded document must not invisibly replace its original worker.
    report('ready');
  } else if (page === 'owner') {
    owner();
  } else if (page === 'front') {
    front().catch(fail);
  } else {
    navigator.locks.request('document-test-' + trial + '-' + page, () => {
      report('ready');
      return new Promise(() => {});
    }).catch(fail);
  }
} catch (_) { fail(); }
</script>
</html>
"""


def event(*fields):
    with LOCK:
        print(*fields, flush=True)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def valid(self):
        host = f'127.0.0.1:{self.server.server_port}'
        post = self.command == 'POST'
        origins = self.headers.get_all('Origin', [])
        lengths = self.headers.get_all('Content-Length', [])
        return (self.client_address[0] == '127.0.0.1' and
                self.requestline.split()[1] == self.path and not self.headers.defects and
                self.headers.get_all('Host', []) == [host] and
                (origins == ['http://' + host] or (not post and not origins)) and
                self.headers.get_all('Sec-Fetch-Site', []) in ([], ['none'], ['same-origin']) and
                (lengths == ['0'] or (not post and not lengths)) and
                'Transfer-Encoding' not in self.headers)

    def reply(self, status, body=b'', *, worker=False):
        self.send_response(status)
        self.send_header('Cache-Control', 'no-store')
        mime = 'text/javascript' if worker else 'text/html'
        self.send_header('Content-Type', mime + '; charset=utf-8')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Referrer-Policy', 'no-referrer')
        self.send_header('Cross-Origin-Resource-Policy', 'same-origin')
        policy = "default-src 'none'; frame-ancestors 'none'; base-uri 'none'"
        if body and not worker:
            script = body.split(b'<script>')[1].split(b'</script>')[0]
            digest = b64encode(sha256(script).digest()).decode('ascii')
            policy += ("; connect-src 'self'; img-src data:; worker-src 'self'; "
                       f"script-src 'sha256-{digest}'")
        self.send_header('Content-Security-Policy', policy)
        if status != 204:
            self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_GET(self):
        if not self.valid():
            return self.reply(403)
        if self.path == '/worker.js':
            if self.headers.get_all('Sec-Fetch-Dest', []) not in ([], ['worker']):
                return self.reply(403)
            event('get', 'worker')
            return self.reply(200, WORKER, worker=True)
        page = self.path[1:]
        if not self.path.startswith('/') or page not in PAGES:
            return self.reply(404)
        with LOCK:
            if page in ('hold1', 'owner') or not hasattr(self.server, 'trial'):
                self.server.trial = secrets.token_hex(16).encode('ascii')
            body = HTML.replace(b'__TRIAL__', self.server.trial)
        event('get', page)
        self.reply(200, body.replace(b'__IDLE__', b'true' if self.server.idle_worker else b'false'))

    def do_POST(self):
        if not self.valid():
            return self.reply(403)
        match = REPORT.fullmatch(self.path)
        if not match:
            return self.reply(404)
        page, stage, discarded, visible, stamp = match.groups()
        replies = {'idle', 'timeout'} if self.server.idle_worker else {'held', 'released', 'timeout'}
        valid_reply = page == 'front' and stage in replies and visible == '1' and discarded == '0'
        if (page not in PAGES or int(stamp) >= 86400000 or
                (stage not in COMMON and not valid_reply) or
                (stage == 'hidden' and visible != '0') or
                (stage == 'shown' and visible != '1')):
            return self.reply(404)
        event(page, stage, discarded, visible, stamp)
        self.reply(204)


class TrialServer(ThreadingHTTPServer):
    def __init__(self, port, *, idle_worker=False):
        self.idle_worker = idle_worker
        super().__init__(('127.0.0.1', port), Handler)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=PORT)
    parser.add_argument('--idle-worker', action='store_true',
                        help='Run an otherwise identical worker without a Web Lock')
    args = parser.parse_args()
    if not 1 <= args.port <= 65535:
        parser.error('port must be in the range 1..65535')
    with TrialServer(args.port, idle_worker=args.idle_worker) as server:
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
