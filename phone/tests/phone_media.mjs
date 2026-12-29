import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const preview = read('PhoneImagePreview').split('@Component')[0]
  .replace(/^import .*$/gm, '').replace(/^export /gm, '');
const parseImage = runInNewContext(stripTypeScriptTypes(preview + '\nphoneImageContext'), {url:{URL}});

test('a preview uses the selected document image, never the enclosing link or a URL as pixels', () => {
  const pixels = 'data:image/jpeg;base64,/9j/2Q==';
  const address = 'https://images.example.test/path/hello%20world.jpg?q=2';
  assert.equal(parseImage(address, undefined), undefined);
  assert.equal(parseImage(address, address), undefined);
  assert.equal(parseImage('file:///tmp/a.jpg', pixels), undefined);
  assert.equal(parseImage('javascript:void(0)', pixels), undefined);
  const value = parseImage(address, pixels);
  assert.equal(value.url, address);
  assert.equal(value.title, 'hello world.jpg');
  assert.equal(value.host, 'images.example.test');
  assert.equal(value.source, pixels);
  assert.equal(value.secure, true);
});

test('delayed preview updates cannot cross dialogs, tabs, or browsing modes', () => {
  const handler = browser.match(/if \(state\.siteDialogUpdate !== undefined\) \{[\s\S]+?\n      \}/)[0];
  const receive = runInNewContext(stripTypeScriptTypes('(function(state){' + handler + '})'));
  const called = [];
  const model = {id:51, kind:'pageContext', tab:8, imageUrl:'https://img.test/p.jpg',
    updateImagePreview: source => called.push(source)};
  const normal = {siteDialogQueue:[model], activeId:8, pageVisible:true};
  const update = {siteDialogUpdate:51, imagePreviewData:'pixels'};
  for (const changed of [{siteDialogQueue:[]}, {activeId:10}, {pageVisible:false},
      {privateMode:true}, {tabSheet:true}, {library:'history'}]) {
    receive.call({...normal, ...changed}, update);
  }
  receive.call(normal, {...update, siteDialogUpdate:52});
  assert.deepEqual(called, []);
  receive.call(normal, update);
  assert.deepEqual(called, ['data:image/jpeg;base64,pixels']);
});

function privacyWindow() {
  const calls = [];
  const timers = new Map();
  let next = 0;
  let protectedWindow = false;
  const win = {
    getWindowProperties: () => ({isPrivacyMode:protectedWindow}),
    setWindowPrivacyMode: value => new Promise((resolve, reject) => {
      calls.push({value, succeed() { protectedWindow = value; resolve(); }, fail:reject});
    })
  };
  const methods = browser.slice(browser.indexOf('  private clearPrivacyTimer('),
    browser.indexOf('  private async syncBarColors('));
  const page = runInNewContext(stripTypeScriptTypes('new class { ' + methods + ' }'), {
    window:{findWindow:() => win}, privacyModeTimeoutMs:2500,
    setTimeout(fn, ms) { timers.set(++next, {fn, ms}); return next; },
    clearTimeout(id) { timers.delete(id); }
  });
  Object.assign(page, {getUIContext:() => ({getWindowName:() => 'test'}), privateMode:false,
    tabSheet:false, hubPrivate:false, privacyRequest:0, privacyTimer:-1, privacyReleaseTimer:-1,
    privacyPending:false, privacyProtected:false});
  return {page, calls, runTimers() {
    for (const [id, timer] of [...timers]) { timers.delete(id); timer.fn(); }
  }};
}

test('private overview and settings stay covered until native protection is ready', async () => {
  const {page, calls, runTimers} = privacyWindow();
  page.tabSheet = true;
  page.hubPrivate = true;
  page.updateWindowPrivacy();
  assert.equal(page.privacyProtected, false);
  assert.equal(calls[0].value, true);
  calls[0].succeed();
  await Promise.resolve();
  assert.equal(page.privacyProtected, true);
  Object.assign(page, {privateMode:true, tabSheet:false, library:'settings'});
  page.updateWindowPrivacy();
  page.privateMode = false;
  page.updateWindowPrivacy();
  page.privateMode = true;
  page.updateWindowPrivacy();
  runTimers();
  assert.equal(calls.length, 1);
  assert.equal(page.privacyProtected, true);
});

