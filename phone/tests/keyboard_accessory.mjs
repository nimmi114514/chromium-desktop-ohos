// Run with Node 22.13+ using node --test phone/tests/keyboard_accessory.mjs
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['updateKeyboardHeight', 'canFillPrivate', 'schedulePrivateFill', 'canOfferAccessory', 'offerAccessory', 'acceptAccessory',
  'autofillEvent', 'finishSiteDialog', 'removeSiteDialog', 'submitPasskeyPin', 'showPasskeyNotice',
  'observeSheetViewport', 'updateSheetViewport'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const code = stripTypeScriptTypes('const deviceInfo = { sdkApiVersion: 26 }; const $r = name => name; export class Bar {\n' +
  methods.join('\n') + '\n}');
const { Bar } = await import('data:text/javascript,' + encodeURIComponent(code));

function page(options = {}) {
  const sent = [];
  return Object.assign(new Bar(), {
    sent, activeId: 4, pageVisible: true, widget: 1, currentUrl: 'https://shop.example/',
    siteDialogQueue: [], keyboardHeight: 0,
    send(action, value) { sent.push([action, JSON.parse(value)]); },
    showNextSiteDialog() {}, ...options
  });
}
const contact = { tab: 4, id: 1, kind: 'autofillBar', rows: [{ kind: 'address' }] };
const login = { tab: 4, id: 2, kind: 'passwordBar', hasLoginForm: true, accounts: ['test'] };

test('reopening the keyboard on the same field re-queries once per opening', () => {
  const p = page();
  for (const h of [0, 250, 325, 310, 0, 0, 290, 310]) p.updateKeyboardHeight(h);
  assert.deepEqual(p.sent, [['keyboardShown', 4], ['keyboardShown', 4]]);
});

test('system prompts, app input, incognito, background and internal pages cannot query the regular tab', () => {
  for (const state of [{ sitePromptId: 1 }, { privateMode: true, activePrivate: 4, privatePages: new Map() }, { editing: true },
    { pageVisible: false }, { showStartPage: true }, { tabSheet: true }, { library: 'bookmarks' },
    { currentUrl: 'chrome://settings/' }, { widget: 0 }, { activeId: -1 }]) {
    const p = page(state);
    p.updateKeyboardHeight(220);
    assert.deepEqual(p.sent, []);
  }
});

test('parsed login replaces contact suggestions and rejects stale clicks and late tab events', () => {
  const p = page({ keyboardHeight: 250 });
  p.offerAccessory(contact);
  p.offerAccessory(login);
  p.autofillEvent(contact, '0');
  p.offerAccessory({ ...contact, id: 3, tab: 5 });
  p.offerAccessory({ ...contact, id: 4, rows: [] });
  assert.equal(p.fillingBar, login);
  assert.deepEqual(p.sent, [1, 3, 4].map(id => ['siteDialogReply', { id, decision: 'dismiss' }]));
  p.acceptAccessory(login, '0');
  assert.deepEqual(p.sent.at(-1), ['siteDialogReply', { id: 2, decision: '0' }]);
  assert.equal(p.fillingBar, undefined);
});

test('empty password store still offers the picker, never accepts a stale or hidden tap', () => {
  const p = page({ keyboardHeight: 310 });
  p.offerAccessory({ ...login, accounts: [] });
  assert.ok(p.fillingBar?.hasLoginForm);
  p.acceptAccessory({ ...login, id: 7 }, 'choose');
  p.keyboardHiding = true;
  p.acceptAccessory(login, 'choose');
  p.keyboardHiding = false;
  p.updateKeyboardHeight(0);
  p.acceptAccessory(login, 'choose');
  assert.deepEqual(p.sent, []);
  p.updateKeyboardHeight(309);
  p.acceptAccessory(login, 'choose');
  assert.deepEqual(p.sent, [['keyboardShown', 4], ['siteDialogReply', { id: 2, decision: 'choose' }]]);
});

test('explicit dismissal stays closed through keyboard resizes', () => {
  const p = page({ keyboardHeight: 200 });
  p.offerAccessory(login);
  p.finishSiteDialog(2, 'dismiss');
  p.updateKeyboardHeight(210);
  p.acceptAccessory(login, '0');
  assert.deepEqual(p.sent, [['siteDialogReply', { id: 2, decision: 'dismiss' }]]);
});

test('the chooser passes through just one response to the original dialog', () => {
  for (const decision of ['0', 'all', 'vault', 'dismiss']) {
    const p = page({sitePromptId: 19, siteDialogQueue: [{tab: 4, id: 19, kind: 'passwordSources'}]});
    p.finishSiteDialog(19, decision);
    p.finishSiteDialog(19, 'all');
    assert.deepEqual(p.sent, [['siteDialogReply', {id: 19, decision}]]);
  }
});

test('canceling a passkey sheet allows a fresh offer on the same field, never the previous one', () => {
  const p = page({ keyboardHeight: 300 });
  const offer = { ...login, passkeys: [''] };
  p.offerAccessory(offer);
  p.acceptAccessory(offer, 'passkey:0');
  p.updateKeyboardHeight(0);
  p.sitePromptId = 73;
  p.siteDialogQueue = [{ tab: 4, id: 73, kind: 'passkeySheet' }];
  p.finishSiteDialog(73, 'dismiss');
  p.updateKeyboardHeight(300);
  const fresh = { ...offer, id: 74 };
  p.offerAccessory(fresh);
  p.acceptAccessory(offer, 'passkey:0');
  assert.equal(p.fillingBar, fresh);
  p.acceptAccessory(fresh, 'passkey:0');
  assert.deepEqual(p.sent, [
    ['siteDialogReply', { id: 2, decision: 'passkey:0' }],
    ['siteDialogReply', { id: 73, decision: 'dismiss' }],
    ['keyboardShown', 4],
    ['siteDialogReply', { id: 74, decision: 'passkey:0' }]
  ]);
});

test('returning after a tab change or backgrounding cannot select or manage a password', () => {
  for (const stale of [{pageVisible:false}, {activeId:6}, {sitePromptId:99}, {privateMode:true}]) {
    for (const [kind, decision] of [['passwordSources','manage'], ['allPasswords', '3'], ['passkeySheet', '0']]) {
      const p = page({sitePromptId: 19, siteDialogQueue: [{tab: 4, id: 19, kind}], ...stale});
      p.finishSiteDialog(19, decision);
      assert.deepEqual(p.sent, [['siteDialogReply', {id: 19, decision: 'dismiss'}]]);
    }
  }
});

test('manage passwords closes the original offer and opens phone settings', () => {
  const p = page({sitePromptId: 19, siteDialogQueue: [{tab:4, id:19, kind:'passwordSources'}]});
  p.action = (action, address) => p.sent.push([action, address]);
  p.finishSiteDialog(19, 'manage');
  assert.deepEqual(p.sent, [['siteDialogReply', {id:19,decision:'dismiss'}],['open','chrome://settings/passwords']]);
});

test('a PIN reply goes only to its active native request, never to a URL or JSON command', () => {
  const model = { id: 31, tab: 4, kind: 'passkeySheet', pinDigits: 6 };
  for (const state of [{}, { privateMode: true }, { pageVisible: false }, { activeId: 6 },
                        { sitePromptId: 55 }, { siteDialogQueue: [] }]) {
    const replies = [];
    const p = page({
      sitePromptId: 31, siteDialogQueue: [model],
      nativeContext: { SubmitPhonePin(id, value) { replies.push([id, value.length]); return true; } },
      ...state
    });
    p.submitPasskeyPin(model, '012345');
    assert.deepEqual(replies, Object.keys(state).length ? [] : [[31, 6]]);
    assert.ok(p.sent.every(([name, data]) => name === 'siteDialogReply' && data.decision === 'dismiss'));
  }
});

const sheet = readFileSync(new URL('../ets/PhoneSiteDialog.ets', import.meta.url), 'utf8');
const pinMethods = ['resizeSheet', 'editPin', 'confirmPin', 'compactPasswordHeader', 'filterPasswords'].map(name => {
  const start = sheet.indexOf('  private ' + name + '(');
  const end = sheet.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start);
  return sheet.slice(start, end + 4);
});
const pinClass = stripTypeScriptTypes('export class Pin {\n' + pinMethods.join('\n') + '\n}');
const { Pin } = await import('data:text/javascript,' + encodeURIComponent(pinClass));

