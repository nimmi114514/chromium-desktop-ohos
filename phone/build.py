#!/usr/bin/env python3
"""Assemble the mobile HAP from shared sources using the Windows API 26 SDK."""
import argparse
from contextlib import ExitStack, contextmanager
import fcntl
import hashlib
import re
import sys
from tempfile import TemporaryDirectory
import json
import shutil
import subprocess
import tarfile
from pathlib import Path
from zipfile import ZipFile

PHONE = Path(__file__).resolve().parent
ROOT = PHONE.parent
DESKTOP_BASE = 'd658fd8e5699d31b7d2d0793da7662ca4d012c0c'  # Shared shell with guarded startup
FIDO_PERMISSION = 'ohos.permission.ACCESS_FIDO2_ONLINEAUTH'
ENTRY_MANIFEST = 'chromium/src/main/module.json5'
PHONE_MANIFESTS = {
    'app.json5': 'AppScope/app.json5',
    'module.json5': ENTRY_MANIFEST,
    'engine-module.json5': 'web_engine/src/main/module.json5',
}


def copy(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


@contextmanager
def verified_outputs(output, artifacts, kinds):
    """Publish only after all requested HAPs have passed the same checks."""
    artifacts.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=artifacts) as directory:
        staged = []
        for kind in kinds:
            path = Path(directory) / f'Chromium_phone_{kind}.hap'
            copy(output / f'chromium-default-{kind}.hap', path)
            staged.append(path)
        yield tuple(staged)
        for path in staged:
            dest = artifacts / path.name
            path.replace(dest)
            print(dest, flush=True)


def win(path):
    return subprocess.check_output(['wslpath', '-w', str(path)], text=True).strip()


def check_passkey_permission(module, enabled):
    permissions = module.get('requestPermissions', [])
    if sum(item.get('name') == FIDO_PERMISSION for item in permissions) != int(enabled):
        raise ValueError(f'Expected {int(enabled)} declaration(s) of {FIDO_PERMISSION}')


def stage_manifests(project, native_passkeys, *, experimental=False, tablet=False):
    dev_build = experimental and subprocess.check_output(
        ['git', 'branch', '--show-current'], cwd=ROOT, text=True).strip() == 'dev'
    # DevEco reads these files independently of Hvigor during automatic signing.
    # Never expose an intermediate desktop manifest, or reuse its timestamp.
    for source, relative in PHONE_MANIFESTS.items():
        contents = (PHONE / source).read_bytes()
        data = json.loads(contents)
        modified = False
        if source == 'app.json5':
            identity = data['app']
            if dev_build:
                identity['versionName'] += '_dev'
                modified = True
        elif relative == ENTRY_MANIFEST:
            module = data['module']
            check_passkey_permission(module, True)
            if not native_passkeys:
                other = [p for p in module.pop('requestPermissions') if p.get('name') != FIDO_PERMISSION]
                if other:
                    module['requestPermissions'] = other
                modified = True
        if tablet and source != 'app.json5':
            data['module']['deviceTypes'] = ['phone', 'tablet']
            modified = True
        if modified:
            contents = (json.dumps(data, indent=2, ensure_ascii=False) + '\n').encode()
        path = project / relative
        if not path.exists() or path.read_bytes() != contents:
            path.parent.mkdir(parents=True, exist_ok=True)
            with TemporaryDirectory(dir=path.parent) as temp:
                staged = Path(temp) / path.name
                staged.write_bytes(contents)
                staged.replace(path)
    return identity


def stage_shared_sources(project):
    paths = ['AppScope', 'chromium', 'web_engine', 'hvigor', 'hvigorfile.ts',
             'oh-package*.json5', 'scripts/prepare_chromium_runtime.sh']
    paths.extend(':(exclude)' + path for path in PHONE_MANIFESTS.values())
    with subprocess.Popen(['git', 'archive', DESKTOP_BASE, '--', *paths], cwd=ROOT,
                          stdout=subprocess.PIPE) as process:
        with tarfile.open(fileobj=process.stdout, mode='r|') as archive:
            archive.extractall(project, filter='data')
        if process.wait():
            raise RuntimeError('Cannot stage shared sources for the phone build')
    # Share the current display, wake lock and startup bridges with the desktop shell.
    for path in ('adapter/DisplayAdapter.ets', 'adapter/RunningLockAdapter.ets',
                 'utils/CmdArgsHelper.ets',
                 'utils/BrowserStartupRequest.ts', 'utils/FileOpen.ets',
                 'common/Constants.ets', 'components/StatusBarBackToTop.ets'):
        source = Path('web_engine/src/main/ets') / path
        copy(ROOT / source, project / source)
    for source in (Path('chromium/src/main/ets/entryability/ContinuationAbility.ets'),
                   Path('web_engine/src/main/ets/application/WebAbilityStage.ets')):
        copy(ROOT / source, project / source)
    # git archive brings the base commit's Hvigor settings, not the current ones.
    copy(PHONE / 'hvigor-config.json5', project / 'hvigor/hvigor-config.json5')
    subprocess.run(['patch', '--batch', '--forward', '--fuzz=0', '-p1',
                    '-i', PHONE / 'native/phone-hap.patch'], cwd=project, check=True)


