"""Check that renderer reuse experiments cannot affect regular phone packages."""
from io import StringIO
from itertools import product
import json
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from zipfile import ZipFile

from phone.build import (PHONE, ROOT, check_engine_process_mode, check_fork_launch_options,
                         check_v8_hap_resources, check_v8_runtime, main, stage_fork_policy,
                         stage_manifests, stage_phone_libraries, stage_v8_runtime, verified_outputs)


class PhoneForkBuildTest(unittest.TestCase):
    def test_stage_and_check_probe_library_only_in_probe_packages(self):
        with TemporaryDirectory() as root:
            port = Path(root)
            fork = port / 'phone/fork'
            fork.mkdir(parents=True)
            (fork / 'LICENSE').write_bytes(b'license')
            main = {'libadapter.so', 'libchrome_main_web.so'}
            for name in main:
                (port / name).write_bytes(name.encode())

            def probe_library(project, studio, fork_dir):
                (project / 'chromium/libs/arm64-v8a/libchildprobe.so').write_bytes(b'probe')

            for mode in ('regular', 'experimental_phone_fork', 'child_process_probe', 'phone_fork_probe'):
                project = port / mode
                args = SimpleNamespace(studio=port, experimental_phone_fork=mode == 'experimental_phone_fork',
                                       child_process_probe=mode == 'child_process_probe',
                                       phone_fork_probe=mode == 'phone_fork_probe')
                with self.subTest(mode=mode), patch('phone.build.stage_child_probe',
                                                   side_effect=probe_library) as probe:
                    native, libs = stage_phone_libraries(project, port, port, args)
                    expected = main.copy()
                    if mode.endswith('_probe'):
                        expected.add('libchildprobe.so')
                        probe.assert_called_once_with(project, port, fork if args.phone_fork_probe else None)
                    else:
                        probe.assert_not_called()
                    self.assertCountEqual(libs, expected)
                    self.assertCountEqual((item.name for item in native.iterdir()), expected)
                    license_path = project / 'chromium/src/main/resources/rawfile/phone_fork.LICENSE'
                    self.assertEqual(license_path.exists(), mode != 'child_process_probe')

    def test_reject_cached_diagnostic_launch_options(self):
        helper = b"""["--user-data-dir=/app/regular", '--renderer-process-limit=4']"""
        abc = b'--renderer-process-limit=4\x00--user-data-dir=/app/regular\x00'
        check_fork_launch_options(helper, abc)
        stale = [abc.replace(b'regular', b'regular-test'), abc.replace(b'=4', b'=40'),
                 abc.split(b'\x00', 1)[0] + b'\x00']
        for extra in (b'--remote-debugging-port=1234', b'--remote-debugging-address=localhost',
                      b'--remote-debugging-pipe', b'--load-extension=/fixture',
                      b'--disable-extensions-except=/fixture', b'--disable-sync',
                      b'--disable-background-networking', b'--no-sandbox',
                      b'--disable-seccomp-filter-sandbox', b'--user-data-dir=/app/other'):
            stale.append(abc + extra + b'\x00')
        for index, candidate in enumerate(stale):
            with self.subTest(index=index), self.assertRaisesRegex(ValueError, 'launch options') as e:
                check_fork_launch_options(helper, candidate)
            self.assertNotIn('/app/', str(e.exception))

    def test_compare_staged_literals_without_pinning_a_profile(self):
        helper = b"""/* '--no-sandbox' */
            ["https://example.test/", '--user-data-dir=/app/other',
             "--renderer-process-limit=3"] // "--load-extension=/other"
        """
        abc = b'--user-data-dir=/app/other\x00--renderer-process-limit=3\x00--other\x00'
        check_fork_launch_options(helper, abc)
        with self.assertRaisesRegex(ValueError, 'launch options'):
            check_fork_launch_options(b'', b'')

    def test_late_verification_failure_preserves_both_packages(self):
        with TemporaryDirectory() as root:
            output, artifacts = Path(root) / 'input', Path(root) / 'output'
            output.mkdir()
            artifacts.mkdir()
            kinds = ('unsigned', 'signed')
            for kind in kinds:
                (output / f'chromium-default-{kind}.hap').write_bytes(b'new')
                (artifacts / f'Chromium_phone_{kind}.hap').write_bytes(b'old')
            with self.assertRaisesRegex(OSError, 'second package'):
                with verified_outputs(output, artifacts, kinds) as packages:
                    self.assertEqual(len(packages), 2)
                    self.assertEqual(packages[0].read_bytes(), b'new')
                    raise OSError('second package')
            self.assertEqual(sorted(p.read_bytes() for p in artifacts.iterdir()),
                             [b'old', b'old'])
            with patch('sys.stdout', new=StringIO()):
                with verified_outputs(output, artifacts, kinds) as packages:
                    for package in packages:
                        self.assertEqual(package.read_bytes(), b'new')
                    (output / 'chromium-default-signed.hap').write_bytes(b'replaced')
            self.assertEqual(sorted(p.read_bytes() for p in artifacts.iterdir()),
                             [b'new', b'new'])

    def test_39bit_runtime_requires_the_same_four_build_outputs(self):
        files = ('libadapter.so', 'libchrome_main_web.so', 'resources.pak', 'snapshot_blob.bin')
        with TemporaryDirectory() as directory:
            runtime = Path(directory)
            for name in files:
                (runtime / name).write_bytes(name.encode())
            record = runtime / 'v8-39bit.sha256'
            built = subprocess.check_output(['sha256sum', *files], cwd=runtime)
            record.write_bytes(built)
            check_v8_runtime(runtime)
            for name, change in product(files, ('remove', 'empty', 'replace')):
                path = runtime / name
                original = path.read_bytes()
                with self.subTest(name=name, change=change):
                    if change == 'remove':
                        path.unlink()
                    else:
                        path.write_bytes(b'' if change == 'empty' else original[::-1])
                    with self.assertRaisesRegex(ValueError, 'Rebuild the 39-bit'):
                        check_v8_runtime(runtime)
                    path.write_bytes(original)
            lines = built.splitlines(keepends=True)
            for malformed in (b'', b''.join(lines[:-1]), built + lines[0],
                              built.replace(b'snapshot_blob.bin', b'other.bin')):
                with self.subTest(record=malformed):
                    record.write_bytes(malformed)
                    with self.assertRaisesRegex(ValueError, 'Rebuild the 39-bit'):
                        check_v8_runtime(runtime)

    def test_39bit_reuse_never_adopts_an_unrecorded_snapshot(self):
        with TemporaryDirectory() as directory:
            phone = Path(directory)
            runtime = phone / 'build/fork-v8-39bit-runtime'
            runtime.mkdir(parents=True)
            (runtime / 'snapshot_blob.bin').write_bytes(b'old')
            argv = ['build.py', '--experimental-phone-fork', '--phone-v8-39bit', '--reuse-phone-engine']
            with (patch('phone.build.PHONE', phone), patch('sys.argv', argv),
                  patch('phone.build.stage_manifests'), patch('phone.build.profile_has_web_fido'),
                  patch('phone.build.subprocess.run') as run, patch('sys.stderr', new_callable=StringIO) as err,
                  self.assertRaises(SystemExit) as exit_code):
                main()
            self.assertEqual(exit_code.exception.code, 2)
            self.assertIn('Rebuild the 39-bit', err.getvalue())
            run.assert_not_called()
            self.assertFalse((runtime / 'v8-39bit.sha256').exists())

    def test_39bit_runtime_stays_fixed_if_the_build_outputs_are_replaced(self):
        with TemporaryDirectory() as directory:
            runtime = Path(directory) / 'runtime'
            staged = Path(directory) / 'staged'
            runtime.mkdir()
            files = ('libadapter.so', 'libchrome_main_web.so', 'resources.pak', 'snapshot_blob.bin')
            for name in files:
                (runtime / name).write_bytes(b'first')
            (runtime / 'v8-39bit.sha256').write_bytes(
                subprocess.check_output(['sha256sum', *files], cwd=runtime))
            stage_v8_runtime(runtime, staged)
            for name in files:
                (runtime / name).write_bytes(b'second')
                self.assertEqual((staged / name).read_bytes(), b'first')
            check_v8_runtime(staged)
            with self.assertRaisesRegex(ValueError, 'inconsistent'):
                stage_v8_runtime(runtime, staged)

    def test_39bit_hap_requires_the_recorded_snapshot_and_resource_pak(self):
        with TemporaryDirectory() as directory:
            runtime = Path(directory)
            contents = {'snapshot_blob.bin': b'phone snapshot', 'resources.pak': b'phone resources'}
            for name, payload in contents.items():
                (runtime / name).write_bytes(payload)
            hap = runtime / 'test.hap'
            for name, change in product(contents, ('match', 'remove', 'empty', 'replace', 'context')):
                with self.subTest(name=name, change=change):
                    with ZipFile(hap, 'w') as archive:
                        for member, payload in contents.items():
                            if member == name:
                                if change == 'remove':
                                    continue
                                if change == 'empty':
                                    payload = b''
                                if change == 'replace':
                                    payload = b'desktop'
                            archive.writestr('resources/resfile/' + member, payload)
                        if change == 'context':
                            archive.writestr('resources/resfile/v8_context_snapshot.bin', b'extra')
                    with ZipFile(hap) as archive:
                        if change == 'match':
                            check_v8_hap_resources(archive, runtime)
                        else:
                            message = 'context snapshot' if change == 'context' else re.escape(name)
                            with self.assertRaisesRegex(ValueError, message):
                                check_v8_hap_resources(archive, runtime)

    def test_matching_adapter_and_engine_required_for_either_process_mode(self):
        fork_browser = b'_ZN4ohos10phone_fork18IsPhoneForkBrowserEv'
        known_dead = b'_ZN4ohos10phone_fork28SignalOhosForkChildKnownDeadEi'
        connected = b'_ZN4ohos10phone_fork26IsPhoneForkServerConnectedEv'

        private_window = b'_ZN4ohos7adapter24ScopedPhonePrivateWindow4TakeEv'

        def symbol_row(section, name):
            return b'  81: 0000000000000000  0 FUNC GLOBAL DEFAULT %s %s\n' % (section, name)

        for experimental, adapter, engine in product((False, True), range(4), range(4)):
            with self.subTest(experimental=experimental, adapter=adapter, engine=engine):
                # Mode 0 has only similarly named functions, 1 has the old ABI,
                # 2 adds child reaping, and 3 adds the server state query.
                with patch('phone.build.subprocess.check_output', side_effect=[
                        symbol_row(section, private_window)
                        + symbol_row(section, fork_browser + b'_other')
                        + symbol_row(section, known_dead + b'_other')
                        + symbol_row(section, connected + b'_other')
                        + (symbol_row(section, fork_browser) if mode else b'')
                        + (symbol_row(section, known_dead) if mode >= 2 else b'')
                        + (symbol_row(section, connected) if mode >= 3 else b'')
                        for section, mode in ((b'15', adapter), (b'UND', engine))
                ]):
                    if adapter == engine and bool(adapter) == experimental:
                        check_engine_process_mode(Path('runtime'), experimental)
                    else:
                        with self.assertRaisesRegex(ValueError, 'process configuration|Mismatched phone fork ABI'):
                            check_engine_process_mode(Path('runtime'), experimental)

        with patch('phone.build.subprocess.check_output', return_value=b''):
            with self.assertRaisesRegex(ValueError, 'private window ABI'):
                check_engine_process_mode(Path('runtime'), experimental=False)
        adapter = symbol_row(b'15', private_window) + symbol_row(b'15', fork_browser) + symbol_row(b'15', known_dead)
        engine = symbol_row(b'UND', private_window) + symbol_row(b'UND', fork_browser) + symbol_row(b'UND', known_dead)
        for adapter_symbols, engine_symbols, message in (
                (adapter + symbol_row(b'UND', connected), engine, 'ABI symbol in libadapter'),
                (adapter, engine + symbol_row(b'15', connected), 'ABI symbol in libchrome_main_web'),
                (adapter, engine.replace(known_dead, connected), 'Mismatched phone fork ABI'),
                (engine, engine, 'private window ABI in libadapter'),
                (adapter, adapter, 'private window ABI in libchrome_main_web'),
                (adapter.replace(symbol_row(b'15', known_dead), symbol_row(b'UND', known_dead)),
                 engine, 'ABI symbol in libadapter'),
                (adapter, engine.replace(symbol_row(b'UND', known_dead), symbol_row(b'15', known_dead)),
                 'ABI symbol in libchrome_main_web'),
        ):
            with self.subTest(message=message), patch(
                    'phone.build.subprocess.check_output', side_effect=[adapter_symbols, engine_symbols]):
                with self.assertRaisesRegex(ValueError, message):
                    check_engine_process_mode(Path('runtime'), experimental=True)

    def test_browser_builds_include_multiprocess_and_keep_probe_engines_separate(self):
        class Staged(Exception):
            pass

        for flag, project, runtime, options in (
            (None, 'project', 'runtime', []),
            ('--native-passkeys', 'project', 'runtime', []),
            ('--without-native-passkeys', 'compat-project', 'runtime', []),
            ('--experimental-phone-fork', 'fork-project', 'fork-runtime', ['--experimental-phone-fork']),
            ('--phone-fork-probe', 'phone-fork-probe', 'probe-runtime', ['--probe-engine']),
            ('--child-process-probe', 'child-process-probe', 'probe-runtime', ['--probe-engine']),
        ):
            argv = ['build.py'] + ([flag] if flag else [])
            browser = not project.endswith('-probe')
            root = PHONE / 'build' / project
            with (self.subTest(flag=flag), patch('sys.argv', argv),
                  patch('phone.build.stage_manifests') as manifests,
                  patch('phone.build.profile_has_web_fido', return_value=True),
                  patch('phone.build.subprocess.run') as run,
                  patch('phone.build.check_engine_process_mode') as check,
                  patch('phone.build.stage_shared_sources'), patch('phone.build.prepare_signing_profile'),
                  patch('phone.build.copy'), patch('phone.build.stage_fork_policy') as policy,
                  patch('phone.build.stage_domain_suffixes', side_effect=Staged), self.assertRaises(Staged)):
                main()
            manifests.assert_called_once_with(root, flag != '--without-native-passkeys',
                                              experimental=bool(options), tablet=browser)
            self.assertEqual(run.call_args.args[0][4:], options)
            check.assert_called_once_with(PHONE / 'build' / runtime, browser)
            if browser:
                policy.assert_called_once_with(root, 4, False, False)
            else:
                policy.assert_not_called()

    def test_tablet_support_is_consistent_in_both_mobile_modules(self):
        with TemporaryDirectory() as directory:
            project = Path(directory)
            for tablet, native_passkeys in product((True, False), (True, False)):
                stage_manifests(project, native_passkeys, tablet=tablet)
                for module in ('chromium', 'web_engine'):
                    path = project / module / 'src/main/module.json5'
                    self.assertEqual(json.loads(path.read_bytes())['module']['deviceTypes'],
                                     ['phone', 'tablet'] if tablet else ['phone'])

    def test_only_dev_experiments_change_the_display_version(self):
        source = (PHONE / 'app.json5').read_bytes()
        original = json.loads(source)['app']
        with TemporaryDirectory() as directory:
            project = Path(directory)
            staged = project / 'AppScope/app.json5'
            for branch, experimental, suffix in (
                    ('dev', True, '_dev'), ('dev', True, '_dev'), ('dev', False, ''),
                    ('main', True, ''), ('', True, '')):
                with self.subTest(branch=branch, experimental=experimental), patch(
                        'phone.build.subprocess.check_output', return_value=branch + '\n') as git:
                    app = stage_manifests(project, True, experimental=experimental)
                    self.assertEqual(app, {**original, 'versionName': original['versionName'] + suffix})
                    self.assertEqual(json.loads(staged.read_bytes())['app'], app)
                    if not experimental:
                        git.assert_not_called()
                    if not suffix:
                        self.assertEqual(staged.read_bytes(), source)
        self.assertEqual((PHONE / 'app.json5').read_bytes(), source)

    def test_limits_are_staged_only_in_the_generated_shell(self):
        relative = Path('web_engine/src/main/ets/utils/CmdArgsHelper.ets')
        entry_source = (PHONE / 'ets/EntryAbility.ets').read_bytes()
        self.assertNotIn(b'/phoneCriticalMemory', entry_source)
        patch = (PHONE / 'native/phone-hap.patch').read_text()
        start = patch.index(f'diff --git a/{relative} ')
        helper_patch = patch[start:].split('\ndiff --git ', 1)[0] + '\n'
        with TemporaryDirectory() as directory:
            project = Path(directory)
            helper = project / relative
            helper.parent.mkdir(parents=True)
            entry = project / 'chromium/src/main/ets/entryability/EntryAbility.ets'
            entry.parent.mkdir(parents=True)
            helper.write_bytes((ROOT / relative).read_bytes())
            subprocess.run(['patch', '--batch', '--fuzz=0', '-p1'], cwd=project,
                           input=helper_patch, text=True, check=True)
            regular = helper.read_text()
            self.assertNotIn('--renderer-process-limit', regular)
            self.assertNotIn('--ohos-phone-fork', regular)
            for limit, per_site, size_trial in product((2, 3, 4), (False, True), (False, True)):
                with self.subTest(limit=limit, per_site=per_site, size_trial=size_trial):
                    helper.write_text(regular)
                    entry.write_bytes(entry_source)
                    stage_fork_policy(project, limit, per_site, size_trial)
                    self.assertEqual(entry.read_bytes().count(b'/phoneCriticalMemory'), 1)
                    staged = helper.read_text()
                    self.assertEqual(re.findall(r'--renderer-process-limit=(\d+)', staged),
                                     [str(limit)])
                    profile = re.search(r'--user-data-dir=[^"\']+', staged).group().encode()
                    check_fork_launch_options(helper.read_bytes(), profile + b'\x00' +
                                               f'--renderer-process-limit={limit}\x00'.encode())
                    self.assertEqual('--process-per-site' in staged, per_site)
                    self.assertEqual('--ohos-phone-v8-optimize-for-size' in staged, size_trial)
                    self.assertEqual(staged.count('--enable-features'), regular.count('--enable-features'))
                    self.assertIn('--ohos-phone-fork', staged)
                    self.assertIn('--ohos-phone-renderer-fallback', staged)
            helper.write_text(regular)
            entry.write_bytes(entry_source)
            with self.assertRaises(ValueError):
                stage_fork_policy(project, 1)
            self.assertEqual(helper.read_text(), regular)
            self.assertEqual(entry.read_bytes(), entry_source)

    def test_limit_requires_opt_in(self):
        modes = ([], ['--phone-fork-probe'], ['--child-process-probe'])
        policies = (['--phone-renderer-limit', '2'], ['--phone-process-per-site'],
                    ['--phone-v8-optimize-for-size'], ['--phone-v8-39bit'])
        for flags, policy in product(modes, policies):
            with self.subTest(flags=flags, policy=policy):
                result = subprocess.run(
                    [sys.executable, '-B', PHONE / 'build.py', *flags, *policy],
                    text=True, capture_output=True)
                self.assertEqual(result.returncode, 2)
                self.assertIn('requires --experimental-phone-fork', result.stderr)