test('a pending disable finishes before re-enabling protection, including failure and retry', async () => {
  const {page, calls, runTimers} = privacyWindow();
  page.privateMode = true;
  page.updateWindowPrivacy();
  calls[0].succeed();
  await Promise.resolve();
  page.privateMode = false;
  page.updateWindowPrivacy();
  runTimers();
  assert.equal(calls[1].value, false);
  page.privateMode = true;
  page.updateWindowPrivacy();
  assert.equal(calls.length, 2);
  assert.equal(page.privacyProtected, false);
  calls[1].succeed();
  await Promise.resolve();
  assert.equal(calls[2].value, true);
  calls[2].fail({code:1});
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(page.privacyFailed, true);
  assert.equal(page.privacyProtected, false);
  page.updateWindowPrivacy(true);
  calls[3].succeed();
  await Promise.resolve();
  assert.equal(page.privacyProtected, true);
});

test('a swipe refreshes one normal tab snapshot and never captures a private tab', () => {
  const methods = browser.slice(browser.indexOf('  private captureToolbarOutgoingPreview('),
    browser.indexOf('  private toolbarDragAllowed('));
  const page = runInNewContext(stripTypeScriptTypes('new class { ' + methods + ' }'));
  const sent = [];
  Object.assign(page, {activeId:2, tabs:[{id:2, previewKey:'abc', url:'https://example.test/'}],
    isStart:() => false, send:(...args) => sent.push(args), privateMode:true});
  page.captureToolbarOutgoingPreview();
  assert.deepEqual(sent, []);
  page.privateMode = false;
  page.captureToolbarOutgoingPreview();
  page.captureToolbarOutgoingPreview();
  assert.deepEqual(sent, [['overview','2']]);
});

const swipeMethods = ['updateToolbarSwipePreview', 'dropToolbarSwipePreview', 'commitToolbarSwipe', 'revealToolbarSwipe',
  'resetToolbarSwipe', 'updateNavigation', 'updateRestorePreview', 'readLayout', 'startToolbarDrag',
  'moveToolbarDrag', 'endToolbarDrag', 'returnToolbarDrag', 'toolbarDragAllowed', 'adjacentTab'].map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return browser.slice(start, end + 4);
});
const swipeCode = stripTypeScriptTypes('new class { ' + swipeMethods.join('\n') + ' }');
const navigation = browser.match(/if \(state\.navigationTab !== undefined\) \{[\s\S]+?\n      \}/)[0];
const receive = runInNewContext(stripTypeScriptTypes('(function(state){' + navigation + '})'));

function toolbarSwipe(dx = -56, velocityX = 0, width = 390, lastDrag = dx) {
  // ArkUI timeout handles are numeric. Node's mocked handles cannot be
  // compared against -1, so keep that same contract while advancing time.
  const handles = [];
  const page = runInNewContext(swipeCode, {
    settingsPageSpring:{},
    setTimeout:(fn, ms) => handles.push(setTimeout(fn, ms)),
    clearTimeout:id => clearTimeout(handles[id - 1]),
    PhoneMotionFrame:class { constructor(run) { this.run = run; } }
  });
  const frames = [], calls = [];
  let finish;
  const ui = {
    animateTo(options, apply) { finish = options.onFinish; apply(); },
    postFrameCallback(frame) { frames.push(frame); }
  };
  const target = {id:2, previewKey:'page', url:'https://example.test/next'};
  const tabs = [{id:1, url:'https://example.test/first'}, target];
  Object.assign(page, {toolbarStartTab:1, activeId:1, tabs, regularTabs:tabs, currentUrl:tabs[0].url,
    adjacentTab:() => target, toolbarSwipeTabPreview:() => ({key:target.previewKey, url:target.url}),
    pageBounds:() => ({x:0,y:0,width,height:720}),
    toolbarSwipeRun:1, toolbarSwipeRevealTimer:-1, windowWidth:width,
    restorePreviewKey:'', restoringWebPage:false, isStart:() => false, getUIContext:() => ui,
    action:(cmd, id) => calls.push([cmd,id])});
  page.updateToolbarSwipePreview(lastDrag);
  page.commitToolbarSwipe(2, dx, velocityX);
  return {page, target, calls, frames, finish, progress:state => receive.call(page, state)};
}