def stage_domain_suffixes(port, project):
    # Only the ICANN root labels are needed to distinguish a bare hostname
    # from dotted prose. Use the same snapshot as the phone engine.
    source = port / 'src/net/base/registry_controlled_domains/effective_tld_names.dat'
    icann = source.read_text(encoding='utf-8').split('// ===BEGIN ICANN DOMAINS===', 1)[1]
    roots = {line.strip().rsplit('.', 1)[-1].encode('idna').decode('ascii').lower()
             for line in icann.split('// ===END ICANN DOMAINS===', 1)[0].splitlines()
             if line.strip() and not line.startswith('//')}
    dest = project / 'web_engine/src/main/ets/utils/PhoneDomainSuffixes.ets'
    dest.write_text('// Generated from the Public Suffix List (MPL 2.0, https://publicsuffix.org/list/).\n'
                    'export const domainSuffixes: string = ' + json.dumps(' ' + ' '.join(sorted(roots)) + ' ') + ';\n',
                    encoding='utf-8')


def stage_child_probe(project, studio, fork_dir=None):
    """Opt-in, self-contained NDK probe. Never stage it in a production project."""
    source = PHONE / 'experiments/child_process'
    subprocess.run(['patch', '--batch', '--forward', '--fuzz=0', '-p1',
                    '-i', source / 'hook.patch'], cwd=project, check=True)
    types = project / 'web_engine/src/main/cpp/types/libchildprobe'
    types.mkdir(parents=True, exist_ok=True)
    (types / 'oh-package.json5').write_text(json.dumps({
        'name': 'libchildprobe.so', 'version': '1.0.0', 'types': './index.d.ts',
    }))
    (types / 'index.d.ts').write_text('export const start: (queryResult: number) => void;\n')
    ndk = studio.resolve() / 'sdk/default/openharmony/native'
    library = project / 'chromium/libs/arm64-v8a/libchildprobe.so'
    library.parent.mkdir(parents=True, exist_ok=True)
    if fork_dir:
        # Take the process snapshot before engine startup, never in a delayed callback.
        helper = project / 'web_engine/src/main/ets/utils/CmdArgsHelper.ets'
        text = helper.read_text()
        delayed = 'setTimeout(() => { childProbe.start(queryResult); }, 5000);'
        if text.count(delayed) != 1:
            raise ValueError('Missing child probe trigger')
        helper.write_text(text.replace(delayed, 'if (queryResult === 0) { childProbe.start(queryResult); }'))
        subprocess.run([
            ndk / 'llvm/bin/clang++.exe', '--target=aarch64-linux-ohos', '--sysroot=' + win(ndk / 'sysroot'),
            '-std=c++20', '-D__OHOS_API__=26', '-O2', '-Wall', '-Wextra', '-Werror', '-fPIC',
            '-fvisibility=hidden', '-shared', '-static-libstdc++',
            '-Wl,-z,defs,-z,relro,-z,now,-soname,libchildprobe.so', '-I' + win(fork_dir),
            win(PHONE / 'experiments/phone_fork/check.cc'), win(fork_dir / 'fork_server_ohos.cc'),
            '-lace_napi.z', '-lhilog_ndk.z', '-ldl', '-o', win(library),
        ], check=True)
        return
    subprocess.run([
        ndk / 'llvm/bin/clang.exe', '--target=aarch64-linux-ohos', '--sysroot=' + win(ndk / 'sysroot'),
        '-std=c11', '-D__OHOS_API__=26', '-O2', '-Wall', '-Wextra', '-Werror', '-fPIC',
        '-fvisibility=hidden', '-shared', '-Wl,-z,defs,-z,relro,-z,now,-soname,libchildprobe.so',
        win(source / 'probe.c'), win(source / 'bridge.c'), '-lchild_process', '-lace_napi.z',
        '-lhilog_ndk.z', '-lipc_capi', '-lability_access_control', '-o', win(library),
    ], check=True)


