"""Offline checks for the blocking IndexedDB lock fixture on a random port."""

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

from phone.experiments.phone_fork.bench import indexeddb


HOST = ('Host', indexeddb.HOST)
ORIGIN = ('Origin', 'http://' + indexeddb.HOST)
EMPTY = ('Content-Length', '0')
POST = (HOST, ORIGIN, EMPTY)
PAGES = ('hold1', 'hold2', 'hold3', 'owner', 'blocker', 'front')


class ForkIndexedDBTest(TestCase):
    @classmethod
    def setUpClass(cls):
        server = indexeddb.ThreadingHTTPServer(('127.0.0.1', 0), indexeddb.Handler)
        cls.address = server.server_address
        worker = Thread(target=server.serve_forever, kwargs={'poll_interval': 0.02})
        worker.start()
        cls.addClassCleanup(server.server_close)
        cls.addClassCleanup(worker.join)
        cls.addClassCleanup(server.shutdown)

    def request(self, method, path, headers=(HOST,), body=b''):
        client = HTTPConnection(*self.address, timeout=3)
        try:
            client.putrequest(method, path, skip_host=True)
            for key, value in headers:
                client.putheader(key, value)
            client.endheaders(body)
            response = client.getresponse()
            return response.status, response.headers, response.read().decode()
        finally:
            client.close()

    @patch.object(indexeddb, 'event')
    def test_pages_and_anonymous_events(self, event):
        for page in PAGES:
            status, fields, body = self.request('GET', '/' + page)
            self.assertEqual(status, 200)
            self.assertEqual(fields['Cache-Control'], 'no-store')
            csp = fields['Content-Security-Policy']
            self.assertIn("connect-src 'self'", csp)
            script = re.search(r'<script>(.*?)</script>', body, re.S)[1]
            digest = b64encode(sha256(script.encode()).digest()).decode()
            self.assertIn(f"script-src 'sha256-{digest}'", csp)
        self.assertEqual(event.call_args_list, [call('get', page) for page in PAGES])
        event.reset_mock()
        reports = ('owner/change1/0/0/86399999', 'owner/change2/0/0/0',
                   'blocker/blocked/0/1/1', 'owner/closed1/0/0/2',
                   'owner/closed2/0/0/3', 'blocker/upgraded/0/0/4',
                   'owner/ready/1/1/5')
        for report in reports:
            status, _, body = self.request('POST', '/event/' + report,
                                           POST + (('Sec-Fetch-Site', 'same-origin'),))
            self.assertEqual((status, body), (204, ''))
        self.assertEqual(event.call_args_list, [call(*report.split('/')) for report in reports])

    @patch.object(indexeddb, 'event')
    def test_csp_matches_browser_script_across_checkout_line_endings(self, _event):
        script = b'\nconst sample = 7;\n'
        template = b'<script>' + script + b'</script>'
        digest = b64encode(sha256(script).digest()).decode()
        for newline in (b'\n', b'\r\n', b'\r'):
            html = template.replace(b'\n', newline)
            with self.subTest(newline=newline), patch.object(indexeddb, 'HTML', html):
                status, fields, body = self.request('GET', '/owner')
                self.assertEqual(status, 200)
                self.assertIn(f"script-src 'sha256-{digest}'", fields['Content-Security-Policy'])
                self.assertEqual(body.encode(), template)

    @patch.object(indexeddb, 'event')
    def test_rejected_requests_never_enter_measurements(self, event):
        path = '/event/owner/ready/0/1/1'
        for target in ('/hold4', '/owner?name=fixture', '//front', '/owner/', path):
            self.assertEqual(self.request('GET', target)[0], 404)
        for target in ('/owner', path + '?name=fixture', '/event/hold4/ready/0/1/1',
                       '/event/owner/other/0/1/1', '/event/owner/ready/2/1/1',
                       '/event/front/change1/0/1/1', '/event/owner/upgraded/0/0/1',
                       '/event/owner/hidden/0/1/1', '/event/owner/shown/0/0/1',
                       '/event/owner/ready/0/2/1', '/event/owner/ready/0/1/86400000'):
            self.assertEqual(self.request('POST', target, POST)[0], 404)
        for headers in ((), (HOST, HOST), (('Host', 'other.invalid'),),
                        (HOST, ('Origin', 'http://other.invalid')),
                        (HOST, ('Sec-Fetch-Site', 'cross-site'))):
            self.assertEqual(self.request('GET', '/owner', headers)[0], 404)
        for headers in ((HOST, EMPTY), (HOST, ORIGIN), (ORIGIN, EMPTY),
                        (HOST, ('Origin', f'http://localhost:{indexeddb.PORT}'), EMPTY),
                        POST + (HOST,), POST + (ORIGIN,), POST + (EMPTY,),
                        POST + (('Transfer-Encoding', ''),),
                        POST + (('Transfer-Encoding', 'chunked'),),
                        POST + (('Sec-Fetch-Site', 'cross-site'),)):
            self.assertEqual(self.request('POST', path, headers)[0], 403)
        self.assertEqual(self.request('POST', path, (HOST, ORIGIN, ('Content-Length', '4')),
                                      b'test')[0], 403)
        event.assert_not_called()

    @skipUnless(shutil.which('node'), 'Node.js required for the inline page scripts')
    @patch.object(indexeddb, 'event')
    def test_blocked_upgrade_and_control_locks(self, event):
        scripts = {}
        for page in PAGES + ('owner',):
            _, _, body = self.request('GET', '/' + page)
            key = 'reload' if page in scripts else page
            scripts[key] = re.search(r'<script>(.*?)</script>', body, re.S)[1]
        self.assertEqual(event.call_args_list, [call('get', p) for p in PAGES + ('owner',)])
        self.assertNotIn('__RUN__', scripts['owner'])
        self.assertNotEqual(scripts['owner'], scripts['reload'])
        for case, scenario in (('blocked', BLOCKED), ('early release', EARLY_RELEASE),
                               ('unblocked', UNBLOCKED)):
            with self.subTest(case=case):
                subprocess.run(['node', '--input-type=module', '-e', DRIVER + scenario],
                               input=json.dumps(scripts), encoding='utf-8', check=True, timeout=5)


