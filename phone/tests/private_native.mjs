// Exercise the two widget routes without an account, real pages or device state.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const functions = ['armPrivateStartupTimer', 'chromiumPrivate', 'newPrivatePage', 'createPrivateWindow', 'startIncognitoBrowser',
  'privateCommand', 'sendPrivate', 'flushPrivateStart', 'receivePrivateState', 'endPrivateSession', 'dropPrivateWindow',
  'privateTabList', 'presentPrivate', 'closePrivatePage'].map(name => {
  const at = source.indexOf('  private ' + name + '(');
  assert.ok(at > 0, name);
  return source.slice(at, source.indexOf('\n  }', at) + 4);
});
const listeners = new Map();
let widget = 70;
const Browser = new Function('allocatePrivateWidget', 'listeners', 'setTimeout', 'clearTimeout', 'CommandType',
  'privateDestination', 'PhonePrivateTab', stripTypeScriptTypes('class Browser {\n' + functions.join('\n') +
    '\n}') + '\nreturn Browser;')(() => ++widget, listeners, () => 2, () => {}, { kOpenURL: 1 },
    text => 'https://local.test/' + text, class { constructor(id) { this.id = id; } });

function browser(mode) {
  const sent = [], regular = [], visible = [];
  const page = Object.assign(new Browser(), {
    widget: 1, privateWidget: 0, processMode: mode, privateMode: true, pageVisible: true,
    privateIds: [], privatePages: new Map(), privatePending: [], nextPrivateId: 501, arkWebInitialized: true,
    collapsedStripGroups: ['i:a','r:b'], privateBackgroundIds: new Set(),
    nativeContext: { ExecuteCommand(_, args) { sent.push([args.user_data, args.url]); } },
    send(action, value) { regular.push([action, value]); },
    presentNativePrivate(model) { visible.push(model.tabs[model.active].id); },
    changeModel(incognito) { this.privateMode = incognito; },
    showNotice() {}
  });
  return {page, sent, regular, visible};
}

for (const mode of ['fork', 'native']) {
  test(mode + ' private navigation waits for OTR state and never enters the regular model', () => {
    const {page, sent, regular, visible} = browser(mode);
    page.multiprocess = false;  // pending restart
    page.newPrivatePage();
    const id = page.privateWidget;
    const receive = listeners.get(id);
    page.startIncognitoBrowser(id);
    page.startIncognitoBrowser(id);
    page.privateCommand('submit', 'query');
    assert.equal(page.privatePages.size, 0);
    assert.deepEqual(sent, []);
    const state = {processMode:mode, tabs:[{id:201,url:'about:blank#newtab'}], active:0, privateProfile:true};
    receive({...state, privateProfile:false});
    receive({...state, processMode:'single'});
    assert.deepEqual(visible, []);
    assert.deepEqual(sent, []);
    receive({...state, startupContentReady:false});
    assert.deepEqual(sent, [[id+'/otr:phoneSurface','show']]);
    receive({navigationTab:202, startupContentReady:true});
    assert.equal(sent.length, 1);
    receive({navigationTab:201, startupContentReady:true});
    receive({navigationTab:201, startupContentReady:true});
    assert.deepEqual(visible, [201]);
    assert.deepEqual(page.privateIds, [201]);
    assert.deepEqual(sent, [[id+'/otr:phoneSurface','show'],[id+'/otr:open','https://local.test/query']]);
    page.privateMode = false;
    receive({...state, tabs:[{id:202}]});
    assert.deepEqual(visible, [201]);
    page.closePrivatePage(202);
    assert.deepEqual(sent.at(-1), [id+'/otr:close','202']);
    assert.deepEqual(regular, [['createPrivate',String(id)]]);
    page.endPrivateSession();
    assert.deepEqual(sent.at(-1), [id+'/otr:closePrivate','']);
    page.dropPrivateWindow(false);
    assert.equal(listeners.has(id), false);
    assert.deepEqual(page.privateIds, []);
    assert.deepEqual(page.collapsedStripGroups, ['r:b']);
    page.privateMode = true;
    page.newPrivatePage();
    receive(state);
    assert.equal(page.privateState, undefined);
    assert.notEqual(page.privateWidget, id);
  });
}

test('launch fallback keeps the ArkWeb model even when the user requested multiprocess', () => {
  const {page, sent, regular} = browser('single');
  page.multiprocess = true;
  page.presentPrivate = () => {};
  page.newPrivatePage();
  assert.equal(page.privatePages.size, 1);
  assert.deepEqual(page.privateIds, [501]);
  assert.deepEqual([sent,regular],[[],[]]);
});

test('private dialog rejects inactive, background, save and lock requests on the private widget', () => {
  const {page, sent, regular} = browser('native');
  page.newPrivatePage();
  const id = page.privateWidget;
  const receive = listeners.get(id);
  receive({processMode:'native', privateProfile:true, tabs:[{id:12}], active:0});
  page.activeId = 12;
  for (const state of [{kind:'passwordSave'}, {tab:11}, {privateLocked:true}, {pageVisible:false}]) {
    Object.assign(page, {privateLocked:false, pageVisible:true}, state);
    receive({siteDialog:{id:55,tab:state.tab ?? 12,kind:state.kind ?? 'passwordBar'}});
    assert.deepEqual(sent.at(-1), [id+'/otr:siteDialogReply', JSON.stringify({id:55,decision:'dismiss'})]);
  }
  assert.deepEqual(regular, []);
});

test('locking and backgrounding cancel focus instead of focusing a hidden regular surface', t => {
  t.mock.timers.enable({apis:['setTimeout']});
  const surface = readFileSync(new URL('../ets/PhonePrivateSurface.ets', import.meta.url), 'utf8');
  const start = surface.indexOf('  private updateFocus(');
  assert.ok(start > 0);
  const method = surface.slice(start, surface.indexOf('\n  }', start) + 4);
  const panel = new Function('return ' + stripTypeScriptTypes('new class {\n' + method + '\n}'))();
  const calls = [];
  Object.assign(panel, {attached:true, useNodes:true, regularWindow:'normal', windowId:'otr',
    getUIContext:() => ({getFocusController:() => ({requestFocus(id) {
      calls.push(id);
      if (id === 'otr') throw Object.assign(new Error('invisible'), {code:150003});
    }})})});
  const target = source.match(/focusTarget: ([^,]+),\s*onReady:/);
  assert.ok(target);
  const choose = new Function('return ' + target[1]);
  const page = {privateMode:true,pageVisible:true,privateSuspended:false,lockCoversTabs:() => page.locked};
  const update = () => {
    panel.focusTarget = choose.call(page);
    panel.updateFocus();
  };
  update();
  for (const key of ['privateSuspended','locked','pageVisible']) {
    page[key] = !page[key];
    update();
    t.mock.timers.tick(1);
    assert.deepEqual(calls,[]);
    page[key] = !page[key];
    update();
  }
  t.mock.timers.tick(1);
  page.privateMode = false;
  update();
  t.mock.timers.tick(1);
  assert.deepEqual(calls,['otr','normal']);
});