test('a cancelled drag cannot expose a stale neighbour or select its replacement on release', () => {
  for (const cause of ['hide', 'fold', 'close', 'reorder', 'redirect', 'replace', 'other selection']) {
    const page = runInNewContext(swipeCode, {settingsPageSpring:{}, resistedDrag:x => x});
    const target = {id:2, previewKey:'b', url:'https://example.test/next'};
    const third = {id:3, url:'https://example.test/third'};
    const tabs = [{id:1, url:'https://example.test/first'}, target, third];
    const calls = [];
    Object.assign(page, {pageVisible:true, privateMode:false, activeId:1, tabs, regularTabs:tabs,
      toolbarSwipeRun:0, toolbarSwipeRevealTimer:-1, windowWidth:390, windowHeight:760,
      toolbarSwipeTabPreview:() => ({key:target.previewKey, url:target.url}),
      captureToolbarOutgoingPreview() {}, toolbarAtBottom:() => false, syncBarColors() {}, resetControls() {},
      pageBounds:() => ({x:0,y:0,width:390,height:760}), restorePreviewKey:'', isStart:() => false,
      getUIContext:() => ({px2vp:x => x, animateTo:(_options, apply) => apply()}),
      action:(cmd, id) => calls.push([cmd, id])});
    const gesture = {offsetX:-100, offsetY:0, velocityX:-750};
    page.startToolbarDrag();
    page.moveToolbarDrag(gesture);
    assert.equal(page.toolbarSwipePreview.key, 'b');
    if (cause === 'hide') { page.pageVisible = false; page.resetToolbarSwipe(); }
    if (cause === 'fold') { page.readLayout({getWindowProperties:() => ({windowRect:{width:720, height:800}})}); }
    if (cause === 'close') { tabs.splice(1, 1); }
    if (cause === 'reorder') { tabs.splice(1, 2, third, target); }
    if (cause === 'redirect') { target.url += '/redirect'; }
    if (cause === 'replace') { target.previewKey = 'replaced'; }
    if (cause === 'other selection') { page.activeId = 2; }
    page.updateNavigation({loading:true, loadProgress:0.2});
    assert.equal(page.toolbarSwipePreview, undefined, cause);
    page.moveToolbarDrag(gesture);
    page.endToolbarDrag(gesture);
    assert.equal(page.toolbarDragX, 0, cause);
    assert.deepEqual(calls, [], cause);
  }
});

test('a short toolbar swipe selects once at spring completion or the 300 ms ceiling', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const early of [true, false]) {
    const {page, calls, finish} = toolbarSwipe();
    t.mock.timers.tick(299);
    assert.deepEqual(calls, []);
    if (early) { finish(); assert.deepEqual(calls, [['select','2']]); }
    t.mock.timers.tick(1);
    assert.deepEqual(calls, [['select','2']]);
    if (!early) { finish(); }
    assert.deepEqual(calls, [['select','2']]);
    page.resetToolbarSwipe();
  }
});

test('toolbar handoff uses remaining distance with a bounded fling in either direction', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const side of [-1, 1]) {
    for (const [dx, velocity, width, delay] of [
      [200, 0, 400, 250], [200, 600, 400, 225], [200, -600, 400, 275],
      [100, 9000, 400, 225], [200, 0, 800, 300], [410, 0, 400, 0]
    ]) {
      const {page, calls, finish} = toolbarSwipe(-side * dx, -side * velocity, width);
      if (delay) { t.mock.timers.tick(delay - 1); }
      assert.deepEqual(calls, []);
      t.mock.timers.tick(delay ? 1 : 0);
      assert.deepEqual(calls, [['select','2']]);
      finish();
      assert.equal(calls.length, 1);
      page.resetToolbarSwipe();
    }
  }
});

test('a fast fling keeps the outgoing tab offscreen until the selected target is confirmed', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const side of [-1, 1]) {
    // The release projects to a full screen but the last drag only covered 160 of 400 vp.
    const {page, calls, target, frames, progress} = toolbarSwipe(-side*210, -side*6000, 400, -side*160);
    t.mock.timers.tick(179);
    assert.deepEqual(calls, []);
    t.mock.timers.tick(1);
    assert.deepEqual(calls, [['select','2']]);
    progress({navigationTab:1, startupContentReady:true});
    assert.equal(page.toolbarDragX, -side*400);
    assert.equal(frames.length, 0);
    page.activeId = target.id;
    progress({navigationTab:target.id, startupContentReady:true});
    assert.equal(page.toolbarDragX, 0);
    assert.ok(page.toolbarSwipePreview);
    frames.shift().run();
    frames.shift().run();
    assert.equal(page.toolbarSwipePreview, undefined);
  }
});

test('the incoming and outgoing pages stay adjacent up to the viewport edge', () => {
  const page = runInNewContext(swipeCode, {});
  Object.assign(page, { windowWidth:400, adjacentTab:() => ({id:2}),
    toolbarSwipeTabPreview:() => ({}), pageBounds:() => ({x:0,y:0,width:400,height:720}) });
  for (const dx of [-150, 75, -480, 430]) {
    page.updateToolbarSwipePreview(dx);
    assert.equal(page.toolbarDragX, Math.sign(dx) * Math.min(400, Math.abs(dx)));
    assert.equal(page.toolbarSwipeX - page.toolbarDragX, -Math.sign(dx) * 400);
  }
});

