// Run with node --test phone/tests/jit.mjs. Exercise both shell entry points.
import { strict as assert } from 'node:assert';
import { execFileSync } from 'node:child_process';
import { readFileSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const path = 'web_engine/src/main/ets/utils/CmdArgsHelper.ets';
const desktop = readFileSync(new URL('../../' + path, import.meta.url), 'utf8');
const patch = readFileSync(new URL('../native/phone-hap.patch', import.meta.url), 'utf8');
const start = patch.indexOf('diff --git a/' + path);
assert.notEqual(start, -1);
const dir = mkdtempSync('/tmp/phone-jit-');
let phone;
try {
  const helper = dir + '/CmdArgsHelper.ets';
  writeFileSync(helper, desktop);
  phone = execFileSync('patch', ['--batch', '--silent', '--fuzz=0', '--output=-', helper], {
    input: patch.slice(start, patch.indexOf('diff --git ', start + 1)), encoding: 'utf8',
  });
} finally {
  rmSync(dir, { recursive: true, force: true });
}

for (const [name, source] of [['desktop', desktop], ['phone', phone], ['verification', phone]]) {
  const code = stripTypeScriptTypes(source.replace(/^import .*$/gm, '').replaceAll('export ', ''));
  function launchArgs(native, deviceType = 'phone', sdkApiVersion = 26) {
    const helper = runInNewContext(code + '\nCmdArgsHelper', {
      deviceInfo: { deviceType, sdkApiVersion },
      bundleManager: {
        BundleFlag: { GET_BUNDLE_INFO_DEFAULT: 0 },
        getBundleInfoForSelfSync: () => ({ versionName: '2.3.4', versionCode: 23, targetVersion: 26 }),
      },
      JsBindingUtils: { getNativeContext: () => native },
      ContextType: {}, LogUtil: { warn() {} }, getContext: () => ({ resourceDir: 'resources' }),
      childProcessManager: { isNativeChildProcessSupported: () => false },
      AppStorage: { get: () => name === 'verification' ? '3:4321' : undefined },
      phoneRelease: () => 'test', PHONE_COMPAT_HOSTS: [],
    });
    helper.prepareGoogleConfig = () => null;
    const args = Array.from(helper.buildArgs('about:blank', undefined, undefined, name !== 'desktop'));
    assert.equal(args.includes('--ohos-phone-vault=3:4321'), name === 'verification');
    return args;
  }

  function flags(...params) {
    return launchArgs(...params).filter(arg => arg.startsWith('--js-flags='));
  }

  test(name + ': the phone version page uses metadata from the installed HAP', () => {
    const metadata = launchArgs({}).filter(arg => arg.startsWith('--ohos-hap-'));
    assert.deepEqual(metadata, name === 'desktop' ? [] :
      ['--ohos-hap-version=2.3.4/23', '--ohos-hap-target-api=26']);
  });

  test(name + ': only the phone shell omits document PiP, keeping video PiP available', () => {
    const args = launchArgs({ ShouldDisableJit: () => false });
    const pipFlags = args.filter(arg => arg.startsWith('--disable-') && /PictureInPicture/.test(arg));
    assert.deepEqual(pipFlags, name === 'desktop' ? [] : ['--disable-blink-features=DocumentPictureInPictureAPI']);
  });

  test(name + ': only a successful explicit approval enables JIT', () => {
    let calls = 0;
    assert.deepEqual(flags({ ShouldDisableJit() { calls++; return false; } }), []);
    assert.equal(calls, 1);
    for (const native of [
      {}, undefined, { ShouldDisableJit() { throw new Error('bridge failure'); } },
      ...[true, null, undefined, 0, 'false'].map(result => ({ ShouldDisableJit: () => result })),
    ]) {
      assert.deepEqual(flags(native), ['--js-flags=--jitless']);
    }
  });

  test(name + ': preserve tablet platform restrictions', () => {
    const native = { ShouldDisableJit: () => false };
    assert.deepEqual(flags(native, 'tablet', 18), ['--js-flags=--jitless']);
    assert.deepEqual(flags(native, 'tablet', 19), []);
  });
}
