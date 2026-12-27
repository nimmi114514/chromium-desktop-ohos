import {strict as assert} from 'node:assert';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import {test} from 'node:test';
import {runInNewContext} from 'node:vm';

const source = readFileSync(new URL('../ets/PhonePreviewMemory.ets', import.meta.url), 'utf8')
  .replace(/^import .*;$/gm, '').replaceAll('export ', '');
const code = stripTypeScriptTypes(source + '\npreviewMemory;');

function setup() {
  const state = {now:100, available:1000000, reads:0, timers:new Map(), id:0};
  state.monitor = runInNewContext(code, {
    AbilityConstant:{MemoryLevel:{MEMORY_LEVEL_MODERATE:0, MEMORY_LEVEL_LOW:1, MEMORY_LEVEL_CRITICAL:2}},
    systemDateTime:{TimeType:{STARTUP:0}, getUptime:() => state.now},
    hidebug:{getSystemMemInfo() {
      state.reads++;
      if (!state.available) throw Error('unavailable');
      return {availableMem:BigInt(state.available)};
    }},
    setTimeout(action, ms) {
      assert.equal(ms,60000);
      state.timers.set(++state.id,action);
      return state.id;
    },
    clearTimeout:id => state.timers.delete(id)
  });
  state.tick = () => {
    assert.equal(state.timers.size,1);
    const [id,action] = state.timers.entries().next().value;
    state.timers.delete(id);
    state.now += 60000;
    action();
  };
  state.monitor.setForeground(true);
  return state;
}

test('UI hidden, LRU changes and low free RAM alone never initiate pressure', () => {
  const s = setup();
  s.available = 1;
  for (const level of [3,4,5,6,99]) s.monitor.notify(level);
  assert.equal(s.monitor.blocksCapture(),false);
  assert.equal(s.reads,0);
  assert.equal(s.timers.size,0);
});

test('foreground polling stops after recovery and backgrounding stops the timer', () => {
  for (const level of [0,1,2]) {
    const s = setup();
    s.monitor.notify(level);
    s.monitor.notify(3);
    s.available = 1040000;
    assert.equal(s.monitor.blocksCapture(),true);
    s.monitor.setForeground(false);
    assert.equal(s.timers.size,0);
    s.monitor.setForeground(true);
    s.available = 1100000;
    s.tick();
    assert.equal(s.timers.size,0);
    assert.equal(s.monitor.blocksCapture(),false);
  }
});

test('capture rechecks recovery immediately and foreground resumes after an old notice', () => {
  const s = setup();
  s.monitor.notify(2);
  s.available *= 2;
  assert.equal(s.monitor.blocksCapture(),false);
  assert.equal(s.timers.size,0);
  s.monitor.setForeground(false);
  s.monitor.notify(0);
  assert.equal(s.timers.size,0);
  s.now += 120000;
  s.monitor.setForeground(true);
  assert.equal(s.monitor.blocksCapture(),false);
});

test('repeated notifications extend protection without extra timers and stale alerts expire', () => {
  const s = setup();
  s.monitor.notify(0);
  s.tick();
  s.monitor.notify(2);
  s.tick();
  assert.equal(s.monitor.blocksCapture(),true);
  s.tick();
  assert.equal(s.monitor.blocksCapture(),false);
  assert.equal(s.timers.size,0);
  s.available = 0;
  s.monitor.notify(2);
  assert.equal(s.monitor.blocksCapture(),true);
  s.tick();
  assert.equal(s.monitor.blocksCapture(),false);
});