def stage_phone_libraries(project, runtime, port, args):
    """Keep the verification list in sync with the libraries staged here."""
    native = project / 'chromium/libs/arm64-v8a'
    libs = ['libadapter.so', 'libchrome_main_web.so']
    for lib in libs:
        copy(runtime / lib, native / lib)
    if not args.child_process_probe:
        copy(port / 'phone/fork/LICENSE', project / 'chromium/src/main/resources/rawfile/phone_fork.LICENSE')
    if args.child_process_probe or args.phone_fork_probe:
        stage_child_probe(project, args.studio, port / 'phone/fork' if args.phone_fork_probe else None)
        libs.append('libchildprobe.so')
    return native, libs


def prepare_signing_profile(project, supplied):
    profile = project / 'build-profile.json5'
    if supplied:
        if supplied.resolve() != profile.resolve():
            copy(supplied, profile)
    elif not profile.exists():
        template = subprocess.check_output(['git', 'show', DESKTOP_BASE + ':build-profile.json5'], cwd=ROOT)
        profile.write_bytes(template)
    return profile


def profile_has_web_fido(profile, project):
    """Check the default product's provision for the web FIDO2 grant.

    This is a build hint only. DevEco and the OS still verify the signature
    and grant. Unknown profile formats keep the explicit build choice.
    """
    try:
        raw = profile.read_text(encoding='utf-8-sig')
        try:
            config = json.loads(raw)
        except ValueError:
            import json5
            config = json5.loads(raw)
        app = config['app']
        product = next(x for x in app['products'] if x['name'] == 'default')
        signing = next(x for x in app['signingConfigs'] if x['name'] == product['signingConfig'])
        provision = signing['material']['profile']
        if len(provision) >= 3 and provision[1] == ':':
            provision = subprocess.check_output(['wslpath', '-u', provision], text=True).strip()
        path = project / Path(provision.replace('\\', '/'))
        result = subprocess.run(
            ['openssl', 'cms', '-verify', '-noverify', '-binary', '-inform', 'DER', '-in', path],
            check=True, capture_output=True)
        data = json.loads(result.stdout)
        bundle = json.loads((PHONE / 'app.json5').read_text())['app']['bundleName']
        if data['bundle-info']['bundle-name'] != bundle:
            return None
        return FIDO_PERMISSION in data.get('acls', {}).get('allowed-acls', [])
    except (ImportError, OSError, ValueError, KeyError, TypeError, StopIteration,
            AttributeError, subprocess.CalledProcessError):
        return None


FORK_LIMITS = (2, 3, 4)
FORK_LAUNCH_OPTION = (rb'--(?:user-data-dir|remote-debugging-(?:port|address|pipe)|'
                      rb'load-extension|disable-extensions-except|disable-sync|'
                      rb'disable-background-networking|no-sandbox|disable-seccomp-filter-sandbox|'
                      rb'renderer-process-limit)(?:=[^\x00\'"\r\n]*)?')
V8_RUNTIME_FILES = ('libadapter.so', 'libchrome_main_web.so', 'resources.pak', 'snapshot_blob.bin')
V8_RUNTIME_RECORD = 'v8-39bit.sha256'


def check_fork_launch_options(helper, abc):
    """Catch cached diagnostic ArkTS even when both native libraries match."""
    # Skip comments (including the tokenizer's example switches) while keeping
    # quoted URLs intact. Compare static literals to terminated ABC strings.
    tokens = re.finditer(rb"""//[^\r\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'""",
                         helper, re.DOTALL)
    literals = (match[0][1:-1] for match in tokens if not match[0].startswith(b'/'))
    staged = {literal for literal in literals if re.fullmatch(FORK_LAUNCH_OPTION, literal)}
    packed = set(re.findall(b'(' + FORK_LAUNCH_OPTION + rb')\x00', abc))
    if staged != packed or not any(option.startswith(b'--user-data-dir=') for option in staged):
        # Never print a profile directory or debugging address in a build log.
        raise ValueError('Phone fork launch options differ from staged CmdArgsHelper.ets')


def check_engine_process_mode(runtime, experimental):
    # The adapter defines these functions and the multiprocess engine imports them.
    fork_browser = b'_ZN4ohos10phone_fork18IsPhoneForkBrowserEv'
    fork_apis = (b'_ZN4ohos10phone_fork28SignalOhosForkChildKnownDeadEi',
                 b'_ZN4ohos10phone_fork26IsPhoneForkServerConnectedEv')
    private_window = b'_ZN4ohos7adapter24ScopedPhonePrivateWindow4TakeEv'
    supported_apis = []
    for library, undefined in (('libadapter.so', False), ('libchrome_main_web.so', True)):
        symbols = subprocess.check_output(['readelf', '--wide', '--dyn-syms', runtime / library])
        roles = {name: set() for name in (fork_browser, *fork_apis, private_window)}
        for line in symbols.splitlines():
            fields = line.split(maxsplit=8)
            if len(fields) < 8 or fields[7] not in roles:
                continue
            kind, binding, visibility, section, name = fields[3:8]
            roles[name].add((kind, binding, visibility, section == b'UND'))

        expected_role = {(b'FUNC', b'GLOBAL', b'DEFAULT', undefined)}
        if roles[private_window] != expected_role:
            raise ValueError(f'Missing phone private window ABI in {library}. Rebuild without --reuse-phone-engine')
        if roles[fork_browser] != (expected_role if experimental else set()):
            raise ValueError(f'Unexpected phone engine process configuration in {library}')
        for name in fork_apis:
            if roles[name] and (not experimental or roles[name] != expected_role):
                raise ValueError(f'Unexpected phone fork ABI symbol in {library}')
        supported_apis.append({name for name in fork_apis if roles[name]})

    if supported_apis[0] != supported_apis[1]:
        raise ValueError('Mismatched phone fork ABI. Rebuild libadapter.so and libchrome_main_web.so together')


