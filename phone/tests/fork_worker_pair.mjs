// Exercise the page, SharedWorker and forwarding Service Worker in separate
// contexts. A broadcast alone must never count as a private client receipt.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { setImmediate as flush } from 'node:timers/promises';
import { runInNewContext } from 'node:vm';

const bench = new URL('../experiments/phone_fork/bench/', import.meta.url);
const source = name => readFileSync(new URL('worker_activity.' + name + '.js', bench), 'utf8');
const page = source('page');
const worker = source('worker');
const base = 'http://127.0.0.1:18795/worker-activity/mock/';
const kind = 'forwardpair';

function ports() {
  const client = { start() {}, close() { this.closed = true; } };
  const server = { ...client };
  for (const [src, dst] of [[client, server], [server, client]]) {
    src.postMessage = message => queueMicrotask(() => {
      if (!src.closed && !dst.closed) dst.onmessage?.({ data: structuredClone(message) });
    });
  }
  return [client, server];
}

test('one forwarded POST must reach both SharedWorker clients through their own ports', async () => {
  const reports = [];
  const broadcasts = [];
  let complete, requests = 0, connections = 0;
  const globals = { URL, crypto: { randomUUID } };

  class BroadcastChannel {
    constructor(name) {
      assert.equal(name, new URL(base).pathname);
      broadcasts.push(this);
    }
    postMessage(data) {
      for (const target of broadcasts) {
        if (target === this) continue;
        queueMicrotask(() => target.onmessage?.({ data: structuredClone(data) }));
      }
    }
  }

  function host(script, handlers) {
    return {
      location: new URL('owner/' + script + '.js', base),
      addEventListener(event, callback) { handlers[event] = callback; },
    };
  }

  const relay = {};
  runInNewContext(worker, {
    ...globals, self: host('relaypair', relay),
    fetch(request, options) {
      assert.equal(request.url, base + 'task/' + kind);
      assert.equal(options.headers['X-Worker-Relay'], '1');
      assert.equal(options.credentials, 'omit');
      assert.equal(options.redirect, 'error');
      ++requests;
      return new Promise(resolve => { complete = status => resolve({ status }); });
    },
  });
  const shared = {};
  class SharedWorker {
    constructor(url, options) {
      assert.equal(url.href, base + 'owner/' + kind + '.js');
      assert.equal(options.credentials, 'omit');
      if (!shared.connect) {
        runInNewContext(worker, {
          ...globals, self: host(kind, shared), BroadcastChannel,
          AbortSignal: { timeout(ms) { assert.equal(ms, 30000); } },
          fetch(url, options) {
            assert.equal(options.headers, undefined);
            let response;
            relay.fetch({
              request: { url: url.href, method: options.method, credentials: options.credentials, body: null },
              respondWith(promise) { response = promise; },
            });
            assert.ok(response);
            return response;
          },
        });
      }
      const [local, remote] = ports();
      this.port = local;
      ++connections;
      shared.connect({ ports: [remote] });
    }
  }

  function createPage(path) {
    const elements = {};
    const serviceWorker = new EventTarget();
    serviceWorker.register = async (url, options) => {
      assert.equal(url.href, base + 'owner/relaypair.js');
      assert.equal(options.scope.href, base + 'owner/');
      serviceWorker.controller = { scriptURL: url.href };
    };
    const document = {
      wasDiscarded: false, hidden: false,
      getElementById(id) {
        return elements[id] ??= {
          textContent: '',
          addEventListener(event, handler) { this[event] = handler; },
        };
      },
    };
    runInNewContext(page, {
      ...globals, document, location: new URL(path + '#' + kind, base),
      navigator: { serviceWorker }, SharedWorker, BroadcastChannel, setTimeout, clearTimeout,
      async fetch(url, options) {
        assert.equal(options.method, 'POST');
        assert.equal(options.credentials, 'omit');
        assert.equal(options.keepalive, true);
        assert.ok(url.href.startsWith(base));
        reports.push(url.href.slice(base.length));
      },
    });
    return { document, ...elements };
  }

  const owner = createPage('owner/');
  const peer = createPage('owner/peer');
  const front = createPage('front/');
  await owner.start.click();
  await flush();
  owner.document.hidden = true;
  await front.task.click();
  await flush();
  assert.match(front.events.textContent, /waiting/);
  assert.equal(requests, 0);
  await peer.start.click();
  await flush();
  peer.document.hidden = true;
  assert.equal(connections, 2);
  assert.deepEqual(reports.sort(), [
    'owner/loaded/0', 'owner/peer/loaded/0',
    'owner/connected/forwardpair', 'owner/peer/connected/forwardpair',
  ].sort());
  await front.probe.click();
  await flush();
  assert.match(front.events.textContent, /idle/);
  await front.task.click();
  await flush();
  assert.match(front.events.textContent, /working/);
  assert.equal(requests, 1);
  assert.equal(reports.length, 4);
  complete(204);
  await flush();
  assert.match(front.events.textContent, /done/);
  assert.equal(connections, 2);
  assert.deepEqual(reports.slice(4).sort(), [
    'owner/received/forwardpair', 'owner/peer/received/forwardpair',
  ].sort());
  await front.task.click();
  await flush();
  assert.equal(requests, 2);
  complete(409);
  await flush();
  assert.match(front.events.textContent, /failed/);
  assert.equal(reports.length, 6);
});
