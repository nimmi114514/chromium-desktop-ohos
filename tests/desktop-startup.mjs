import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

function setup() {
  const path = '../web_engine/src/main/ets/utils/BrowserStartupRequest.ts';
  const source = readFileSync(new URL(path, import.meta.url), 'utf8');
  const code = stripTypeScriptTypes(source.replace(/^import .*;$/gm, '').replaceAll('export ', ''), { mode: 'transform' });
  const timers = new Map();
  let now = 0, serial = 0;
  const Request = runInNewContext(code + '\nBrowserStartupRequest', {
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