def check_v8_runtime(runtime):
    """Require the complete set recorded by the 39-bit engine build, even on reuse."""
    message = 'Rebuild the 39-bit phone runtime with its matching V8 snapshot'
    try:
        record = (runtime / V8_RUNTIME_RECORD).read_bytes()
        # Compare canonical sha256sum output. Never trust filenames or a subset
        # of members supplied by the record itself.
        expected = []
        for name in V8_RUNTIME_FILES:
            path = runtime / name
            if not path.is_file() or not path.stat().st_size:
                raise ValueError(f'{message} (missing or empty {name})')
            with path.open('rb') as source:
                digest = hashlib.file_digest(source, 'sha256').hexdigest()
            expected.append(f'{digest}  {name}\n')
    except OSError as error:
        raise ValueError(f'{message} (missing or unreadable build outputs)') from error
    if record != ''.join(expected).encode('ascii'):
        raise ValueError(f'{message} (inconsistent v8-39bit.sha256)')


def stage_v8_runtime(runtime, staged):
    # Freeze the inputs before validation so a rebuild cannot replace an
    # already validated file while this process stages or checks the HAP.
    try:
        for name in (V8_RUNTIME_RECORD, *V8_RUNTIME_FILES):
            copy(runtime / name, staged / name)
    except OSError as error:
        raise ValueError('Rebuild the 39-bit phone runtime with its matching V8 snapshot '
                         '(missing or unreadable build outputs)') from error
    check_v8_runtime(staged)


def check_v8_hap_resources(archive, runtime):
    if any(Path(name).name == 'v8_context_snapshot.bin' for name in archive.namelist()):
        raise ValueError('Unexpected V8 context snapshot in the 39-bit phone experiment')
    for name in ('snapshot_blob.bin', 'resources.pak'):
        member = 'resources/resfile/' + name
        if archive.namelist().count(member) != 1:
            raise ValueError(f'Expected one {name} in the 39-bit phone HAP')
        with archive.open(member) as packed, (runtime / name).open('rb') as expected:
            if hashlib.file_digest(packed, 'sha256').digest() != hashlib.file_digest(expected, 'sha256').digest():
                raise ValueError(f'Packaged {name} differs from the 39-bit phone runtime')