test('a queued toolbar animation cannot select a closed tab or switch into another model', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const change of [{privateMode:true}, {activeId:3}, {tabs:[]}, {tabSheet:true}, {library:'history'}]) {
    const {page, calls, finish} = toolbarSwipe();
    Object.assign(page, change);
    finish();
    t.mock.timers.tick(300);
    assert.deepEqual(calls, []);
    assert.equal(page.toolbarSwipePreview, undefined);
  }
});

test('a changed page invalidates the swipe bitmap before or after selection', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const change of [{previewKey:'stale'}, {url:'https://example.test/redirect'}]) {
    for (const selected of [false, true]) {
      const {page, target, calls, frames, progress} = toolbarSwipe();
      if (selected) { t.mock.timers.tick(300); }
      Object.assign(target, change);
      if (selected) {
        page.activeId = target.id;
        progress({navigationTab:target.id, loading:true});
      } else { t.mock.timers.tick(300); }
      assert.deepEqual(calls, selected ? [['select','2']] : []);
      assert.equal(page.toolbarSwipePreview, undefined);
      assert.equal(frames.length, 0);
    }
  }
});

test('the selected tab takes over the swipe after two frames even while loading', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  const {page, target, frames, finish, progress} = toolbarSwipe();
  finish();
  progress({navigationTab:1, startupContentReady:true});
  assert.equal(frames.length, 0);
  page.activeId = target.id;
  progress({navigationTab:target.id, loading:true, loadProgress:0.1, restorePreviewKey:target.previewKey});
  assert.equal(page.restoringWebPage, true);
  assert.equal(frames.length, 1);
  frames.shift().run();
  assert.ok(page.toolbarSwipePreview);
  progress({navigationTab:target.id, loading:true, loadProgress:0.3, restorePreviewKey:target.previewKey});
  assert.equal(frames.length, 1);
  frames.shift().run();
  assert.equal(page.toolbarSwipePreview, undefined);
  assert.equal(page.restoringWebPage, true);
  progress({navigationTab:target.id, loading:true, loadProgress:0.5, startupContentReady:true, restorePreviewKey:''});
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.loading, true);
});

test('a closed or superseded swipe target stops covering the page as soon as the model changes', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const change of ['closed', 'redirected', 'different key', 'superseded']) {
    const {page, target, frames, calls, finish} = toolbarSwipe();
    finish();
    page.updateNavigation({loading:true});
    assert.ok(page.toolbarSwipePreview);
    if (change === 'closed') { page.regularTabs.pop(); }
    if (change === 'redirected') { target.url += '/redirect'; }
    if (change === 'different key') { target.previewKey = 'changed'; }
    if (change === 'superseded') {
      page.activeId = 3;
      page.regularTabs.push({id:3, url:'https://other.test/'});
    }
    page.updateNavigation({loading:true});
    assert.equal(page.toolbarSwipePreview, undefined);
    assert.equal(page.toolbarSwipeSettling, false);
    assert.deepEqual(calls, [['select','2']]);
    assert.equal(frames.length, 0);
    t.mock.timers.tick(800);
  }
});

test('a missing selection reply times out without waiting for a presentation frame', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  const {page, frames, finish} = toolbarSwipe();
  finish();
  t.mock.timers.tick(799);
  assert.ok(page.toolbarSwipePreview);
  t.mock.timers.tick(1);
  assert.equal(page.toolbarSwipePreview, undefined);
  assert.equal(frames.length, 0);
});

test('a late frame from a cancelled swipe cannot dismiss the next preview', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  const {page, target, frames, finish, progress} = toolbarSwipe();
  finish();
  page.activeId = target.id;
  progress({navigationTab:target.id, loading:true, startupContentReady:true});
  frames.shift().run();
  page.resetToolbarSwipe();
  page.toolbarSwipePreview = {key:'new'};
  frames.shift().run();
  assert.equal(page.toolbarSwipePreview.key, 'new');
});

test('the swipe deadline survives a lost presentation callback after the reply', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  for (const firstFrame of [false, true]) {
    const {page, target, frames, finish, progress} = toolbarSwipe();
    finish();
    page.activeId = target.id;
    progress({navigationTab:target.id, loading:true, startupContentReady:true});
    if (firstFrame) { frames.shift().run(); }
    assert.ok(page.toolbarSwipePreview);
    t.mock.timers.tick(800);
    assert.equal(page.toolbarSwipePreview, undefined);
    page.toolbarSwipePreview = {key:'next'};
    frames.shift().run();
    assert.equal(page.toolbarSwipePreview.key, 'next');
  }
});