test('PIN sheet clears the whole IME and counts gesture navigation only once', () => {
  const sheet = Object.assign(new Pin(), {model: {kind: 'passkeySheet', pinDigits: 6}});
  for (const [room, keyboard, navigation] of [[743, 383, 28], [540, 231, 12], [350, 172, 0]]) {
    sheet.resizeSheet(room, keyboard, navigation);
    assert.equal(sheet.pinBottom, keyboard);
    assert.equal(sheet.sheetRoom + sheet.pinBottom, room - 8);
    sheet.resizeSheet(room, 0, navigation);
    assert.equal(sheet.pinBottom, 0);
    assert.equal(sheet.sheetRoom, room - navigation - 8);
  }
});

test('password sheet covers the window while the keyboard moves independently above it', () => {
  const density = 3.125;
  const p = page({ windowHeight: Math.round(2444 / density), topInset: 122 / density,
    bottomInset: 24, keyboardHeight: 982, getUIContext: () => ({px2vp: n => n / density}) });
  const sheet = Object.assign(new Pin(), {model: {kind: 'allPasswords',
    rows: [{title: 'https://example.test', subtitle: 'example'}]}});
  const detachOld = p.observeSheetViewport(() => {});
  const detach = p.observeSheetViewport((...args) => sheet.resizeSheet(...args));
  detachOld();
  assert.equal(2444 - sheet.passwordListInset * density, 1462);
  assert.equal(sheet.compactPasswordHeader(), false);
  const initialHeight = sheet.sheetRoom;
  assert.equal(initialHeight, p.windowHeight - p.topInset - 8);
  for (const query of ['example', 'not-in-list', '']) {
    sheet.filterPasswords(query);
    assert.equal(sheet.sheetRoom, initialHeight);
    assert.equal(sheet.passwordListInset, 982 / density);
  }
  // The reported IME height can reach its target ahead of the visible keys.
  // It may only add scroll range. It must never move the sheet itself.
  for (const h of [0, 982, 1080, 520, 0]) {
    p.keyboardHeight = h;
    p.updateSheetViewport();
    assert.equal(sheet.sheetRoom, initialHeight);
    assert.equal(sheet.passwordListInset, Math.max(h / density, p.bottomInset));
  }
  p.windowHeight = 360;
  p.keyboardHeight = 500;
  p.updateSheetViewport();
  assert.equal(sheet.compactPasswordHeader(), true);
  assert.equal(sheet.passwordListInset, 160);
  assert.equal(sheet.sheetRoom, p.windowHeight - p.topInset - 8);
  p.keyboardHeight = 0;
  p.updateSheetViewport();
  assert.equal(sheet.passwordListInset, p.bottomInset);
  assert.equal(sheet.sheetRoom, p.windowHeight - p.topInset - 8);
  detach();
  assert.equal(p.sheetViewport, undefined);
});