def stage_fork_policy(project, limit, per_site=False, optimize_for_size=False):
    """Apply the launch policy to browser packages, never to diagnostic probes."""
    if limit not in FORK_LIMITS:
        raise ValueError('Unknown experimental renderer reuse threshold')
    policy = (PHONE / 'experiments/phone_fork/browser.patch').read_bytes()
    default = b"'--renderer-process-limit=4'"
    if policy.count(default) != 1:
        raise ValueError('Unexpected phone fork policy template')
    options = f"'--renderer-process-limit={limit}'"
    if per_site:
        options += ", '--process-per-site'"
    if optimize_for_size:
        options += ", '--ohos-phone-v8-optimize-for-size'"
    subprocess.run(['patch', '--batch', '--forward', '--fuzz=0', '-p1'],
                   input=policy.replace(default, options.encode()),
                   cwd=project, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=Path, default=ROOT.parent / 'chromium158-ohos')
    parser.add_argument('--studio', type=Path, default=Path('/mnt/c/Program Files/Huawei/DevEco Studio'))
    parser.add_argument('--reuse-phone-engine', action='store_true',
                        help='Reuse the two libraries already built by build-engine.sh')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--experimental-phone-fork', action='store_true',
                      help='Build a separate HAP for renderer policy and V8 experiments')
    parser.add_argument('--phone-renderer-limit', type=int, choices=FORK_LIMITS,
                        help='Set the experimental soft process limit in a separate test artifact')
    parser.add_argument('--phone-process-per-site', action='store_true',
                        help='Try Chromium process-per-site in a separate fork experiment artifact')
    parser.add_argument('--phone-v8-optimize-for-size', action='store_true',
                        help='Try V8 optimize-for-size in a separate fork experiment artifact')
    parser.add_argument('--phone-v8-39bit', action='store_true',
                        help='Build the ARM64 phone fork experiment with a 128 GiB V8 sandbox')
    mode.add_argument('--phone-fork-probe', action='store_true',
                      help='Test only the early fork service and FD round trips with the existing engine')
    mode.add_argument('--child-process-probe', action='store_true',
                      help='Build a separate diagnostic HAP with a native child process IPC probe')
    mode.add_argument('--native-passkeys', action='store_true',
                      help='Keep the native-passkeys output subdirectory for existing scripts')
    mode.add_argument('--without-native-passkeys', action='store_true',
                      help='Build in a separate compatibility project for profiles without the web FIDO2 grant')
    parser.add_argument('--build-profile', type=Path,
                        help='Optional Hvigor profile configured for the phone bundle')
    args = parser.parse_args()
    if args.phone_renderer_limit is not None and not args.experimental_phone_fork:
        parser.error('--phone-renderer-limit requires --experimental-phone-fork')
    if args.phone_process_per_site and not args.experimental_phone_fork:
        parser.error('--phone-process-per-site requires --experimental-phone-fork')
    if args.phone_v8_optimize_for_size and not args.experimental_phone_fork:
        parser.error('--phone-v8-optimize-for-size requires --experimental-phone-fork')
    if args.phone_v8_39bit and not args.experimental_phone_fork:
        parser.error('--phone-v8-39bit requires --experimental-phone-fork')
    with ExitStack() as stack:
        if args.phone_v8_39bit:
            # Hvigor and the release paths are shared by 39-bit builds.
            lock_path = PHONE / 'build/fork-v8-39bit.lock'
            lock_path.parent.mkdir(parents=True, exist_ok=True)
            lock = stack.enter_context(lock_path.open('a'))
            fcntl.flock(lock, fcntl.LOCK_EX)
        build_phone(args, parser, stack)


