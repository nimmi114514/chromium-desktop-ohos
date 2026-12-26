"""Run the loopback fixture and its real JS in Node's worker_threads."""

from base64 import b64encode
from hashlib import sha256
from http.client import HTTPConnection
import json
import re
import shutil
import subprocess
from threading import Thread
from unittest import TestCase, skipUnless
from unittest.mock import call, patch

from phone.experiments.phone_fork.bench import worker_locks


class ForkWorkerLocksTest(TestCase):
    def serve(self, idle=False):
        server = worker_locks.TrialServer(0, idle_worker=idle)
        thread = Thread(target=server.serve_forever, args=(0.02,))
        thread.start()
        self.addCleanup(server.server_close)
        self.addCleanup(thread.join)
        self.addCleanup(server.shutdown)
        self.address = server.server_address
        self.origin = 'http://127.0.0.1:' + str(server.server_port)

    def request(self, path, status=200, headers=None, body=None):
        conn = HTTPConnection(*self.address, timeout=3)
        try:
            conn.request('GET' if body is None else 'POST', path, body=body, headers=headers or {})
            response = conn.getresponse()
            self.assertEqual(response.status, status, path)
            self.assertEqual(response.headers['Cache-Control'], 'no-store')
            return response.headers, response.read().decode()
        finally:
            conn.close()

    @patch.object(worker_locks, 'event')
    def test_anonymous_events(self, event):
        self.serve()
        origin = {'Origin': self.origin}
        for stage in ['held', 'released', 'timeout']:
            self.request('/event/front/' + stage + '/0/1/86399999', 204, origin, b'')
        self.assertEqual(event.call_args_list, [
            call('front', stage, '0', '1', '86399999') for stage in ['held', 'released', 'timeout']])
        event.reset_mock()
        for path in ['/hold5', '/owner?test', '/worker.js?test']:
            self.request(path, 404)
        for headers in [{'Host': 'localhost'}, {'Sec-Fetch-Site': 'cross-site'},
                        {'Origin': 'http://example.invalid'}]:
            self.request('/owner', 403, headers)
        self.request('/worker.js', 403, {'Sec-Fetch-Dest': 'document'})
        for fields in ['owner/held/0/1/0', 'front/held/0/0/0', 'front/released/1/1/0',
                       'front/idle/0/1/0', 'owner/shown/0/0/0', 'front/ready/0/1/86400000']:
            self.request('/event/' + fields, 404, origin, b'')
        self.request('/event/front/held/0/1/0', 403, origin, b'unexpected body')
        self.request('/event/front/held/0/1/0', 403, body=b'')
        event.assert_not_called()

    @skipUnless(shutil.which('node'), 'Node.js 24 required')
    @patch.object(worker_locks, 'event')
    def test_worker_protocol(self, _event):
        if subprocess.call(['node', '-e', "process.exit(require('node:worker_threads').locks ? 0 : 1)"]):
            self.skipTest('Node.js with worker_threads.locks required')
        for idle in (False, True):
            with self.subTest(idle=idle):
                self.serve(idle)
                scripts = {}
                for name in ['hold1', 'hold2', 'hold3', 'hold4', 'owner', 'front', 'owner', 'front']:
                    headers, html = self.request('/' + name)
                    script = re.search(r'<script>(.*?)</script>', html, re.S)[1]
                    digest = b64encode(sha256(script.encode()).digest()).decode()
                    self.assertIn(f"script-src 'sha256-{digest}'", headers['Content-Security-Policy'])
                    scripts[name if name not in scripts else name + '2'] = script
                self.assertEqual(scripts['owner'], scripts['front'])
                self.assertNotEqual(scripts['owner'], scripts['owner2'])
                headers, scripts['worker'] = self.request('/worker.js', headers={'Sec-Fetch-Dest': 'worker'})
                self.assertEqual(headers.get_content_type(), 'text/javascript')
                if idle:
                    self.request('/event/front/idle/0/1/1', 204, {'Origin': self.origin}, b'')
                    self.request('/event/front/held/0/1/1', 404, {'Origin': self.origin}, b'')
                subprocess.run(['node', '-e', DRIVER], input=json.dumps(dict(scripts, idle=idle)),
                               encoding='utf-8', check=True, timeout=12)


