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

function receiver(startVibration, isSupportEffectSync = () => true) {
  return runInNewContext(source, { vibrator: {
    startVibration, isSupportEffectSync, HapticFeedback: { EFFECT_HARD: 'hard', EFFECT_SHARP: 'sharp' }
  }, PhoneMotionFrame:class { constructor(callback) { this.callback = callback; } } });
}

const visible = { pageVisible: true, activeId: 7, nativeScene: () => '', siteDialogQueue:[],
  getUIContext:() => ({postFrameCallback:frame => frame.callback()}) };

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
  assert.deepEqual(calls, Array(2).fill(['preset', 'haptic.long_press_light', 'touch']));
});

test('a link menu and its touch acknowledgement produce one medium pulse in either order', () => {
  const calls = [];
  const receive = receiver(async preset => calls.push(preset.effectId));
  let pending;
  const tab = {...visible, getUIContext:() => ({postFrameCallback:frame => { pending = frame.callback; }})};
  receive.call(tab, {hapticTab:7});
  tab.siteDialogQueue = [{tab:7,kind:'pageContext'}];
  pending();
  receive.call(tab, {hapticTab:7});
  pending();
  receive.call(tab, {hapticTab:7});
  tab.activeId = 8;
  pending();
  assert.deepEqual(calls, ['haptic.long_press_medium', 'haptic.long_press_medium']);
});

test('devices without scene presets use sharp/hard and cache capability checks', () => {
  const calls = [], queries = [];
  const receive = receiver(async preset => calls.push(preset.effectId), id => {
    queries.push(id);
    return id === 'hard' || id === 'sharp';
  });
  receive.call(visible, {hapticTab:7, hapticTick:true});
  receive.call(visible, {hapticTab:7, hapticTick:true});
  receive.call({...visible,siteDialogQueue:[{tab:7,kind:'pageContext'}]}, {hapticTab:7});
  assert.deepEqual(calls, ['sharp','sharp','hard']);
  assert.deepEqual(queries, ['haptic.long_press_light','sharp','haptic.long_press_medium','hard']);
});

test('unsupported vibration never blocks the gesture or retries with a timed buzz', async () => {
  let count = 0;
  const attempt = () => {
    if (++count === 1) throw Error('unsupported device');
    return Promise.reject(Error('effect unavailable'));
  };
  const receive = receiver(attempt);
  receive.call(visible, {hapticTab:7});
  receive.call(visible, {hapticTab:7, hapticTick:true});
  receiver(attempt, () => false).call(visible, {hapticTab:7});
  receiver(attempt, () => { throw Error('no motor'); }).call(visible, {hapticTab:7});
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(count, 2);
});