def build_phone(args, parser, stack):
    web_fido = not args.without_native_passkeys
    project = PHONE / 'build' / ('project' if web_fido else 'compat-project')
    probe = args.child_process_probe or args.phone_fork_probe
    # Browser builds include the opt-in switch. Only standalone probes use the legacy engine.
    multiprocess = not probe
    probe_name = 'phone-fork-probe' if args.phone_fork_probe else 'child-process-probe'
    if probe:
        project = PHONE / 'build' / probe_name
    elif args.phone_v8_39bit:
        project = PHONE / 'build/fork-v8-39bit-project'
    elif args.experimental_phone_fork:
        project = PHONE / 'build/fork-project'
    identity = stage_manifests(project, web_fido, experimental=probe or args.experimental_phone_fork,
                               tablet=multiprocess)
    if web_fido:
        profile = args.build_profile or project / 'build-profile.json5'
        grant = profile_has_web_fido(profile, project)
        if grant is False:
            message = (f'The phone signing profile does not grant {FIDO_PERMISSION}. '
                       'Update the provisioning profile before installation or use --without-native-passkeys.')
            if args.build_profile:
                parser.error(message)
            print(message, file=sys.stderr)
        elif grant is None and args.build_profile:
            print('Could not verify the web FIDO2 grant. Keeping the declaration.', file=sys.stderr)
    port = args.port.resolve()
    runtime = PHONE / 'build' / ('fork-runtime' if args.experimental_phone_fork else 'runtime')
    if probe:
        runtime = PHONE / 'build/probe-runtime'
    elif args.phone_v8_39bit:
        runtime = PHONE / 'build/fork-v8-39bit-runtime'
    if not args.reuse_phone_engine:
        options = ['--experimental-phone-fork'] if args.experimental_phone_fork else []
        if probe:
            options.append('--probe-engine')
        if args.phone_v8_39bit:
            options.append('--phone-v8-39bit')
        subprocess.run(['bash', PHONE / 'build-engine.sh', port, args.studio, *options], check=True)
    try:
        if args.phone_v8_39bit:
            staged = Path(stack.enter_context(TemporaryDirectory()))
            stage_v8_runtime(runtime, staged)
            runtime = staged
        check_engine_process_mode(runtime, multiprocess)
    except ValueError as error:
        parser.error(str(error))
    if (args.phone_v8_optimize_for_size and
            b'V8Flag_optimize_for_size' not in (runtime / 'libadapter.so').read_bytes()):
        parser.error('Rebuild the experimental engine for the V8 size trial')

    # Materialize a separate DevEco project. The desktop signing profile and
    # desktop build outputs are never inputs to the phone build.
    stage_shared_sources(project)
    # Both shells use the same HUKS session handling and BLE service filters.
    for name in ('PhoneCable.ets', 'PhoneGpmVerification.ets'):
        copy(ROOT / 'web_engine/src/main/ets/passkeys' / name,
             project / 'chromium/src/main/ets/pages' / name)
    prepare_signing_profile(project, args.build_profile)
    for name, dest in [('hvigorfile.ts', 'chromium/hvigorfile.ts'),
                       ('ets/EntryAbility.ets', 'chromium/src/main/ets/entryability/EntryAbility.ets'),
                       ('ets/PhonePrivateTab.ets', 'chromium/src/main/ets/pages/PhonePrivateTab.ets'),
                       ('ets/PhonePrivateSurface.ets', 'chromium/src/main/ets/pages/PhonePrivateSurface.ets'),
                       ('ets/PhonePrivateFill.ets', 'chromium/src/main/ets/pages/PhonePrivateFill.ets'),
                       ('ets/PhonePreference.ets', 'chromium/src/main/ets/pages/PhonePreference.ets'),
                       ('ets/PhoneAbout.ets', 'chromium/src/main/ets/pages/PhoneAbout.ets'),
                       ('ets/PhoneClipboard.ets', 'web_engine/src/main/ets/utils/PhoneClipboard.ets'),
                       ('ets/PhoneNotice.ets', 'web_engine/src/main/ets/utils/PhoneNotice.ets'),
                       ('ets/PhoneSnackbar.ets', 'chromium/src/main/ets/pages/PhoneSnackbar.ets'),
                       ('ets/PhoneMotion.ets', 'chromium/src/main/ets/pages/PhoneMotion.ets'),
                       ('ets/PhoneBrowserControls.ets', 'chromium/src/main/ets/pages/PhoneBrowserControls.ets'),
                       ('ets/PhonePreviewMemory.ets', 'chromium/src/main/ets/pages/PhonePreviewMemory.ets'),
                       ('ets/PhoneHaptics.ets', 'chromium/src/main/ets/pages/PhoneHaptics.ets'),
                       ('ets/PhoneImagePreview.ets', 'chromium/src/main/ets/pages/PhoneImagePreview.ets'),
                       ('ets/PhoneSiteIcon.ets', 'chromium/src/main/ets/pages/PhoneSiteIcon.ets'),
                       ('ets/PhoneUpload.ets', 'web_engine/src/main/ets/utils/PhoneUpload.ets'),
                       ('ets/PhoneUserAgent.ets', 'web_engine/src/main/ets/utils/PhoneUserAgent.ets'),
                       ('ets/PhoneExternalLinks.ets', 'web_engine/src/main/ets/utils/PhoneExternalLinks.ets'),
                       ('ets/PhoneSiteDialog.ets', 'chromium/src/main/ets/pages/PhoneSiteDialog.ets'),
                       ('ets/PhoneTabPreviews.ets', 'chromium/src/main/ets/pages/PhoneTabPreviews.ets'),
                       ('ets/PhoneDoodle.ets', 'chromium/src/main/ets/pages/PhoneDoodle.ets'),
                       ('ets/PhoneHomeSearch.ets', 'chromium/src/main/ets/pages/PhoneHomeSearch.ets'),
                       ('ets/PhoneDiscover.ets', 'chromium/src/main/ets/pages/PhoneDiscover.ets'),
                       ('ets/PhoneCustomization.ets', 'chromium/src/main/ets/pages/PhoneCustomization.ets'),
                       ('ets/PhoneDeletion.ets', 'chromium/src/main/ets/pages/PhoneDeletion.ets'),
                       ('ets/PhoneRecentTabs.ets', 'chromium/src/main/ets/pages/PhoneRecentTabs.ets'),
                       ('ets/PhoneHelp.ets', 'chromium/src/main/ets/pages/PhoneHelp.ets'),
                       ('ets/PhoneSignin.ets', 'chromium/src/main/ets/pages/PhoneSignin.ets'),
                       ('ets/PhoneHistory.ets', 'chromium/src/main/ets/pages/PhoneHistory.ets'),
                       ('ets/PhoneDownloadTask.ets', 'chromium/src/main/ets/pages/PhoneDownloadTask.ets'),
                       ('ets/PhoneDownloads.ets', 'chromium/src/main/ets/pages/PhoneDownloads.ets'),
                       ('ets/PhoneLibrary.ets', 'chromium/src/main/ets/pages/PhoneLibrary.ets'),
                       ('ets/PhoneLayout.ets', 'chromium/src/main/ets/pages/PhoneLayout.ets'),
                       ('ets/PhoneThemeColors.ets', 'chromium/src/main/ets/pages/PhoneThemeColors.ets'),
                       ('ets/PhoneWallpaper.ets', 'chromium/src/main/ets/pages/PhoneWallpaper.ets'),
                       ('ets/PhoneSecurityModel.ets', 'chromium/src/main/ets/pages/PhoneSecurityModel.ets'),
                       ('ets/PhoneSettingsSearch.ets', 'chromium/src/main/ets/pages/PhoneSettingsSearch.ets'),
                       ('ets/PhoneSiteSearch.ets', 'chromium/src/main/ets/pages/PhoneSiteSearch.ets'),
                       ('ets/PhoneSync.ets', 'chromium/src/main/ets/pages/PhoneSync.ets'),
                       ('ets/PhoneVault.ets', 'chromium/src/main/ets/pages/PhoneVault.ets'),
                       ('ets/PhoneSiteSettings.ets', 'chromium/src/main/ets/pages/PhoneSiteSettings.ets'),
                       ('ets/PhonePdf.ets', 'chromium/src/main/ets/pages/PhonePdf.ets'),
                       ('ets/PhonePdfScroll.ets', 'chromium/src/main/ets/pages/PhonePdfScroll.ets'),
                       ('ets/PhonePdfRange.ets', 'chromium/src/main/ets/pages/PhonePdfRange.ets'),
                       ('ets/PhoneNativeSelection.ets', 'chromium/src/main/ets/pages/PhoneNativeSelection.ets'),
                       ('ets/PhonePrivacy.ets', 'chromium/src/main/ets/pages/PhonePrivacy.ets'),
                       ('ets/PhoneOmnibox.ets', 'chromium/src/main/ets/pages/PhoneOmnibox.ets'),
                       ('ets/PhoneGroupBar.ets', 'chromium/src/main/ets/pages/PhoneGroupBar.ets'),
                       ('ets/PhoneTabStrip.ets', 'chromium/src/main/ets/pages/PhoneTabStrip.ets'),
                       ('ets/PhoneInactivePolicy.ets', 'chromium/src/main/ets/pages/PhoneInactivePolicy.ets'),
                       ('ets/PhoneInactiveTabs.ets', 'chromium/src/main/ets/pages/PhoneInactiveTabs.ets'),
                       ('ets/PhoneGroupDialogs.ets', 'chromium/src/main/ets/pages/PhoneGroupDialogs.ets'),
                       ('ets/PhoneGroupListRow.ets', 'chromium/src/main/ets/pages/PhoneGroupListRow.ets'),
                       ('ets/PhoneHubSelection.ets', 'chromium/src/main/ets/pages/PhoneHubSelection.ets'),
                       ('ets/PhoneTileMenu.ets', 'chromium/src/main/ets/pages/PhoneTileMenu.ets'),
                       ('ets/PhoneBrowser.ets', 'chromium/src/main/ets/pages/PhoneBrowser.ets')]:
        copy(PHONE / name, project / dest)
    if multiprocess:
        stage_fork_policy(project, args.phone_renderer_limit or 4,
                          args.phone_process_per_site, args.phone_v8_optimize_for_size)
    stage_domain_suffixes(port, project)
    # The starting window draws at intrinsic pixel size. Its density variants
    # in phone/resources are separate from both high-resolution launcher icons.
    shutil.copytree(PHONE / 'app-resources', project / 'AppScope/resources', dirs_exist_ok=True)
    shutil.copytree(PHONE / 'resources', project / 'chromium/src/main/resources', dirs_exist_ok=True)
    pages = project / 'chromium/src/main/resources/base/profile/main_pages.json'
    shared_pages = json.loads(pages.read_text())['src']
    pages.write_text(json.dumps({'src': ['pages/PhoneBrowser'] + shared_pages}))
    for language in ('base', 'zh_CN'):
        path = project / f'AppScope/resources/{language}/element/phone.json'
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps({'string': [{'name': 'phone_app_name', 'value': 'Chromium'}]}))

    subprocess.run(['bash', project / 'scripts/prepare_chromium_runtime.sh',
                    port / 'src', port / 'src/out/OHOS'], check=True)
    sys.path.insert(0, str(port / 'scripts'))
    from verify_hap_contents import allocated_sections

    copy(runtime / 'resources.pak', project / 'web_engine/src/main/resources/resfile/resources.pak')
    if args.phone_v8_39bit:
        # prepare_chromium_runtime staged the desktop snapshot. The engine and
        # its startup snapshot must use the same sandboxed pointer layout.
        copy(runtime / 'snapshot_blob.bin', project / 'web_engine/src/main/resources/resfile/snapshot_blob.bin')
    native, libs = stage_phone_libraries(project, runtime, port, args)
    if multiprocess:
        launch_helper = (project / 'web_engine/src/main/ets/utils/CmdArgsHelper.ets').read_bytes()
    subprocess.run(['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass',
                    '-File', win(PHONE / 'build.ps1'), '-Project', win(project),
                    '-Studio', win(args.studio)], check=True)
    output = project / 'chromium/build/default/outputs/default'
    kinds = ['unsigned'] if not args.build_profile else ['unsigned', 'signed']
    artifacts = PHONE / 'outputs'
    if probe:
        artifacts /= probe_name
    elif args.experimental_phone_fork:
        artifacts /= 'phone-fork'
        if args.phone_v8_39bit:
            artifacts /= 'v8-39bit'
        if args.phone_renderer_limit is not None:
            artifacts /= f'limit-{args.phone_renderer_limit}'
        if args.phone_process_per_site:
            artifacts /= 'per-site'
        if args.phone_v8_optimize_for_size:
            artifacts /= 'v8-size'
    elif args.native_passkeys:
        artifacts /= 'native-passkeys'
    elif args.without_native_passkeys:
        artifacts /= 'compat'
    expected_libraries = {lib: allocated_sections(native / lib) for lib in libs}
    if multiprocess:
        for lib, sections in expected_libraries.items():
            if allocated_sections(runtime / lib) != sections:
                raise ValueError(f'Staged native code differs from the phone fork runtime: {lib}')
    with verified_outputs(output, artifacts, kinds) as packages:
        for hap in packages:
            with ZipFile(hap) as archive, TemporaryDirectory() as temp:
                metadata = json.loads(archive.read('module.json'))
                if args.phone_v8_39bit:
                    check_v8_hap_resources(archive, runtime)
                if ('libs/arm64-v8a/libchildprobe.so' in archive.namelist()) != probe:
                    raise ValueError('Unexpected child process probe packaging')
                abc = archive.read('ets/modules.abc')
                if not args.child_process_probe:
                    if archive.read('resources/rawfile/phone_fork.LICENSE') != (port / 'phone/fork/LICENSE').read_bytes():
                        raise ValueError('Incorrect phone fork license in phone HAP')
                if (b'--ohos-phone-fork' in abc) != multiprocess:
                    raise ValueError('Unexpected phone fork launch policy')
                if (b'/phoneCriticalMemory' in abc) != multiprocess:
                    raise ValueError('Unexpected phone fork memory notification policy')
                if (b'--ohos-phone-v8-optimize-for-size' in abc) != args.phone_v8_optimize_for_size:
                    raise ValueError('Unexpected V8 size trial in phone HAP')
                if multiprocess:
                    check_fork_launch_options(launch_helper, abc)
                    limits = [n for n in FORK_LIMITS if f'--renderer-process-limit={n}'.encode() in abc]
                    if limits != [args.phone_renderer_limit or 4]:
                        raise ValueError('Unexpected renderer reuse threshold in phone HAP')
                    if (b'--process-per-site' in abc) != args.phone_process_per_site:
                        raise ValueError('Unexpected process-per-site configuration in phone HAP')
                check_passkey_permission(metadata['module'], web_fido)
                summary = json.loads(archive.read('pack.info'))['summary']['app']
                for key in ('bundleName', 'versionName', 'versionCode'):
                    if metadata['app'][key] != identity[key]:
                        raise ValueError(f'Unexpected {key} in module.json')
                if (summary['bundleName'] != identity['bundleName'] or
                        summary['version']['name'] != identity['versionName'] or
                        summary['version']['code'] != identity['versionCode']):
                    raise ValueError('Unexpected phone bundle or version in pack.info')
                expected_devices = ['phone', 'tablet'] if multiprocess else ['phone']
                if sorted(metadata['module']['deviceTypes']) != expected_devices:
                    raise ValueError('Unexpected device types in phone HAP')
                if [ability['name'] for ability in metadata['module']['abilities']] != ['EntryAbility']:
                    raise ValueError('The phone HAP must have one browser UIAbility')
                if any(Path(name).name in {'libphoneprivate.so', 'libphoneprivate158.so'} for name in archive.namelist()):
                    raise ValueError('The phone HAP contains a second incognito runtime')
                assert archive.testzip() is None
                for lib in libs:
                    member = 'libs/arm64-v8a/' + lib
                    if archive.namelist().count(member) != 1:
                        raise ValueError(f'Expected one {lib} in the phone HAP')
                    packed = archive.extract(member, temp)
                    if allocated_sections(Path(packed)) != expected_libraries[lib]:
                        raise ValueError(f'Packaged native code differs from phone build: {lib}')
    if not args.build_profile:
        (artifacts / 'Chromium_phone_signed.hap').unlink(missing_ok=True)


if __name__ == '__main__':
    main()
