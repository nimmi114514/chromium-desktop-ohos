// Run with Node 22.13+ using node --test phone/tests/sync.mjs.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const methods = ['setGoogleOption', 'updateSyncProblem', 'resolveSyncProblem',
  'readPasskeySettings', 'passkeyProviderLabel', 'passkeySystemDetail'].map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return browser.slice(start, end + 4);
});
const code = stripTypeScriptTypes(read('PhoneSync') + '\nexport class Page {\n' + methods.join('\n') + '\n}');
const { Page, passkeySyncSummary, syncIssue, syncMessageDue } = await import('data:text/javascript,' + encodeURIComponent(code));

function page() {
  const calls = [];
  return Object.assign(new Page(), {
    calls, account: {}, syncMessageTime: 0,
    publish(syncError, status = 'active', revision = 1, email = 'test@example.invalid') {
      const next = Object.freeze({revision, email, status, syncError,
        types: Object.freeze([Object.freeze({key: 'passwords', on: true})])});
      this.updateSyncProblem(next);
      this.account = next;
    },
    send(name, value) { calls.push([name, JSON.parse(value)]); },
    openAccount() { calls.push('account'); },
    pushSetting(name) { calls.push(name); },
    googleLink(url) { calls.push(url); },
    settingsNav: { clear() {} }
  });
}

test('a selection writes once, transport delays and recovery never write back', () => {
  const p = page();
  p.publish(0);
  p.setGoogleOption('passwords', true, false);
  for (const state of ['starting', 'disabled', 'starting', 'active']) {
    p.publish(0, state);
    assert.equal(p.syncProblem, undefined);
    assert.equal(p.account.types[0].on, true);
  }
  assert.deepEqual(p.calls, [['accountSelect', {revision: 1, type: 'passwords', enabled: true}]]);
});

test('actionable errors arriving after sign-in or a change clear automatically and preserve selections', () => {
  const p = page();
  for (const error of [1, 2, 3, 4, 5, 6, 10, 11]) {
    p.publish(error, 'attention');
    assert.ok(p.syncProblem.card && p.syncProblem.title && p.syncProblem.button);
    assert.equal(p.syncMessagePending, true);
    assert.equal(p.account.types[0].on, true);
    p.syncMessagePending = false;
    p.publish(error, 'attention');
    assert.equal(p.syncMessagePending, false);
    assert.ok(p.syncProblem);
    p.publish(0);
    assert.equal(p.syncProblem, undefined);
    assert.equal(p.syncMessagePending, false);
  }
  assert.deepEqual(p.calls, []);
  assert.equal(syncIssue(999), undefined);
});

test('only the transient message has a 24-hour limit, even across app restarts', () => {
  const p = page();
  const last = Date.now();
  p.syncMessageTime = last;
  p.publish(3);
  assert.equal(p.syncMessagePending, false);
  assert.match(p.syncProblem.card, /密码/);
  assert.equal(syncMessageDue(last, last + 86399999), false);
  assert.equal(syncMessageDue(last, last + 86400000), true);
  assert.equal(syncMessageDue(last, last - 1000), true);
});

test('auth, vault, recoverability and bookmark actions carry the current account revision and error', () => {
  for (const error of [1, 3, 4, 5, 6, 11]) {
    const p = page();
    p.publish(error, 'attention', 7);
    p.resolveSyncProblem(false, {revision: 7, error});
    assert.deepEqual(p.calls, [['resolveSyncError', {revision: 7, error}]]);
    p.publish(0, 'signedOut', 8, '');
    p.resolveSyncProblem(true, {revision: 7, error});
    assert.equal(p.syncProblem, undefined);
    assert.equal(p.calls.length, 1);
  }
});

test('changing errors replaces the action and passphrase entry stays inside settings', () => {
  const p = page();
  p.publish(3);
  p.publish(2);
  p.resolveSyncProblem(true, {revision: 1, error: 3});
  p.resolveSyncProblem(false, {revision: 0, error: 2});
  assert.deepEqual(p.calls, []);
  assert.equal(p.syncMessagePending, true);
  p.resolveSyncProblem(true, {revision: 1, error: 2});
  p.resolveSyncProblem(false, {revision: 1, error: 2});
  assert.deepEqual(p.calls, ['account', '加密']);
  p.publish(10);
  p.resolveSyncProblem(false, {revision: 1, error: 10});
  assert.match(p.calls[2], /chromium-desktop-ohos\/releases$/);
});

test('only the four vault errors ask to restart on phones without a separate renderer', () => {
  const p = page();
  const confirms = [];
  p.confirmVaultRestart = request => confirms.push(request.error);
  for (const error of [1, 2, 3, 4, 5, 6, 10, 11]) {
    p.publish(error, 'attention', 8);
    p.account = {...p.account, vaultRestartRequired: true};
    p.resolveSyncProblem(false, {revision: 8, error});
  }
  assert.deepEqual(confirms, [3, 4, 5, 6]);
});

