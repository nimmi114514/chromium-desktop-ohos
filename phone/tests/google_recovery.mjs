// The native account state describes the live renderer. The saved setting
// can already describe the next process while this window is still open.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const start = browser.indexOf('  private enableGoogleBiometrics(');
const end = browser.indexOf('\n  }', start);
assert.ok(start >= 0 && end > start);
const code = stripTypeScriptTypes('class Page {\n' + browser.slice(start, end + 4) + '\n}');
const create = Function('biometricAvailable', code + '\nreturn new Page();');

function setup(single) {
  const calls = [];
  const page = Object.assign(create(() => page.available), {
    calls, available: true, pageVisible: true, privateMode: false, googleBiometrics: false,
    multiprocess: single, // An opposite choice is pending for the next launch.
    account: { revision: 7, email: 'user@example.invalid', passkeySync: 'active',
      vaultRestartRequired: single },
    getUIContext: () => ({ showAlertDialog(dialog) { page.dialog = dialog; } }),
    settingsNav: { clear(animated) { calls.push(['clear', animated]); } },
    send(action, value) { calls.push([action, value]); },
    showNotice() { calls.push(['notice']); },
    confirmVaultRestart(request) { calls.push(['restart', request]); }
  });
  return page;
}

test('single-process and startup fallback preserve the isolated vault handoff', () => {
  const page = setup(true);
  page.enableGoogleBiometrics();
  assert.deepEqual(page.calls, [['restart', {revision: 7, error: 0, passkeys: true, biometricUpgrade: true}]]);
});

test('multiprocess biometric enrollment requires consent and sends only the current revision', () => {
  const page = setup(false);
  page.enableGoogleBiometrics();
  assert.doesNotMatch(page.dialog.message, /重启|重新启动/);
  page.dialog.primaryButton.action();
  assert.deepEqual(page.calls, []);
  assert.equal(page.googleBiometrics, false);
  page.enableGoogleBiometrics();
  page.dialog.secondaryButton.action();
  assert.deepEqual(page.calls, [['clear', false], ['upgradePhoneBiometrics', '7']]);
});

test('background, incognito, sync and account changes invalidate a pending confirmation', () => {
  for (const invalidate of [
    p => { p.privateMode = true; },
    p => { p.pageVisible = false; },
    p => { p.available = false; },
    p => { p.account.revision++; },
    p => { p.account.email = ''; },
    p => { p.account.passkeySync = 'off'; },
    p => { p.account.vaultRestartRequired = true; }
  ]) {
    const page = setup(false);
    page.enableGoogleBiometrics();
    invalidate(page);
    page.dialog.secondaryButton.action();
    assert.deepEqual(page.calls, []);
    assert.equal(page.googleBiometrics, false);
  }
  const page = setup(false);
  page.privateMode = true;
  page.enableGoogleBiometrics();
  assert.equal(page.dialog, undefined);
  assert.deepEqual(page.calls, [['notice']]);
});
