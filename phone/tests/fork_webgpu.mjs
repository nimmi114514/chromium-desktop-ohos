import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import {runInNewContext} from 'node:vm';

const html = readFileSync(new URL('../experiments/phone_fork/bench/webgpu-check.html', import.meta.url), 'utf8');
const script = html.match(/<script>([\s\S]+?)<\/script>/)[1];

async function run({secure = true, failure} = {}) {
  const window = {isSecureContext: secure};
  const completion = Promise.withResolvers();
  const resources = {buffers: 0, destroyed: 0, deviceDestroyed: 0, unmapped: 0};
  const gpuLate = Promise.withResolvers();
  const device = {
    createBuffer({size}) {
      assert.equal(size, 8);
      ++resources.buffers;
      return {
        bytes: new Uint8Array(size),
        async mapAsync(mode) {
          assert.equal(mode, 1);
          if (failure === 'operation') throw new Error('Map failed');
          if (failure === 'timeout') return gpuLate.promise;
        },
        getMappedRange() { return this.bytes.buffer; },
        unmap() { ++resources.unmapped; },
        destroy() { ++resources.destroyed; }
      };
    },
    queue: {
      writeBuffer(target, offset, data) { target.bytes.set(data, offset); },
      submit(commands) { commands.forEach(command => command()); }
    },
    createCommandEncoder() {
      let copy;
      return {
        copyBufferToBuffer(from, fromOffset, to, toOffset, size) {
          copy = () => {
            to.bytes.set(from.bytes.subarray(fromOffset, fromOffset + size), toOffset);
            if (failure === 'mismatch') to.bytes[0] ^= 1;
          };
        },
        finish() { return copy; }
      };
    },
    destroy() { ++resources.deviceDestroyed; }
  };
  const gpu = failure === 'api' ? undefined : {
    async requestAdapter() {
      if (failure === 'adapter') return null;
      if (failure === 'adapter_failed') throw new Error('Adapter failed');
      return {
        async requestDevice() {
          if (failure === 'device') throw new Error('Device failed');
          if (failure === 'late_device') return gpuLate.promise;
          return device;
        }
      };
    }
  };
  runInNewContext(script, {
    window,
    navigator: {gpu},
    GPUBufferUsage: {COPY_SRC: 1, COPY_DST: 2, MAP_READ: 4},
    GPUMapMode: {READ: 1},
    document: {querySelector: () => ({set textContent(value) {completion.resolve(value);}})},
    setTimeout(fn, delay) {
      assert.equal(delay, 8000);
      return setTimeout(fn, 1);
    },
    clearTimeout
  });
  await completion.promise;
  const result = JSON.parse(JSON.stringify(window.webgpuCheck));
  assert(result.done);
  if (failure === 'timeout' || failure === 'late_device') {
    gpuLate.resolve(device);
    await new Promise(setImmediate);
    assert.deepEqual(JSON.parse(JSON.stringify(window.webgpuCheck)), result);
  }
  return {result, resources};
}

test('copies three fixed samples and releases both buffers and device', async () => {
  assert.deepEqual(await run(), {
    result: {done: true, status: 'passed', roundsPassed: 3},
    resources: {buffers: 2, destroyed: 2, deviceDestroyed: 1, unmapped: 3}
  });
});

test('prerequisites and initialization failures have separate results', async () => {
  for (const [failure, status] of [
    ['api', 'api_unavailable'],
    ['adapter', 'adapter_unavailable'],
    ['adapter_failed', 'adapter_failed'],
    ['device', 'device_failed']
  ]) {
    const result = await run({failure});
    assert.equal(result.result.status, status);
    assert.equal(result.resources.buffers, 0);
  }
  assert.equal((await run({secure: false})).result.status, 'insecure_context');
});

test('mismatch, operation failure and timeout all release resources', async () => {
  for (const [failure, status, unmapped] of [
    ['mismatch', 'readback_mismatch', 1],
    ['operation', 'operation_failed', 0],
    ['timeout', 'timeout', 0]
  ]) {
    assert.deepEqual(await run({failure}), {
      result: {done: true, status, roundsPassed: 0},
      resources: {buffers: 2, destroyed: 2, deviceDestroyed: 1, unmapped}
    });
  }
});

test('a device delivered after timeout is released without allocating buffers', async () => {
  assert.deepEqual(await run({failure: 'late_device'}), {
    result: {done: true, status: 'timeout', roundsPassed: 0},
    resources: {buffers: 0, destroyed: 0, deviceDestroyed: 1, unmapped: 0}
  });
});
