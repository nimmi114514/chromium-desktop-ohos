import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const haptics = read('PhoneHaptics').replace(/^import .*$/gm, '').replace('export ', '');
const browser = read('PhoneBrowser');
const handler = browser.match(/if \(state\.hapticTab !== undefined\) \{[\s\S]+?\n      \}/)[0];
const source = stripTypeScriptTypes(haptics + '\n(function(state) { ' + handler + ' })');

function receiver(startVibration) {
  return runInNewContext(source, { vibrator: {
    startVibration, HapticFeedback: { EFFECT_HARD: 'confirm', EFFECT_SOFT: 'tick' }
  } });
}

const visible = { pageVisible: true, activeId: 7, nativeScene: () => '' };

test('only the visible regular web tab can deliver a renderer gesture', () => {
  const calls = [];
  const receive = receiver(async (preset, options) => {
    calls.push([preset.type, preset.effectId, options.usage]);
  });
  for (const blocked of [{pageVisible:false}, {activeId:8}, {privateMode:true}, {tabSheet:true},
    {editing:true}, {library:'history'}, {showStartPage:true}, {nativeScene:() => 'downloads'}]) {
    receive.call({...visible, ...blocked}, {hapticTab:7});
  }
  receive.call(visible, {pullTab:7, pullDistance:68});
  receive.call(visible, {hapticTab:7, hapticTick:false});
  receive.call(visible, {hapticTab:7, hapticTick:true});
  assert.deepEqual(calls, [['preset', 'confirm', 'touch'], ['preset', 'tick', 'touch']]);
});

test('unsupported vibration never blocks the gesture or retries with a timed buzz', async () => {
  let count = 0;
  const receive = receiver(() => {
    if (++count === 1) throw Error('unsupported device');
    return Promise.reject(Error('effect unavailable'));
  });
  receive.call(visible, {hapticTab:7});
  receive.call(visible, {hapticTab:7, hapticTick:true});
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(count, 2);
});
