import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

function setup() {
  const path = '../web_engine/src/main/ets/adapter/RunningLockAdapter.ets';
  const source = readFileSync(new URL(path, import.meta.url), 'utf8')
    .replace(/^import .*;$/gm, '').replace(/^\s*@\w+(\(\))?$/gm, '')
    .replace('@inject(ContextAdapter) ', '').replace('export ', '');
  const Adapter = runInNewContext(stripTypeScriptTypes(source) + '\nRunningLockAdapter', {
    BaseAdapter: class {}, LogUtil: { error() {} }
  });
  const calls = [];
  const context = { getActiveProxy: () => ({ getWindow: () => context.target }),
    target: { async setWindowKeepScreenOn(value) { calls.push(value); } } };
  return { lock: new Adapter(context), context, calls };
}

test('a secondary video can pause while the primary video keeps the display awake', async () => {
  const { lock, calls } = setup();
  lock.start();
  lock.start();
  lock.stop();
  await lock.updates;
  assert.deepEqual(calls, [true]);
  lock.stop();
  lock.stop();
  await lock.updates;
  assert.deepEqual(calls, [true, false]);
});

test('release the original window after focus changes and serialize a new request', async () => {
  const { lock, context, calls } = setup();
  let finish;
  context.target.setWindowKeepScreenOn = async value => {
    calls.push(value);
    if (value) await new Promise(resolve => { finish = resolve; });
  };
  lock.start();
  context.target = { async setWindowKeepScreenOn(value) { calls.push('new ' + value); } };
  lock.stop();
  lock.start();
  await Promise.resolve();
  assert.deepEqual(calls, [true]);
  finish();
  await lock.updates;
  assert.deepEqual(calls, [true, false, 'new true']);
  lock.stop();
  await lock.updates;
  assert.equal(calls.at(-1), 'new false');
});

test('a destroyed window does not block playback in the next window', async () => {
  const { lock, context, calls } = setup();
  const original = context.target;
  context.target = { async setWindowKeepScreenOn() { throw Error('destroyed'); } };
  lock.start();
  lock.stop();
  context.target = original;
  lock.start();
  lock.stop();
  await lock.updates;
  assert.deepEqual(calls, [true, false]);
});
