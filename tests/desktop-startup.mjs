import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

function setup() {
  const path = '../web_engine/src/main/ets/utils/BrowserStartupRequest.ts';
  const source = readFileSync(new URL(path, import.meta.url), 'utf8');
  const code = stripTypeScriptTypes(source.replaceAll('export ', ''), { mode: 'transform' });
  const timers = new Map();
  const Request = runInNewContext(code + '\nBrowserStartupRequest', {
    setTimeout(callback, delay) {
      assert.equal(delay, 400);
      timers.set(1, callback);
      return 1;
    },
    clearTimeout(id) { timers.delete(id); }
  });
  return { Request, timers };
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

test('a profile conflict reveals the waiting notice and keeps the retry active', () => {
  const { Request, timers } = setup();
  let revealed = 0;
  let attempts = 0;
  Request.onFirstFrame('browser1', () => ++revealed);
  new Request().start('browser1', () => ++attempts === 1 ? -11 : 0, () => {});
  assert.equal(revealed, 1);
  timers.get(1)();
  assert.equal(attempts, 2);
  Request.revealWindow('browser1');
  assert.equal(revealed, 1);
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