const vaultCode = stripTypeScriptTypes(read('PhoneVault').replace(/^import .*$/gm, ''));
const createVault = (io, util) => Function('fileIo', 'util', vaultCode.replace(/^export /gm, '') +
  '\nreturn { restartForVault, consumeVaultRequest, validVaultRequest };')(io, util);

test('vault tickets are app-private, expire, and cannot be reused or forged with an external Want', () => {
  const token = '12345678-1234-1234-1234-123456789012';
  let ticket, want;
  const io = {
    OpenMode: {}, openSync: () => ({fd: 3}), closeSync() {}, fsyncSync() {},
    writeSync: (_, text) => { ticket = text; return text.length; },
    readTextSync: () => ticket, unlinkSync: () => { ticket = undefined; }
  };
  const { restartForVault, consumeVaultRequest, validVaultRequest } =
      createVault(io, {generateRandomUUID: () => token});
  const context = { cacheDir: '/cache', abilityInfo: {bundleName: 'test'},
    getApplicationContext: () => ({restartApp: value => { want = value; }}) };
  for (const invalid of ['3', '1:0', '2:0', '7:0', 'b:', 'b:0/other', 'b:-1', 'b:012345', 'p:0/other', 'p:', 'P:0', 'p:-1', 'p:012345', '3:-1', '3:01/xyz', '3:2 --foo', 'https://example.org/']) {
    assert.equal(validVaultRequest(invalid), false);
  }
  for (const action of ['3:0', '4:2', '5:1', '6:3', 'p:0', 'p:2', 'b:0', 'b:4']) {
    restartForVault(context, action);
    assert.deepEqual(want.parameters, {phoneVaultNonce: token});
    assert.equal(consumeVaultRequest('/cache', '0'.repeat(36)), '');
    assert.equal(consumeVaultRequest('/cache', token), action);
    assert.equal(consumeVaultRequest('/cache', token), '');
  }
  for (const when of [Date.now() - 60001, Date.now() + 10000, 'bad']) {
    ticket = token + '|' + when + '|3:0';
    assert.equal(consumeVaultRequest('/cache', token), '');
  }
  restartForVault(context, '');
  assert.equal(want.parameters.phoneVaultNonce, '');
  assert.equal(ticket, undefined);
  context.getApplicationContext = () => ({restartApp: () => { throw new Error('busy'); }});
  assert.throws(() => restartForVault(context, '3:0'), /busy/);
  assert.equal(ticket, undefined);
});

test('only a current, confirmed action can hand off a saved session, once', () => {
  const start = browser.indexOf('  private confirmVaultRestart(');
  const end = browser.indexOf('  private watchVaultPage(', start);
  assert.ok(start >= 0 && end > start);
  const methods = stripTypeScriptTypes('class Flow {' + browser.slice(start, end) + '}');
  const actions = [];
  const Flow = Function('restartForVault', 'validVaultRequest', methods + '; return Flow;')(
      (_, request) => actions.push(request), createVault({}, {}).validVaultRequest);
  let dialog;
  const p = Object.assign(new Flow(), {
    account: {revision: 9, syncError: 3, email: 'user@example.invalid'},
    pageVisible: true, showNotice() {}, send() {},
    getUIContext: () => ({showAlertDialog: value => { dialog = value; }, getHostContext: () => ({})})
  });
  const pending = {revision: 9, error: 3};
  p.confirmVaultRestart(pending);
  dialog.primaryButton.action();
  p.finishVaultPreparation('3:0');
  assert.deepEqual(actions, []);
  for (const failure of ['', '4:0', '3:0 --foo']) {
    dialog.secondaryButton.action();
    p.finishVaultPreparation(failure);
  }
  dialog.secondaryButton.action();
  p.account.revision++;
  p.finishVaultPreparation('3:0');
  assert.deepEqual(actions, []);
  p.account.revision--;
  dialog.secondaryButton.action();
  p.finishVaultPreparation('3:1');
  p.finishVaultPreparation('3:1');
  assert.deepEqual(actions, ['3:1']);

  // Unlocking passkeys is an independent operation. Neither action should
  // accept a ticket for the other, even for the same primary account.
  const sent = [];
  p.send = (...args) => sent.push(args);
  p.account.passkeySync = 'active';
  p.account.syncError = 0;
  p.confirmVaultRestart({revision: 9, error: 0, passkeys: true});
  dialog.primaryButton.action();
  assert.deepEqual(sent, []);
  dialog.secondaryButton.action();
  assert.deepEqual(sent, [['unlockPasskeys', '9']]);
  p.finishVaultPreparation('3:1');
  dialog.secondaryButton.action();
  p.account.revision++;
  p.finishVaultPreparation('p:1');
  p.account.revision--;
  dialog.secondaryButton.action();
  p.account.passkeySync = 'off';
  p.finishVaultPreparation('p:1');
  p.account.passkeySync = 'active';
  p.privateMode = true;
  dialog.secondaryButton.action();
  p.finishVaultPreparation('p:1');
  assert.deepEqual(actions, ['3:1']);
  p.privateMode = false;
  dialog.secondaryButton.action();
  p.finishVaultPreparation('p:1');
  p.finishVaultPreparation('p:1');
  assert.deepEqual(actions, ['3:1', 'p:1']);
  p.confirmVaultRestart({revision:9, error:0, passkeys:true, biometricUpgrade:true});
  dialog.primaryButton.action();
  p.finishVaultPreparation('p:1');
  assert.deepEqual(actions, ['3:1', 'p:1']);
  dialog.secondaryButton.action();
  p.finishVaultPreparation('p:1');
  p.finishVaultPreparation('p:1');
  assert.deepEqual(actions, ['3:1', 'p:1', 'b:1']);
});

