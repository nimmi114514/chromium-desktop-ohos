'use strict';

// Run only the scripts supplied by the loopback fixture. No browser or device.
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {readFileSync} = require('node:fs');
const {runInNewContext} = require('node:vm');
const [page, worker] = JSON.parse(readFileSync(0, 'utf8'));
const base = 'http://127.0.0.1:18795/worker-activity/test/';
const owner = base + 'owner/';

async function scenario(kind) {
  const pair = kind === 'forwardpair';
  const after = kind === 'after';
  const forwarded = kind === 'forward' || kind === 'forwardshared' || pair;
  const events = new Map();
  const replies = [];
  const ownerReplies = [], peerReplies = [];
  const instance = randomUUID();
  let channel, finish, requests = 0;
  let installed = false, activated = false, connected = false;
  runInNewContext(worker, {
    self: {
      location: {href: `${base}owner/${kind}.js`},
      addEventListener: (name, listener) => events.set(name, listener),
      postMessage(data) {
        assert(kind === 'forward' || after);
        ownerReplies.push({...data});
      },
      skipWaiting: async () => { installed = true; },
      clients: {claim: async () => { activated = true; }},
    },
    URL, crypto: {randomUUID: () => instance},
    AbortSignal: {timeout: ms => ms},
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
      assert.equal(options.headers, undefined);
      assert.equal(options.signal, forwarded ? 30000 : 20000);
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
  } else if (kind === 'shared' || kind === 'forwardshared') {
    if (kind === 'forwardshared') {
      send('task');
      assert.equal(requests, 0);
    }
    events.get('connect')({ports: [{
      start: () => { connected = true; },
      postMessage: data => ownerReplies.push({...data}),
    }]});
    assert(connected);
    if (kind === 'forwardshared') {
      let closed = false;
      events.get('connect')({ports: [{close: () => { closed = true; }}]});
      assert(closed);
    }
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
  if (pair) {
    function claim(client, output) {
      const port = {
        start() {}, close() { this.closed = true; },
        postMessage(data) { output.push({...data}); },
      };
      events.get('connect')({ports:[port]});
      port.onmessage({data:{kind, op:'claim', client}});
      assert.equal(port.onmessage, null);
      return port;
    }
    claim('peer', peerReplies);
    assert.deepEqual(peerReplies.pop(), {kind, instance, state:'connected', client:'peer'});
    expect(send('probe').id, 'waiting');
    expect(send('task').id, 'waiting');
    assert.equal(requests, 0);
    assert(claim('peer', []).closed);
    assert(claim('unknown', []).closed);
    claim('owner', ownerReplies);
    assert.deepEqual(ownerReplies.pop(), {kind, instance, state:'connected', client:'owner'});
    assert(claim('owner', []).closed);
  }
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
  finish(after ? 202 : 204);
  await work.pending;
  await new Promise(setImmediate);
  expect(work.id, after ? 'accepted' : 'done');
  assert.deepEqual(ownerReplies, forwarded || after ? [replies.at(-1)] : []);
  assert.deepEqual(peerReplies, pair ? [replies.at(-1)] : []);
  expect(send('probe').id, 'idle');
  const failure = send('task');
  finish(after ? 204 : 409);
  await failure.pending;
  await new Promise(setImmediate);
  expect(failure.id, 'failed');
  expect(send('probe').id, 'idle');
  assert.equal(requests, 2);
  assert.equal(ownerReplies.length, forwarded || after ? 1 : 0);
  assert.equal(peerReplies.length, pair ? 1 : 0);
}

function exerciseRelay(kind, relay) {
  const listeners = new Map();
  const target = {method:'POST', url:base + 'task/' + kind, body:null, credentials:'omit'};
  let forwarded = 0, replies = 0;
  runInNewContext(worker, {
    self: {
      location: {href: relay},
      addEventListener: (name, fn) => listeners.set(name, fn),
    },
    URL, crypto: {randomUUID},
    fetch(request, options) {
      assert.equal(request, target);
      assert.equal(options.headers['X-Worker-Relay'], '1');
      assert.equal(options.redirect, 'error');
      assert.equal(options.credentials, 'omit');
      forwarded++;
      return Promise.resolve(204);
    },
  });
  assert.deepEqual([...listeners.keys()].sort(), ['activate', 'fetch', 'install']);
  for (const request of [{...target, method:'GET'}, {...target, body:'x'},
                         {...target, credentials:'include'}, {...target, url:target.url + '?x'},
                         {...target, url:owner + 'received/' + kind},
                         {...target, url:base + 'task/' + (kind === 'forward' ? 'forwardshared' : 'forward')},
                         target]) {
    listeners.get('fetch')({request, respondWith(promise) {
      assert.equal(request, target);
      assert.equal(typeof promise.then, 'function');
      replies++;
    }});
  }
  assert.equal(forwarded, 1);
  assert.equal(replies, 1);
}

async function exerciseAfter(before, after, status, outcome) {
  const calls = [], counts = [before, after];
  const target = base + 'task/after';
  let fetchEvent, finish, flush, held, response, settled = false;
  runInNewContext(worker, {
    self:{
      location:{href:owner + 'relayafter.js'},
      addEventListener(name, callback) { if (name === 'fetch') fetchEvent = callback; },
      clients:{async matchAll(options) {
        assert.equal(options.type, 'all');
        assert.equal(options.includeUncontrolled, false);
        const n = counts.shift();
        if (n === undefined) throw Error('Unavailable');
        return Array(n);
      }},
    },
    URL, crypto:{randomUUID}, AbortSignal:{timeout: ms => ms},
    Response:class {constructor(body, options) {assert.equal(body, null); this.status = options.status;}},
    fetch(url, options) {
      assert.equal(options.method, 'POST');
      assert.equal(options.credentials, 'omit');
      assert.equal(options.headers['X-Worker-Relay'], '1');
      assert.equal(options.redirect, 'error');
      calls.push(String(url));
      if (String(url) === target) {
        assert.equal(options.signal, 90000);
        return new Promise(resolve => { finish = () => resolve({status}); });
      }
      assert.equal(options.signal, 5000);
      return new Promise(resolve => { flush = () => resolve({status:204}); });
    }
  });
  const request = {url:target, method:'POST', body:null, credentials:'omit'};
  for (const change of [{method:'GET'}, {body:'unexpected'}, {credentials:'include'}, {url:target + '?x'}]) {
    fetchEvent({request:{...request,...change}, respondWith:assert.fail, waitUntil:assert.fail});
  }
  fetchEvent({request, respondWith:r => {response = r;}, waitUntil:p => {held = p.then(() => {settled = true;});}});
  assert.equal(response.status, 202);
  await new Promise(setImmediate);
  assert.deepEqual(calls, [target]);
  assert(!settled);
  finish();
  await new Promise(setImmediate);
  assert.deepEqual(calls, [target, base + 'service/after/' + outcome]);
  assert(!settled);
  flush();
  await held;
  assert(settled);
}

async function exercisePage(kind, relay, isOwner, peer = false) {
  const client = peer ? 'peer' : 'owner';
  const address = peer ? owner + 'peer' : isOwner ? owner : base + 'front/';
  const reportURL = peer ? owner + 'peer/' : owner;
  const reports = [], workers = [], buttons = new Map();
  const sw = new EventTarget();
  sw.controller = {scriptURL: owner + 'service.js'};
  sw.register = async (url, options) => {
    assert.equal(url.href, relay);
    assert.equal(options.scope.href, owner);
    assert.equal(options.type, 'module');
  };
  let channel;
  runInNewContext(page, {
    URL, location:new URL(address + '#' + kind), navigator:{serviceWorker:sw},
    crypto:{randomUUID}, setTimeout, clearTimeout,
    document:{
      wasDiscarded:true,
      getElementById(id) {
        if (!buttons.has(id)) buttons.set(id, {
          textContent:'', addEventListener(name, callback) { this[name] = callback; },
        });
        return buttons.get(id);
      },
    },
    BroadcastChannel:class {constructor() {channel = this;}},
    Worker:class {
      constructor(url, options) {
        assert(kind === 'forward' || kind === 'after');
        assert.equal(url.href, owner + kind + '.js');
        assert.equal(options.credentials, 'omit');
        workers.push(this);
      }
    },
    SharedWorker:class {
      constructor(url, options) {
        assert(['forwardshared', 'forwardpair'].includes(kind));
        assert.equal(url.href, owner + kind + '.js');
        assert.equal(options.credentials, 'omit');
        this.port = {start() { this.started = true; }, postMessage(data) { this.claim = {...data}; }};
        workers.push(this);
      }
    },
    async fetch(url, options) {
      assert.equal(options.method, 'POST');
      assert.equal(options.credentials, 'omit');
      reports.push(url.href);
    },
  });
  assert(!buttons.has('join'));
  assert(buttons.has('unregister'));
  const after = kind === 'after';
  const data = {kind, id:randomUUID(), instance:randomUUID(), state:after ? 'accepted' : 'done'};
  if (!isOwner) {
    assert(!buttons.has('start'));
    channel.onmessage({data});
    assert.equal(reports.length, 0);
    assert.equal(workers.length, 0);
    return;
  }
  const expected = [reportURL + 'loaded/1'];
  assert.deepEqual(reports, expected);
  assert.equal(workers.length, 0);
  const starting = buttons.get('start').click();
  await new Promise(setImmediate);
  assert.equal(workers.length, 0);
  sw.controller = {scriptURL: relay};
  sw.dispatchEvent(new Event('controllerchange'));
  await starting;
  await buttons.get('start').click();
  assert.equal(workers.length, 1);
  assert.match(buttons.get('status').textContent, /controlled=true/);
  const port = kind === 'forward' || after ? workers[0] : workers[0].port;
  if (kind !== 'forward' && !after) assert(port.started);
  if (after) port.onmessage({data:{...data, state:'done'}});
  if (kind === 'forwardpair') {
    assert.deepEqual(port.claim, {kind, op:'claim', client});
    port.onmessage({data});
    port.onmessage({data:{...data, state:'connected', client:'other'}});
    assert.deepEqual(reports, expected);
    port.onmessage({data:{...data, state:'connected', client}});
    expected.push(reportURL + 'connected/forwardpair');
    port.onmessage({data:{...data, instance:randomUUID()}});
  }
  channel.onmessage({data});
  port.onmessage({data:{...data, state:'failed'}});
  port.onmessage({data:{...data, kind:'other'}});
  assert.deepEqual(reports, expected);
  port.onmessage({data});
  assert.deepEqual(reports, [...expected, reportURL + (after ? 'accepted/' : 'received/') + kind]);
}

async function checkWorker() {
  for (const kind of ['dedicated', 'shared', 'service', 'forward', 'forwardshared', 'forwardpair', 'after']) {
    await scenario(kind);
  }
}

async function checkForwarding() {
  await exerciseAfter(2, 0, 204, 'empty');
  await exerciseAfter(2, 1, 204, 'present');
  await exerciseAfter(0, 0, 204, 'unknown');
  await exerciseAfter(2, undefined, 204, 'unknown');
  await exerciseAfter(2, 0, 409, 'failed');
  await exercisePage('after', owner + 'relayafter.js', true);
  await exercisePage('after', owner + 'relayafter.js', false);
  for (const [kind, script] of [['forward', 'relay.js'], ['forwardshared', 'relayshared.js'],
                                ['forwardpair', 'relaypair.js']]) {
    exerciseRelay(kind, owner + script);
    await exercisePage(kind, owner + script, true);
    await exercisePage(kind, owner + script, false);
    if (kind === 'forwardpair') await exercisePage(kind, owner + script, true, true);
  }
}

const checks = new Map([['worker', checkWorker], ['forward', checkForwarding]]);
const check = checks.get(process.argv[2]);
assert.ok(check, 'choose worker or forward');
check().catch(error => { console.error(error); process.exitCode = 1; });
