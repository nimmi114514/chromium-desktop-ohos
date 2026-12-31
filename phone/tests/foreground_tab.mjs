import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const motion = read('PhoneMotion');
const browser = read('PhoneBrowser');
function browserMethod(name) {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start);
  return browser.slice(start, end + 4);
}
const methods = ['selectNewTab', 'runShortcut'].map(browserMethod);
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

const hubMethods = ['animateTab', 'resetTabMotion', 'applyViewportState', 'presentRegular'].map(browserMethod).join('\n');

test('grid selects before exit animation except when changing models or finishing old-tab actions', () => {
  const methods = ['hubCommand', 'changeModel', 'chromiumPrivate'].map(browserMethod).join('\n');
  const Grid = runInNewContext(stripTypeScriptTypes('(class Grid { ' + methods + ' })'));
  for (const state of [{}, {privateMode:true}, {finding:true}, {editing:true}]) {
    const events = [];
    const view = Object.assign(new Grid(), {
      privateMode:false, ...state, hubPrivate:false, tabSheet:true, regularState:{}, visitedManagers:new Set(),
      expandTab() { events.push('expand'); this.hubFlying = true; }, resetToolbarSwipe() {}, resetImagePreview() {},
      leavePageFullscreen() { return false; }, clearPrivateSelection() {}, dismissSiteDialogs() {},
      stopEditing() {}, endFind() {}, updateWebPull() {}, dismissPageAction() {}, stopPrivateFill() {}, syncBarColors() {},
      ensureThemeColors() {}, requestProviderLogo() {}, presentRegular() { events.push('present'); },
      send(cmd, id) { events.push(cmd + (id ?? '')); }
    });
    view.hubCommand({command:'select', ids:[7]});
    assert.equal(view.privateMode, false);
    assert.equal(view.tabSheet, false);
    assert.deepEqual(events, state.privateMode ? ['expand', 'present', 'select7'] :
      state.finding || state.editing ? ['expand', 'select7'] : ['select7', 'expand']);
  }
});

function hubScene(entering = false, overrides = {}, withTile = true) {
  const page = {x:0, y:80, width:360, height:640, bottomControls:0};
  const tile = {x:12, y:90, width:160, height:200};
  const frames = [], animations = [], timers = [];
  const Hub = runInNewContext(stripTypeScriptTypes('(class Hub {\n' + hubMethods + '\n})'), {
    PhoneMotionFrame:class { constructor(fn) { this.run = fn; } },
    settingsPageSpring:spring,
    sameTabBounds:(a, b) => a === b,
    setTimeout(fn, ms) { return timers.push({fn, ms}); },
    clearTimeout(id) { if (timers[id - 1]) timers[id - 1].cancelled = true; }
  });
  let resets = 0;
  const tab = Object.assign(new Hub(), {
    activeId:7, hubRun:0, tabSheet:entering, largeScreen:false, hubPrivate:false, privateMode:false,
    flightTab:{id:7, url:'https://example.test/'}, flightPreview:{source:'preview'},
    regularTabs:[], visitedManagers:new Set(), isStart:() => false, nativeScene:() => '',
    trackExternalFile() {}, dismissSiteDialogs() {}, updateWebPull() {}, endHomePull() {},
    updateNavigation() {}, updateContinuation() {}, updateNativeTabs() {}, watchBookmark() {},
    requestDiscover() {}, syncToolbarInset() {}, advanceImageFlight() {},
    thumbnailBounds:() => tile,
    resetTabMotion() { ++resets; Hub.prototype.resetTabMotion.call(this); },
    getUIContext:() => ({
      postFrameCallback(frame) { frames.push(frame); },
      animateTo(options, apply) { animations.push(options); apply(); }
    })
  }, overrides);
  tab.animateTab(entering, page, withTile ? tile : undefined);
  assert.equal(tab.hubBounds, withTile ? (entering ? page : tile) : undefined);
  frames.shift().run();
  assert.equal(animations.length, 0);
  assert.equal(timers.length, 0);
  frames.shift().run();
  if (animations.length) { assert.equal(animations[0].curve, spring); }
  assert.equal(tab.hubBounds, withTile ? (entering ? tile : page) : undefined);
  return {tab, page, tile, frames, animations, timers, resets:() => resets};
}

