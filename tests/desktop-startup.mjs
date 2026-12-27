import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

function setup(fileIo) {
  const path = '../web_engine/src/main/ets/utils/BrowserStartupRequest.ts';
  const source = readFileSync(new URL(path, import.meta.url), 'utf8');
  const code = stripTypeScriptTypes(source.replace(/^import .*;$/gm, '').replaceAll('export ', ''), { mode: 'transform' });
  const timers = new Map();
  let now = 0, serial = 0;
  const Request = runInNewContext(code + '\nBrowserStartupRequest', {
    fileIo, LogUtil: { info() {} },
    systemDateTime: { getUptime: () => now, TimeType: { STARTUP: 0 } },
    setTimeout(callback, delay) {
      assert.ok(delay > 0);
      timers.set(++serial, { callback, due: now + delay });
      return serial;
    },
    clearTimeout(id) { timers.delete(id); }
  });
  function advance(milliseconds) {
    const until = now + milliseconds;
    for (;;) {
      const next = [...timers.entries()].sort((a,b) => a[1].due - b[1].due)[0];
      if (!next || next[1].due > until) break;
      timers.delete(next[0]);
      now = next[1].due;
      next[1].callback();
    }
    now = until;
  }
  return { Request, timers, advance, clock: () => now };
}

test('a successful launch waits for its own first presentation and reveals only once', () => {
  const { Request } = setup();
  const seen = [];
  Request.onFirstFrame('browser1', () => seen.push(1));
  Request.onFirstFrame('browser2', () => seen.push(2));
  new Request().start('browser1', () => 0, () => {});
  assert.deepEqual(seen, []);
  const present = Request.revealWindow;
  present('browser2');
  present('browser2');
  assert.deepEqual(seen, [2]);
  present('browser1');
  assert.deepEqual(seen, [2, 1]);
});

test('tearing down a stage removes only that stage’s listener', () => {
  const { Request } = setup();
  const seen = [];
  const old = Request.onFirstFrame('browser1', () => seen.push(1));
  Request.onFirstFrame('browser1', () => seen.push(2));
  const other = Request.onFirstFrame('browser2', () => seen.push(3));
  old();
  other();
  Request.revealWindow('browser2');
  Request.revealWindow('browser1');
  assert.deepEqual(seen, [2]);
});

test('a brief busy owner or EAGAIN is invisible and leaves presentation in charge', () => {
  for (const busy of [341, -11]) {
    for (const release of [0, 1, 50, 115, 398, 401, 711, 1199, 1200]) {
      const {Request, timers, advance, clock} = setup();
      const seen = [];
      Request.onFirstFrame('one', () => seen.push('frame'));
      new Request().start('one', () => clock() >= release ? 0 : busy, state => seen.push([state, clock()]));
      advance(1500);
      const limit = release <= 400 ? 50 : 100;
      assert.deepEqual(seen, [[0, Math.ceil(release/limit)*limit]]);
      assert.equal(timers.size, 0);
      Request.revealWindow('one');
      assert.equal(seen[1], 'frame');
    }
  }
});

test('sustained contention reveals once, backs off and completes the same request', () => {
  const {Request, timers, advance, clock} = setup();
  const seen = [], attempts = [];
  Request.onFirstFrame('one', () => seen.push('frame'));
  new Request().start('one', () => {
    attempts.push(clock());
    return clock() >= 1950 ? 0 : (attempts.length % 2 ? 42 : -11);
  }, state => seen.push(state));
  advance(1199);
  assert.deepEqual(seen, []);
  advance(1);
  assert.deepEqual(seen, [1, 'frame']);
  advance(1600);
  assert.deepEqual(attempts.slice(-3), [1200, 1600, 2000]);
  assert.deepEqual(seen, [1, 'frame', 0]);
  assert.equal(timers.size, 0);
});

test('a cancelled or superseded retry cannot run a replacement request', () => {
  const {Request, timers, advance} = setup();
  const first = new Request();
  const seen = [];
  first.start('one', () => 10, state => seen.push(state));
  const stale = [...timers.values()][0].callback;
  first.start('one', () => 11, state => seen.push(state));
  new Request().start('two', () => 12, state => seen.push(state));
  assert.equal(timers.size, 2);
  stale();
  assert.equal(timers.size, 2);
  Request.cancelWindow('two');
  new Request().start('one', () => 0, state => seen.push(state));
  advance(2400);
  assert.deepEqual(seen, [0]);
  assert.equal(timers.size, 0);
});

test('a real error during handoff reveals immediately, with manual retry still usable', () => {
  const {Request, timers, advance} = setup();
  const seen = [], results = [-11, -22, 0];
  Request.onFirstFrame('one', () => seen.push('frame'));
  const request = new Request();
  request.start('one', () => results.shift(), state => seen.push(state));
  advance(50);
  assert.deepEqual(seen, [2, 'frame']);
  assert.equal(timers.size, 0);
  request.retry();
  assert.deepEqual(seen, [2, 'frame', 0]);
});

