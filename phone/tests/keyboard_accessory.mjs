// Run with Node 22.13+ using node --test phone/tests/keyboard_accessory.mjs
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['updateKeyboardHeight', 'canFillPrivate', 'schedulePrivateFill', 'canOfferAccessory', 'offerAccessory', 'acceptAccessory',
  'autofillEvent', 'finishSiteDialog', 'removeSiteDialog'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const code = stripTypeScriptTypes('const deviceInfo = { sdkApiVersion: 26 }; export class Bar {\n' +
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

test('returning after a tab change or backgrounding cannot select or manage a password', () => {
  for (const stale of [{pageVisible:false}, {activeId:6}, {sitePromptId:99}, {privateMode:true}]) {
    for (const [kind, decision] of [['passwordSources','manage'], ['allPasswords', '3']]) {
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