test('unavailable passkey providers cannot be selected and pending changes wait for confirmation', () => {
  const p = page();
  p.send = (...args) => p.calls.push(args);
  p.passkeyPlatform = 'permission';
  p.passkeyGoogle = false;
  p.readPasskeySettings('system');
  p.readPasskeySettings('google');
  assert.deepEqual(p.calls, []);
  assert.match(p.passkeySystemDetail(), /未获得/);
  p.passkeyGoogle = true;
  p.passkeyProvider = 'google';
  p.readPasskeySettings('ask');
  p.readPasskeySettings('google');
  assert.deepEqual(p.calls, [['phonePasskeySettings', 'ask']]);
  assert.equal(p.passkeyProviderLabel(), 'Google 密码管理工具');
  p.passkeyProvider = 'ask';
  p.passkeyPending = false;
  assert.equal(p.passkeyProviderLabel(), '每次询问');
  p.readPasskeySettings('reset');
  assert.deepEqual(p.calls.at(-1), ['phonePasskeySettings', 'reset']);
});

test('a ready system provider can be selected independently of Google sync', () => {
  const p = page();
  p.send = (...args) => p.calls.push(args);
  p.passkeyPlatform = 'ready';
  p.passkeyGoogle = false;
  p.readPasskeySettings('system');
  assert.deepEqual(p.calls, [['phonePasskeySettings', 'system']]);
  p.passkeyProvider = 'system';
  assert.equal(p.passkeyProviderLabel(), '鸿蒙系统通行密钥');
});

test('an enabled password toggle never implies a running WebAuthn data type', () => {
  const pending = [undefined, 'signedOut', 'off', 'disabled', 'starting', 'error', 'reauth', 'unknown'];
  for (const state of pending) {
    assert.doesNotMatch(passkeySyncSummary(state, true), /同步已开启/);
  }
  assert.match(passkeySyncSummary('active', false), /验证身份/);
  assert.match(passkeySyncSummary('active', true), /通行密钥同步已开启/);
  assert.match(passkeySyncSummary('off'), /密码和通行密钥/);
  assert.match(passkeySyncSummary('error'), /问题/);
});

test('a working system authenticator without the web permission remains disabled', () => {
  const p = page();
  p.send = (...args) => p.calls.push(args);
  p.passkeyPlatform = 'deviceOnly';
  assert.match(p.passkeySystemDetail(), /设备支持.*未获得/);
  p.readPasskeySettings('system');
  assert.deepEqual(p.calls, []);
  p.passkeyPlatform = 'unavailable';
  assert.match(p.passkeySystemDetail(), /暂时无法/);
  p.readPasskeySettings('system');
  assert.deepEqual(p.calls, []);
});

test('preloading leaves a pending vault restart ticket untouched and vault startup skips regular restore', () => {
  const source = read('EntryAbility');
  const start = source.indexOf('  onCreate(');
  const body = source.slice(start, source.indexOf('\n  }', start) + 4);
  const flags = new Map();
  const nonce = '12345678-1234-1234-1234-123456789012';
  const io = {
    readTextSync() { return [nonce, Date.now(), 'p:0'].join('|'); },
    unlinkSync() { this.used = true; },
    used: false
  };
  class Parent {
    context = {cacheDir:'/cache', getApplicationContext: () => ({tempDir:'/tmp'})};
    onCreate() { this.requestAtStartup = flags.get('phoneVaultRequest'); }
    setWindowTitle() {}
  }
  const Entry = Function('Parent', 'AbilityConstant', 'AppStorage', 'consumeVaultRequest', 'expirePhoneFiles',
    'return ' + stripTypeScriptTypes('class Entry extends Parent {\n' + body + '\n}'))(
      Parent, {LaunchReason:{CONTINUATION:3}, LastExitReason:{}},
      {setOrCreate:(key,value) => flags.set(key,value)}, createVault(io, {}).consumeVaultRequest, () => {});
  for (const launchReason of [2, 11]) {
    const preloaded = new Entry();
    preloaded.onCreate({}, {launchReason, lastExitReason:0});
    assert.equal(preloaded.requestAtStartup, '');
    assert.equal(io.used, false);
  }
  const restarted = new Entry();
  restarted.onCreate({parameters:{phoneVaultNonce:nonce}}, {launchReason:0, lastExitReason:0});
  assert.equal(restarted.requestAtStartup, 'p:0');
  assert.equal(restarted.allowEarlyPhoneRestore, false);
  assert.equal(io.used, true);
});