test('a late timer checks the owner again before showing the notice', () => {
  const {Request, timers, advance} = setup();
  const seen = [];
  let free = false;
  new Request().start('one', () => free ? 0 : 30, state => seen.push(state));
  const callback = [...timers.values()][0].callback;
  timers.clear();
  advance(3000);
  free = true;
  callback();
  assert.deepEqual(seen, [0]);
  assert.equal(timers.size, 0);
});

test('an exception reveals the retry UI without waiting for a browser frame', () => {
  const { Request, timers } = setup();
  let revealed = false;
  Request.onFirstFrame('browser1', () => { revealed = true; });
  new Request().start('browser1', () => { throw new Error('startup failed'); }, () => {});
  assert.equal(revealed, true);
  assert.equal(timers.size, 0);
});

function watchable(onStart = () => {}) {
  const watches = [];
  const env = setup({
    createWatcher(path, mask, signal) {
      const watch = {
        path, mask, signal, stops: 0,
        start() { onStart(); },
        stop() { this.stops++; }
      };
      watches.push(watch);
      return watch;
    }
  });
  return { ...env, watches };
}

test('a close wakes all pending windows before the next poll, once per window', () => {
  const {Request, watches, advance, timers, clock} = watchable();
  const seen = [];
  let free = false;
  new Request().start('ready', () => 0, () => {});
  assert.equal(watches.length, 0);
  for (const id of ['one', 'two']) {
    new Request().start(id, () => free ? 0 : 123, state => seen.push([id, state, clock()]));
  }
  assert.equal(watches.length, 1);
  const [watch] = watches;
  assert.equal(watch.path, '/data/storage/el2/base/files/OHOSBrowserProfile.lock');
  assert.equal(watch.mask, 8);
  advance(817);
  free = true;
  watch.signal();
  watch.signal();
  assert.deepEqual(seen, [['one', 0, 817], ['two', 0, 817]]);
  assert.equal(watch.stops, 1);
  assert.equal(timers.size, 0);
});

test('owner release while registering the watch is caught by an immediate recheck', () => {
  let free = false;
  const {Request, watches, timers} = watchable(() => { free = true; });
  const seen = [];
  new Request().start('one', () => free ? 0 : -11, state => seen.push(state));
  assert.deepEqual(seen, [0]);
  assert.equal(watches[0].stops, 1);
  assert.equal(timers.size, 0);
});

test('false notifications cannot spin, admit a busy owner or delay the notice', () => {
  const {Request, watches, advance, timers, clock} = watchable();
  let calls = 0, result = 111;
  const seen = [];
  new Request().start('one', () => { calls++; return result; }, state => seen.push([state, clock()]));
  const [watch] = watches;
  advance(1199);
  const previous = calls;
  for (let i = 0; i < 100; i++) watch.signal();
  assert.equal(calls, previous + 1);
  assert.deepEqual(seen, []);
  advance(1);
  assert.deepEqual(seen, [[1, 1200]]);
  advance(37);
  result = 0;
  watch.signal();
  assert.deepEqual(seen, [[1, 1200], [0, 1237]]);
  assert.equal(timers.size, 0);
});

test('closing windows, replacement and errors invalidate queued file notifications', () => {
  const {Request, watches, timers} = watchable();
  const seen = [];
  const first = new Request();
  first.start('one', () => 123, state => seen.push(state));
  new Request().start('two', () => 123, state => seen.push(state));
  first.cancel();
  assert.equal(watches[0].stops, 0);
  Request.cancelWindow('two');
  assert.equal(watches[0].stops, 1);
  let result = 222;
  first.start('one', () => result, state => seen.push(state));
  result = -22;
  watches[0].signal();
  assert.deepEqual(seen, []);
  watches[1].signal();
  assert.deepEqual(seen, [2]);
  assert.equal(timers.size, 0);
  assert.equal(watches[1].stops, 1);
  result = 0;
  first.retry();
  assert.deepEqual(seen, [2, 0]);
});

test('a failed watcher or a lost event keeps the nonblocking timer fallback', () => {
  for (const fail of [false, true]) {
    const {Request, watches, advance, timers, clock} = watchable(() => {
      if (fail) throw new Error('unavailable');
    });
    const seen = [];
    new Request().start('one', () => clock() > 127 ? 0 : 444, state => seen.push([state, clock()]));
    advance(300);
    assert.deepEqual(seen, [[0, 150]]);
    assert.equal(watches[0].stops, 1);
    assert.equal(timers.size, 0);
  }
});
