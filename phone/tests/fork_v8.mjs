// Run with node --test phone/tests/fork_v8.mjs. The phone checks real Canvas;
// this harness provides its two pixels and runs the worker on a separate thread.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import {runInNewContext} from 'node:vm';
import {Worker as Thread} from 'node:worker_threads';

const html = readFileSync(new URL('../experiments/phone_fork/bench/v8-check.html', import.meta.url), 'utf8');
const script = html.match(/<script>([\s\S]+?)<\/script>/)[1];

async function run({wasm = globalThis.WebAssembly, noWasm = false, silent = false,
                    refuse = false, canvas = true} = {}) {
  const window = {};
  const done = Promise.withResolvers();
  const document = {
    createElement: () => ({getContext: () => canvas ? {
      fillRect() {},
      getImageData: () => ({data:Uint8ClampedArray.of(255, 0, 0, 255, 0, 0, 0, 0)})
    } : null}),
    querySelector: () => ({set textContent(value) {done.resolve(value);}})
  };
  let thread, revoked = false;
  class Worker {
    constructor(source) {
      if (refuse) throw new Error('Worker unavailable');
      if (silent) return;
      thread = new Thread(`
        const {parentPort} = require('node:worker_threads');
        globalThis.postMessage = (value, transfer) => parentPort.postMessage(value, transfer);
        parentPort.on('message', data => onmessage({data}));
        ${source}
      `, {eval:true});
      thread.on('message', data => this.onmessage({data}));
      thread.on('error', () => this.onerror());
    }
    postMessage(value, transfer) {thread?.postMessage(value, transfer);}
    terminate() {thread?.terminate();}
  }
  runInNewContext(script, {
    window, document, Worker, WebAssembly:noWasm ? undefined : wasm,
    Blob:class {constructor([source]) {this.source = source;}},
    URL:{createObjectURL:blob => blob.source, revokeObjectURL:() => {revoked = true;}},
    clearTimeout, setTimeout:(fn, ms) => setTimeout(fn, silent ? 1 : ms)
  });
  await done.promise;
  assert(revoked);
  assert.equal(window.v8Check.done, true);
  return JSON.parse(JSON.stringify(window.v8Check));
}

test('small V8 checks and transferred ArrayBuffer round trip', async () => {
  assert.deepEqual(await run(), {
    done:true, ok:true, timedOut:false, bytes:true, objects:true, floats:true,
    worker:true, wasm:typeof WebAssembly === 'undefined' ? 0 : 1, intl:true, canvas:true
  });
});

test('unavailable Wasm is distinct from a failed operation', async () => {
  const skipped = await run({noWasm:true});
  assert.equal(skipped.wasm, 0);
  assert(skipped.ok);
  const broken = await run({wasm:{}});
  assert.equal(broken.wasm, 2);
  assert(!broken.ok);
});

test('missing worker replies, launch errors and absent Canvas finish with a failure', async () => {
  const timed = await run({silent:true});
  assert(timed.timedOut && !timed.ok && !timed.worker);
  const failed = await run({refuse:true});
  assert(!failed.timedOut && !failed.ok && !failed.worker);
  const missing = await run({canvas:false});
  assert(!missing.ok && !missing.canvas && missing.worker);
});
