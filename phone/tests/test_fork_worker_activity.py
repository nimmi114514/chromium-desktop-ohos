"""Exercise the loopback Worker activity fixture without a browser or device."""

import json
from http.client import HTTPConnection
import shutil
import subprocess
from threading import Event, Thread
from unittest import TestCase, skipUnless
from unittest.mock import call, patch

from phone.experiments.phone_fork.bench import worker_activity


class ForkWorkerActivityTest(TestCase):
    def setUp(self):
        self.server = worker_activity.TrialServer(0)
        thread = Thread(target=self.server.serve_forever, args=(0.02,))
        thread.start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        self.scope = self.server.scope
        self.origin = f'http://127.0.0.1:{self.server.server_port}'

    def request(self, path, method='GET', headers=None):
        connection = HTTPConnection(*self.server.server_address, timeout=3)
        try:
            body = b'' if method == 'POST' else None
            connection.request(method, self.scope + path, body=body, headers=headers or {})
            response = connection.getresponse()
            self.assertEqual(response.headers['Cache-Control'], 'no-store')
            return response.status, response.headers, response.read()
        finally:
            connection.close()

    def test_scope_and_origin(self):
        with patch.object(self.server, 'event') as event:
            status, headers, page = self.request('owner/')
            self.assertEqual(status, 200)
            self.assertIn(b'../activity.js', page)
            self.assertIn("worker-src 'self'", headers['Content-Security-Policy'])
            self.assertEqual(self.request('front/')[0], 200)
            self.assertEqual(self.request('activity.js')[0], 200)
            for kind in worker_activity.KINDS:
                status, headers, _ = self.request(f'owner/{kind}.js')
                self.assertEqual(status, 200)
                self.assertEqual(headers.get_content_type(), 'text/javascript')
                self.assertNotIn('Service-Worker-Allowed', headers)
            for path in ('front/service.js', 'service.js', 'owner/service.js?x', 'owner/../front/'):
                self.assertEqual(self.request(path)[0], 404)
            for headers in ({'Host': 'localhost'}, {'Sec-Fetch-Site': 'cross-site'},
                            {'Origin': 'http://example.invalid'}):
                self.assertEqual(self.request('owner/', headers=headers)[0], 403)
            self.assertEqual(self.request('owner/loaded/1', 'POST')[0], 403)
            headers = {'Origin': self.origin}
            self.assertEqual(self.request('owner/loaded/1', 'POST', headers)[0], 204)
            self.assertEqual(self.request('owner/loaded/2', 'POST', headers)[0], 404)
            self.assertEqual(self.request('task/unknown', 'POST', headers)[0], 404)
            self.assertEqual(event.call_args_list, [call('get', 'owner'), call('get', 'front'),
                                                   call('owner', 'wasDiscarded', '1')])

    def test_single_inflight_task_per_kind(self):
        started = Event()
        finish = Event()
        responses = []
        headers = {'Origin': self.origin}

        def wait(seconds):
            self.assertEqual(seconds, 12)
            started.set()
            self.assertTrue(finish.wait(2))

        def make_request():
            responses.append(self.request('task/shared', 'POST', headers)[0])

        with patch.object(worker_activity, 'sleep', wait), patch.object(self.server, 'event') as event:
            thread = Thread(target=make_request)
            thread.start()
            try:
                self.assertTrue(started.wait(2))
                self.assertEqual(self.request('task/shared', 'POST', headers)[0], 409)
            finally:
                finish.set()
                thread.join()
            self.assertEqual(responses, [204])
            self.assertEqual(self.request('task/shared', 'POST', headers)[0], 204)
            self.assertEqual(event.call_args_list, [call('task', 'started', 'shared'),
                                                   call('task', 'response', 'shared')] * 2)

    @skipUnless(shutil.which('node'), 'Node.js is required for Worker script tests')
    def test_worker_script(self):
        source = self.server.worker_script.decode()
        subprocess.run(['node', '-e', WORKER_DRIVER], input=json.dumps(source),
                       text=True, check=True, timeout=8)


WORKER_DRIVER = r"""
const assert = require('node:assert/strict');
const {runInNewContext} = require('node:vm');
const script = JSON.parse(require('node:fs').readFileSync(0, 'utf8'));
const {randomUUID} = require('node:crypto');
const base = 'http://127.0.0.1:18795/worker-activity/test/';

async function scenario(kind) {
  const events = new Map();
  const replies = [];
  const instance = randomUUID();
  let channel, finish, requests = 0;
  let installed = false, activated = false, connected = false;
  runInNewContext(script, {
    self: {
      location: {href: `${base}owner/${kind}.js`},
      addEventListener: (name, listener) => events.set(name, listener),
      skipWaiting: async () => { installed = true; },
      clients: {claim: async () => { activated = true; }},
    },
    URL, AbortSignal, crypto: {randomUUID: () => instance},
    BroadcastChannel: class {
      constructor(name) {
        assert.equal(name, '/worker-activity/test/');
        channel = this;
      }
      postMessage(reply) { replies.push({...reply}); }
    },
    fetch(url, options) {
      assert.equal(url.href, `${base}task/${kind}`);
      assert.equal(options.method, 'POST');
      assert.equal(options.credentials, 'omit');
      requests++;
      return new Promise(resolve => { finish = status => resolve({status}); });
    },
  });

  function extendedEvent(name, data) {
    let held;
    events.get(name)({data, waitUntil: promise => { held = promise; }});
    assert(held instanceof Promise || typeof held?.then === 'function');
    return held;
  }
  if (kind === 'service') {
    await extendedEvent('install');
    await extendedEvent('activate');
    assert(installed && activated);
    assert.equal(channel.onmessage, undefined);
  } else if (kind === 'shared') {
    events.get('connect')({ports: [{start: () => { connected = true; }}]});
    assert(connected);
  }

  function send(op, id = randomUUID(), target = kind) {
    const data = {kind: target, op, id};
    const pending = kind === 'service' ? extendedEvent('message', data) : channel.onmessage({data});
    return {id, pending};
  }
  function expect(id, state) {
    assert.deepEqual(replies.at(-1), {kind, id, state, instance});
  }

  assert.equal(replies.length, 0);
  await send('task', 'invalid').pending;
  await send('task', randomUUID(), 'other').pending;
  assert.equal(requests, 0);
  expect(send('probe').id, 'idle');
  assert.equal(requests, 0);
  const work = send('task');
  expect(work.id, 'working');
  expect(send('probe').id, 'working');
  expect(send('task').id, 'busy');
  assert.equal(requests, 1);
  if (kind === 'service') {
    const waiting = await Promise.race([work.pending, new Promise(resolve => setImmediate(() => resolve(true)))]);
    assert.equal(waiting, true);
  }
  finish(204);
  await work.pending;
  await new Promise(setImmediate);
  expect(work.id, 'done');
  expect(send('probe').id, 'idle');
  const failure = send('task');
  finish(409);
  await failure.pending;
  await new Promise(setImmediate);
  expect(failure.id, 'failed');
  expect(send('probe').id, 'idle');
  assert.equal(requests, 2);
}

(async () => {
  for (const kind of ['dedicated', 'shared', 'service']) await scenario(kind);
})().catch(error => { console.error(error); process.exitCode = 1; });
"""