# Drive the actual page callbacks. This checks the fixture's protocol, not
# Chromium's internal IndexedDB lock bookkeeping or its discard policy.
DRIVER = """
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';
const scripts = JSON.parse(readFileSync(0, 'utf8'));
const requests = [], closed = [], channels = new Set(), held = new Set();
class BroadcastChannel {
  constructor(name) { this.name = name; channels.add(this); }
  close() { channels.delete(this); }
  postMessage(data) {
    for (const peer of channels) {
      if (peer !== this && peer.name === this.name)
        queueMicrotask(() => peer.onmessage?.({data}));
    }
  }
}
function load(name, discarded = false) {
  const window = {}, stages = [];
  const document = Object.assign(new EventTarget(), {
    wasDiscarded: discarded, hidden: false, querySelector: () => ({})
  });
  const page = {stages, window, hide(hidden) {
    document.hidden = hidden;
    document.dispatchEvent(new Event('visibilitychange'));
  }};
  const locks = {request(key, task) {
    return new Promise(resolve => {
      page.grant = () => {
        held.add(key);
        resolve(task());
      };
    }).finally(() => held.delete(key));
  }};
  const indexedDB = {open(database, version) {
    const request = {database, version};
    requests.push(request);
    return request;
  }};
  function fetch(url, options) {
    const stage = url.split('/')[3];
    assert.equal(url, ['/event', name, stage, +discarded, +!document.hidden, 7].join('/'));
    assert.deepEqual({...options}, {method:'POST', keepalive:true, credentials:'omit'});
    stages.push(stage);
  }
  runInNewContext(scripts[discarded ? 'reload' : name], {
    window, document, location:{pathname:'/' + name}, fetch, navigator:{locks},
    indexedDB, BroadcastChannel, performance:{timeOrigin:86399990, now:() => 17}
  });
  return page;
}
function succeed(index) {
  const request = requests[index];
  request.result = {version: request.version, close:() => closed.push(index)};
  request.onsuccess();
  return request.result;
}
"""

BLOCKED = """
for (const name of ['hold1', 'hold2', 'hold3']) {
  const page = load(name);
  assert.deepEqual(page.stages, []);
  page.grant();
  assert.deepEqual(page.stages, ['ready']);
}
const owner = load('owner');
assert.equal(requests.length, 1);
const first = succeed(0);
assert.deepEqual(owner.stages, []);
const second = succeed(1);
assert.deepEqual(owner.stages, ['ready']);
owner.hide(true);
const blocker = load('blocker');
assert.equal(requests.length, 2);
blocker.grant();
assert.deepEqual(requests.map(r => r.version), [1, 1, 2]);
assert.equal(new Set(requests.map(r => r.database)).size, 1);
first.onversionchange({newVersion:2});
second.onversionchange({newVersion:2});
assert.deepEqual(owner.stages, ['ready', 'hidden', 'change1', 'change2']);
assert.deepEqual(blocker.stages, []);
requests[2].onblocked();
assert.deepEqual(blocker.stages, ['blocked', 'ready']);
blocker.hide(true);

const front = load('front');
const release = front.window.releaseOwner;
assert.equal(release(2), false);
front.hide(true);
assert.equal(release(1), false);
front.hide(false);
assert.deepEqual(closed, []);
for (const n of [1, 2]) {
  assert.equal(release(n), true);
  assert.equal(release(n), false);
  await new Promise(setImmediate);
  assert.deepEqual(closed, n === 1 ? [0] : [0, 1]);
  assert.deepEqual({...owner.window.ownerState}, {changes:2, closed:n});
  assert.equal(owner.stages.at(-1), 'closed' + n);
  assert.deepEqual(blocker.stages, ['blocked', 'ready', 'hidden']);
  assert.equal(held.size, 4);
}
assert.equal(release(3), false);
succeed(2);
assert.deepEqual(closed, [0, 1, 2]);
assert.equal(blocker.stages.at(-1), 'upgraded');
owner.hide(false);
assert.equal(owner.stages.at(-1), 'shown');
const restored = load('owner', true);
assert.deepEqual(restored.stages, ['ready']);
assert.equal(restored.window.ownerState, undefined);
assert.equal(requests.length, 3);
"""

EARLY_RELEASE = """
const owner = load('owner');
const first = succeed(0), second = succeed(1);
owner.hide(true);
const front = load('front');
first.onversionchange({newVersion:2});
// A sent message is not an acknowledgement. The owner needs both changes.
assert.equal(front.window.releaseOwner(1), true);
await new Promise(setImmediate);
assert.equal(owner.stages.at(-1), 'error');
second.onversionchange({newVersion:2});
assert.equal(front.window.releaseOwner(2), true);
await new Promise(setImmediate);
assert.equal(owner.stages.at(-1), 'error');
assert.deepEqual(closed, []);
assert.equal(owner.window.ownerState.closed, 0);
"""

UNBLOCKED = """
// A successful open without a blocked event cannot establish lock protection.
const unblocked = load('blocker');
unblocked.grant();
succeed(0);
assert.deepEqual(unblocked.stages, ['error']);
"""
