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
let phone, forkExperiment;
try {
  const helper = dir + '/CmdArgsHelper.ets';
  writeFileSync(helper, desktop);
  phone = execFileSync('patch', ['--batch', '--silent', '--fuzz=0', '--output=-', helper], {
    input: patch.slice(start, patch.indexOf('diff --git ', start + 1)), encoding: 'utf8',
  });
  writeFileSync(helper, phone);
  const forkPatch = readFileSync(new URL('../experiments/phone_fork/browser.patch', import.meta.url), 'utf8');
  forkExperiment = execFileSync('patch', ['--batch', '--silent', '--fuzz=0', '--output=-', helper], {
    input: forkPatch.split('\n--- a/', 1)[0] + '\n', encoding: 'utf8',
  });
} finally {
  rmSync(dir, { recursive: true, force: true });
}

test('the phone renderer disables only document PiP and receives the phone switch', () => {
  const native = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8');
  function additions(file) {
    const section = native.split('+++ b/' + file + '\n')[1]?.split('\n--- a/')[0];
    assert.ok(section, file);
    return section.split('\n').filter(line => line.startsWith('+')).map(line => line.slice(1)).join('\n');
  }
  assert.match(additions('content/browser/renderer_host/render_process_host_impl.cc'), /"ohos-phone-ui",/);
  const runtime = additions('content/child/runtime_features.cc');
  const guard = runtime.match(/if \(command_line\.HasSwitch\("ohos-phone-ui"\)\) \{([^}]+)\}/);
  assert.ok(guard, 'phone-only runtime configuration');
  assert.match(guard[1], /EnableFeatureFromString\("DocumentPictureInPictureAPI",\s*false\)/);
  assert.deepEqual(runtime.match(/\w*PictureInPicture\w*/g), ['DocumentPictureInPictureAPI']);
});

for (const [name, source] of [['desktop', desktop], ['phone', phone], ['verification', phone],
  ['experiment', forkExperiment]]) {
  const code = stripTypeScriptTypes(source.replace(/^import .*$/gm, '').replaceAll('export ', ''));
  function launchArgs(native, deviceType = 'phone', sdkApiVersion = 26, childProcesses = false,
    recover = false, vault = name === 'verification') {
    const helper = runInNewContext(code + '\nCmdArgsHelper', {
      deviceInfo: { deviceType, sdkApiVersion },
      bundleManager: {
        BundleFlag: { GET_BUNDLE_INFO_DEFAULT: 0 },
        getBundleInfoForSelfSync: () => ({ versionName: '2.3.4', versionCode: 23, targetVersion: 26 }),
      },
      JsBindingUtils: { getNativeContext: () => native },
      ContextType: {}, LogUtil: { warn() {} }, getContext: () => ({ resourceDir: 'resources' }),
      childProcessManager: { isNativeChildProcessSupported() {
        if (childProcesses instanceof Error) throw childProcesses;
        return childProcesses;
      } },
      AppStorage: { get: key => key === 'phoneRecoverAfterCrash' ? recover : vault ? '3:4321' : undefined },
      phoneRelease: () => 'test', PHONE_COMPAT_HOSTS: [],
    });
    helper.prepareGoogleConfig = () => null;
    const args = Array.from(helper.buildArgs('about:blank', undefined, undefined, name !== 'desktop'));
    assert.equal(args.includes('--ohos-phone-vault=3:4321'), vault);
    return args;
  }

  if (name === 'experiment') {
    test('a stale fork argument cannot override the phone capability decision', () => {
      const fork = '--ohos-phone-fork';
      const native = { GetDevCommandLines: () => [fork, fork] };
      const forkArgs = args => args.filter(arg => arg === fork || arg.startsWith('--renderer-process-limit='));
      for (const supported of [true, null, new Error('query failed')]) {
        const args = launchArgs(native, 'phone', 26, supported);
        assert.deepEqual(forkArgs(args), []);
        assert.equal(args.includes('--ohos-phone-renderer-fallback'), supported !== true);
        assert.equal(args.includes('--single-process'), supported !== true);
      }
      for (const args of [
        launchArgs(native, 'phone', 26, false, true),
        launchArgs(native, 'phone', 26, false, false, true),
        launchArgs({ GetDevCommandLines: () => [fork, '--single-process'] }),
      ]) {
        assert.deepEqual(forkArgs(args), []);
        assert.ok(args.includes('--single-process') && args.includes('--ohos-phone-renderer-fallback'));
      }
      assert.deepEqual(forkArgs(launchArgs(native)), [fork, '--renderer-process-limit=4']);
    });

    test('fork experiment preserves the regular fallback on errors, recovery and verification', () => {
      for (const args of [
        launchArgs({}, 'phone', 26, new Error('no capability')),
        launchArgs({}, 'phone', 26, false, true),
        launchArgs({}, 'phone', 26, false, false, true),
        launchArgs({}, 'tablet'),
      ]) {
        assert.ok(args.includes('--single-process') && args.includes('--ohos-phone-renderer-fallback'));
        assert.ok(!args.includes('--ohos-phone-fork'));
        assert.ok(!args.includes('--renderer-process-limit=4'));
      }
    });
  }

  function flags(...params) {
    return launchArgs(...params).filter(arg => arg.startsWith('--js-flags='));
  }

  test(name + ': the phone version page uses metadata from the installed HAP', () => {
    const metadata = launchArgs({}).filter(arg => arg.startsWith('--ohos-hap-'));
    assert.deepEqual(metadata, name === 'desktop' ? [] :
      ['--ohos-hap-version=2.3.4/23', '--ohos-hap-target-api=26']);
  });

  test(name + ': leave PiP to the renderer without Blink command-line overrides', () => {
    for (const childProcesses of [false, true]) {
      const args = launchArgs({ ShouldDisableJit: () => false }, 'phone', 26, childProcesses);
      assert.equal(args.includes('--ohos-phone-ui'), name !== 'desktop');
      const fork = name === 'experiment' && !childProcesses;
      assert.equal(args.includes('--ohos-phone-fork'), fork);
      assert.equal(args.includes('--single-process'), name !== 'desktop' && !childProcesses && !fork);
      if (fork) assert.ok(args.includes('--in-process-gpu') && args.includes('--renderer-process-limit=4'));
      assert.deepEqual(args.filter(arg => /^--(?:enable|disable)-blink-features(?:=|$)/.test(arg) ||
        arg.startsWith('--disable-') && arg.includes('PictureInPicture')), []);
    }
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
