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

test('a queued toolbar animation cannot select a closed tab or switch into another model', () => {
  const source = browser.slice(browser.indexOf('  private commitToolbarSwipe('),
    browser.indexOf('  private revealToolbarSwipe('));
  const calls = [];
  let finish;
  const ui = {animateTo(options) { finish = options.onFinish; }};
  for (const change of [{privateMode:true}, {activeId:3}, {tabs:[]}, {tabSheet:true},
    {toolbarSwipePreview:{key:'stale',url:'one'}}, {}]) {
    const page = runInNewContext(stripTypeScriptTypes('new class { ' + source + ' }'),
      {settingsPageSpring:{}, setTimeout:() => 1});
    Object.assign(page, {toolbarStartTab:1, activeId:1, tabs:[{id:2, previewKey:'page', url:'one'}],
      toolbarSwipePreview:{key:'page',url:'one'}, toolbarSwipeRun:1, windowWidth:390,
      getUIContext:() => ui, resetToolbarSwipe:() => calls.push('cancel'),
      action:(cmd, id) => calls.push([cmd,id])});
    page.commitToolbarSwipe(2);
    Object.assign(page, change);
    finish();
  }
  assert.deepEqual(calls, ['cancel','cancel','cancel','cancel','cancel',['select','2']]);
});