# Use actual locks and BroadcastChannels across threads. Simulate the DOM,
# visibility and screen WakeLock, plus a shortened timeout for the missing peer.
DRIVER = r"""
const assert = require('node:assert/strict');
const {Worker: NodeWorker, locks} = require('node:worker_threads');
const {runInNewContext} = require('node:vm');
const scripts = JSON.parse(require('node:fs').readFileSync(0, 'utf8'));
class Worker {
  constructor(path, options) {
    assert.equal(path, '/worker.js');
    assert.equal(options.credentials, 'omit');
    this.thread = new NodeWorker(
      "const {parentPort}=require('node:worker_threads');globalThis.self=globalThis;" +
      "self.postMessage=m=>parentPort.postMessage(m);" +
      "parentPort.on('message',data=>self.onmessage({data}));" + scripts.worker, {eval:true});
    this.thread.on('message', data => this.onmessage({data}));
  }
  postMessage(data) {this.thread.postMessage(data);}
}
async function until(condition) {
  const limit = Date.now() + 3000;
  while (!condition()) {
    assert(Date.now() < limit, 'missing page event');
    await new Promise(resolve => setTimeout(resolve, 5));
  }
}
const held = name => locks.request(name, {ifAvailable:true}, lock => !lock);
async function load(page, source = page, discarded = false) {
  const window = {}, events = [];
  const document = Object.assign(new EventTarget(), {
    hidden:false, wasDiscarded:discarded, querySelector:() => ({})
  });
  const trial = scripts[source].match(/const trial = '([0-9a-f]+)'/)[1];
  runInNewContext(scripts[source], {
    window, document, Worker, BroadcastChannel, location:{pathname:'/' + page},
    performance:{timeOrigin:86399990, now:() => 17},
    navigator:{locks, wakeLock:{request:async () => ({released:false})}},
    clearTimeout, setTimeout(fn, ms) {
      assert.equal(ms, 4000);
      return setTimeout(fn, source === 'front2' ? 150 : ms);
    },
    fetch(path, options) {
      const stage = path.split('/')[3];
      assert.equal(path, ['/event', page, stage, +discarded, +!document.hidden, 7].join('/'));
      assert.equal(options.credentials, 'omit');
      events.push(stage);
    }
  });
  await until(() => events.length);
  assert.deepEqual(events, ['ready']);
  function hide(hidden) {
    document.hidden = hidden;
    document.dispatchEvent(new Event('visibilitychange'));
    assert.equal(events.at(-1), hidden ? 'hidden' : 'shown');
  }
  return {window, events, trial, hide};
}
async function run() {
  for (const name of ['hold1', 'hold2', 'hold3', 'hold4']) {
    const page = await load(name);
    page.hide(true);
    assert(await held('document-test-' + page.trial + '-' + name));
  }
  const owner = await load('owner');
  owner.hide(true);
  const key = 'dedicated-test-' + owner.trial;
  assert.equal(await held(key), !scripts.idle);
  const {window:w, events, hide} = await load('front');
  const expected = scripts.idle ? 'idle' : 'held';
  assert(w.probeOwner());
  assert(!w.releaseOwner());
  await until(() => events.at(-1) === expected);
  hide(true);
  assert(!w.releaseOwner() && !w.probeOwner());
  hide(false);
  w.testWakeLock.released = true;
  assert(!w.releaseOwner() && !w.probeOwner());
  w.testWakeLock.released = false;
  // A new trial cannot reach the previous worker. An unrelated reply with a
  // stale request number must not satisfy its probe either.
  const other = await load('front', 'front2');
  assert(other.window.probeOwner());
  const peer = new BroadcastChannel('worker-test-' + other.trial);
  peer.postMessage({id:999, reply:expected});
  await until(() => other.window.workerReply === 'timeout');
  peer.close();
  assert.deepEqual(other.events, ['ready', 'timeout']);
  assert(w.probeOwner());
  await until(() => w.workerReply === expected);
  assert.equal(w.releaseOwner(), !scripts.idle);
  if (!scripts.idle) {
    await until(() => events.at(-1) === 'released');
    assert(!w.releaseOwner());
    assert(!await held(key));
  }
  await owner.window.testWorker.thread.terminate();
  assert.equal((await load('owner', 'owner2', true)).window.testWorker, undefined);
}
run().then(() => process.exit(0), error => {console.error(error); process.exit(1);});
"""