test('numeric and alphanumeric PIN fields submit only after confirmation and only once', () => {
  for (const [pinDigits, bad, valid] of [[6, ['12345', '1234567', '12345a'], '012345'],
                                        [0, ['', 'abc'], 'A.42']]) {
    const replies = [];
    const field = Object.assign(new Pin(), {
      shown: 0, model: { pinDigits }, submitPin: text => replies.push(text)
    });
    for (const value of bad) {
      field.editPin(value);
      field.confirmPin();
    }
    field.editPin(valid);
    field.model.allowDisabled = true;
    field.confirmPin();
    assert.deepEqual(replies, []);
    field.model.allowDisabled = false;
    field.confirmPin();
    field.confirmPin();
    assert.deepEqual(replies, [valid]);
    assert.equal(field.pinValue, '');
  }
});

test('passkey outcomes use a non-modal message only in the originating visible tab', () => {
  const shown = [];
  const p = page({showNotice: text => shown.push(text)});
  for (const event of ['saved', 'savedWithPin', 'updated', 'deleted', 'notAccepted', 'upgraded']) {
    p.showPasskeyNotice(4, event);
  }
  assert.deepEqual(shown, ['saved', 'saved_with_pin', 'updated', 'deleted', 'not_accepted', 'upgraded']
    .map(name => 'app.string.phone_passkey_' + name));
  p.showPasskeyNotice(4, 'cancel');
  p.showPasskeyNotice(5, 'saved');
  for (const opts of [{pageVisible:false}, {privateMode:true}, {tabSheet:true}, {library:'settings'}]) {
    page({...opts, showNotice: text => shown.push(text)}).showPasskeyNotice(4, 'saved');
  }
  assert.equal(shown.length, 6);
  assert.deepEqual(p.siteDialogQueue, []);
  assert.deepEqual(p.sent, []);
});

test('HarmonyOS status messages distinguish a saved system key from cancellation and failures', () => {
  const shown = [];
  const p = page({showNotice: text => shown.push(text)});
  p.showPasskeyNotice(4, 'systemCancelled');
  p.showPasskeyNotice(7, 'systemSaved');
  assert.deepEqual(shown, []);
  for (const event of ['systemSaved', 'systemPermission', 'systemIntegrity', 'systemTimeout', 'systemFull', 'systemNoMatch', 'systemExists', 'systemFailed']) {
    p.showPasskeyNotice(4, event);
  }
  assert.deepEqual(shown, ['system_saved', 'system_permission', 'system_integrity', 'system_timeout', 'system_full', 'system_no_match', 'system_exists', 'system_failed'].map(name => 'app.string.phone_passkey_' + name));
  assert.deepEqual(p.sent, []);
});
