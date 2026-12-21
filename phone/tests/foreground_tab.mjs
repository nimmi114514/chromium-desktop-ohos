import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const motion = read('PhoneMotion');
const browser = read('PhoneBrowser');
const methods = ['selectNewTab', 'runShortcut'].map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start);
  return browser.slice(start, end + 4);
});
const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' + methods.join('\n') + '\n})'));
const start = motion.indexOf('export struct PhoneForegroundTab');
const component = motion.slice(start, motion.indexOf('\n  build()', start))
    .replace('export struct', 'class').replace(/@(?:State|Prop|Watch\('reveal'\)) /g, '');
const spring = {};

function scene(overrides = {}) {
  const page = { x:0, y:40, width:360, height:640, bottomControls:80 };
  const frames = [], animations = [], selections = [];
  const tab = Object.assign(new Browser(), {
    shortcutAction:'打开新的标签页', activeId:7, privateMode:false, pageBounds:() => page,
    switchMode:incognito => selections.push(incognito)
  }, overrides);
  let timeout, delay;
  const View = runInNewContext(stripTypeScriptTypes('(' + component + '})'), {
    PhoneMotionFrame:class { constructor(fn) { this.run = fn; } }, Color:{Transparent:0},
    settingsPageSpring:spring, setTimeout(fn, ms) { timeout = fn; delay = ms; }, clearTimeout() { timeout = undefined; }
  });
  const view = Object.assign(new View(), {
    select:() => tab.selectNewTab(), finish:() => { tab.openingTab = undefined; },
    getUIContext:() => ({
      postFrameCallback(frame) { frames.push(frame); },
      animateTo(options, apply) { animations.push(options); apply(); }
    })
  });
  tab.runShortcut();
  if (tab.openingTab) { view.aboutToAppear(); }
  return {tab, view, frames, animations, selections, delay:() => delay, expire:() => timeout?.()};
}

test('toolbar plus keeps the page visible until expansion, then waits for home to fade', () => {
  for (const privateMode of [true, false]) {
    const {tab, view, frames, animations, selections} = scene({privateMode});
    tab.runShortcut();
    frames[0].run();
    assert.deepEqual(selections, []);
    assert.equal(animations[0].curve, spring);
    animations[0].onFinish();
    animations[0].onFinish();
    assert.deepEqual(selections, [privateMode]);
    assert.equal(animations.length, 1);
    view.ready = true;
    view.reveal();
    assert.equal(animations[1].curve, spring);
    animations[1].onFinish();
    assert.equal(tab.openingTab, undefined);
  }
});

test('interruption or a changed source cannot open a late tab', () => {
  const first = scene();
  first.view.aboutToDisappear();
  first.frames[0].run();
  assert.equal(first.animations.length, 0);
  const next = scene();
  next.frames[0].run();
  next.tab.activeId = 8;
  next.animations[0].onFinish();
  next.expire();
  assert.deepEqual(next.selections, []);
  assert.equal(next.tab.openingTab, undefined);
});

test('tablet and unmeasured toolbar retain the immediate action', () => {
  for (const overrides of [{largeScreen:true}, {pageBounds:() => undefined}]) {
    const {frames, selections} = scene(overrides);
    assert.deepEqual(selections, [false]);
    assert.equal(frames.length, 0);
  }
});

test('select at coverage without waiting for the spring tail, even when the new tab arrives synchronously', () => {
  const {tab, view, frames, animations, selections, expire, delay} = scene();
  frames[0].run();
  view.select = () => { tab.selectNewTab(); view.ready = true; view.reveal(); };
  assert.equal(delay(), 240);
  expire();
  assert.equal(animations.length, 2);
  assert.equal(delay(), 1500);
  animations[0].onFinish();
  assert.deepEqual(selections, [false]);
  assert.equal(animations.length, 2);
  animations[1].onFinish();
  assert.equal(tab.openingTab, undefined);
});

test('leaving the page during expansion cancels both handoff paths', () => {
  const {view, frames, animations, selections, expire} = scene();
  frames[0].run();
  view.aboutToDisappear();
  expire();
  animations[0].onFinish();
  assert.deepEqual(selections, []);
});