test('entering the grid keeps the startup preview until the tab is hidden', () => {
  assert.doesNotMatch(browserMethod('showTabs'), /clearPaint\(/);
  for (const withTile of [true, false]) {
    const paint = {tab:7, key:'b'};
    const {tab, animations} = hubScene(true, {paint, clearPaint() { this.paint = undefined; }}, withTile);
    assert.equal(tab.paint, paint);
    animations[0].onFinish();
    assert.equal(tab.paint, undefined);
  }
});

test('interrupted grid entry never releases the next player', () => {
  for (const change of [{hubRun:2}, {tabSheet:false}, {activeId:8}, {paint:{tab:7, key:'new'}}]) {
    const {tab, animations} = hubScene(true, {
      paint:{tab:7, key:'b'}, clearPaint() { assert.fail('stale entry'); }
    });
    Object.assign(tab, change);
    animations[0].onFinish();
  }
});

test('expanding an active tab drops the preview once at coverage or spring completion', () => {
  for (const coverageFirst of [true, false]) {
    const {tab, animations, timers, resets} = hubScene();
    assert.deepEqual(timers.map(t => t.ms), [325]);
    const finish = animations[0].onFinish;
    const cover = timers[0].fn;
    assert.equal(tab.hubFlying, true);
    assert.equal(resets(), 0);
    (coverageFirst ? cover : finish)();
    assert.equal(resets(), 1);
    assert.equal(tab.hubFlying, false);
    assert.equal(tab.flightTab, undefined);
    assert.equal(tab.flightPreview, undefined);
    // Exercise even a timer callback that was already queued during cancellation.
    (coverageFirst ? finish : cover)();
    assert.equal(resets(), 1);
  }
});

test('late coverage and completion cannot remove the next tab animation', () => {
  const {tab, page, tile, frames, animations, timers, resets} = hubScene();
  const stale = timers[0].fn;
  // Repeat the same transition so checking just the tab ID cannot pass.
  const next = tab.flightTab;
  tab.animateTab(false, page, tile);
  frames.shift().run();
  frames.shift().run();
  stale();
  animations[0].onFinish();
  assert.equal(tab.flightTab, next);
  assert.equal(tab.hubFlying, true);
  assert.equal(resets(), 0);
  animations[1].onFinish();
  assert.equal(resets(), 1);
});

test('entering the grid and switching private tabs retain the spring completion', () => {
  for (const [entering, state] of [[true, {}], [false, {hubPrivate:true, privateMode:true}]]) {
    const {tab, timers, animations, resets} = hubScene(entering, state);
    assert.equal(timers.length, 0);
    assert.equal(tab.hubFlying, true);
    animations[0].onFinish();
    assert.equal(tab.hubFlying, false);
    assert.equal(resets(), entering ? 0 : 1);
  }
});

test('a slide or fade without a flying tile keeps the grid opaque until the selection', () => {
  for (const largeScreen of [true, false]) {
    for (const delayed of [false, true]) {
      const {tab, timers, animations, resets} =
        hubScene(false, {largeScreen, activeId:delayed ? 3 : 7}, false);
      const next = tab.hubSelection;
      assert.equal(next.id, 7);
      assert.equal(tab.flightTab, undefined);
      if (delayed) {
        assert.equal(tab.hubOpacity, 1);
        assert.equal(animations.length, 0);
        assert.deepEqual(timers.map(t => t.ms), [800]);
        tab.presentRegular({tabs:[next], active:0});
        tab.presentRegular({tabs:[next], active:0});
        timers[0].fn();
        assert.equal(resets(), 0);
      }
      assert.equal(animations.length, 1);
      assert.equal(animations[0].curve, spring);
      assert.equal(tab.hubOpacity, 0);
      assert.equal(timers.at(-1).ms, largeScreen ? 300 : 325);
      timers.at(-1).fn();
      assert.equal(resets(), 1);
      assert.equal(tab.hubSelection, undefined);
      animations[0].onFinish();
      assert.equal(resets(), 1);
    }
  }
});

test('an interrupted or timed out selection cannot restart the hidden grid', () => {
  for (const interrupt of [false, true]) {
    const {tab, timers, animations, resets} = hubScene(false, {activeId:3}, false);
    const next = tab.hubSelection;
    if (interrupt) { tab.resetTabMotion(); }
    timers[0].fn();
    assert.equal(resets(), 1);
    assert.equal(tab.pendingHubPlay, undefined);
    tab.presentRegular({tabs:[next], active:0});
    assert.equal(animations.length, 0);
  }
});

test('switching from private to a different regular tab keeps the regular tile', () => {
  const {tab} = hubScene(false, {activeId:1});
  const target = tab.hubSelection;
  const previous = {id:3, url:'https://example.test/previous'};
  tab.presentRegular({tabs:[previous, target], active:0}, true);
  assert.equal(tab.activeId, 3);
  assert.equal(tab.hubSelection, target);
  tab.presentRegular({tabs:[previous, target], active:1});
  assert.equal(tab.activeId, 7);
  assert.equal(tab.hubSelection, target);
});

test('a stale grid bitmap cannot cover another tab or a redirected document', () => {
  for (const change of ['closed', 'redirected', 'different key', 'superseded']) {
    const {tab, timers, animations, resets} = hubScene(false, {activeId:3});
    const selected = {...tab.flightTab};
    const previous = {id:3, url:'https://example.test/previous'};
    tab.presentRegular({tabs:[previous, selected], active:0});
    assert.equal(resets(), 0);
    if (change === 'redirected') { selected.url += 'redirect'; }
    if (change === 'different key') { selected.previewKey = 'new'; }
    if (change === 'superseded') { previous.id = 9; }
    tab.presentRegular({tabs:change === 'closed' ? [previous] : [previous, selected], active:0});
    assert.equal(resets(), 1);
    assert.equal(tab.flightPreview, undefined);
    timers[0].fn();
    animations[0].onFinish();
    assert.equal(resets(), 1);
  }
});

test('spring completion and coverage share one deadline when selection never arrives', () => {
  for (const coverageFirst of [true, false]) {
    const {tab, timers, animations, resets} = hubScene();
    tab.activeId = 8;
    const finish = animations[0].onFinish;
    const cover = timers[0].fn;
    (coverageFirst ? cover : finish)();
    (coverageFirst ? finish : cover)();
    assert.equal(tab.hubFlying, true);
    assert.equal(tab.flightTab.id, 7);
    assert.equal(resets(), 0);
    assert.deepEqual(timers.map(t => t.ms), [325, 800]);
    timers[1].fn();
    assert.equal(tab.hubFlying, false);
    assert.equal(resets(), 1);
  }
});

test('the second completion cannot bypass the selected viewport presentation', () => {
  for (const coverageFirst of [true, false]) {
    const {tab, timers, animations, frames, resets} = hubScene(false, {activeId:3});
    const finish = animations[0].onFinish;
    const cover = timers[0].fn;
    (coverageFirst ? cover : finish)();
    assert.equal(resets(), 0);
    const selected = {tabs:[tab.flightTab], active:0};
    tab.presentRegular(selected);
    tab.presentRegular(selected);
    assert.equal(frames.length, 1);
    frames.shift().run();
    (coverageFirst ? finish : cover)();
    assert.equal(resets(), 0);
    frames.shift().run();
    assert.equal(resets(), 1);
    timers[1].fn();
    assert.equal(resets(), 1);
  }
});

test('the grid deadline handles a lost frame but cannot remove a newer animation', () => {
  const {tab, page, tile, timers, frames, resets} = hubScene(false, {activeId:3});
  timers[0].fn();
  const next = tab.flightTab;
  tab.presentRegular({tabs:[next], active:0});
  frames.shift().run();
  timers[1].fn();
  assert.equal(resets(), 1);
  tab.flightTab = next;
  tab.animateTab(false, page, tile);
  frames.shift().run();
  timers[1].fn();
  assert.equal(tab.hubFlying, true);
  assert.equal(resets(), 1);
});

test('a late grid frame cannot tear down a different tab or mode', () => {
  for (const change of [{privateMode:true}, {tabSheet:true}, {activeId:9}, {hubRun:4}]) {
    const {tab, timers, frames, resets} = hubScene(false, {activeId:3});
    timers[0].fn();
    tab.presentRegular({tabs:[tab.flightTab], active:0});
    frames.shift().run();
    Object.assign(tab, change);
    frames.shift().run();
    assert.equal(resets(), 0);
  }
});
