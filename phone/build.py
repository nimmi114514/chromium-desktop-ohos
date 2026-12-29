#!/usr/bin/env python3
"""Assemble the phone-only HAP from shared sources using the Windows API 26 SDK."""
import argparse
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


def win(path):
    return subprocess.check_output(['wslpath', '-w', str(path)], text=True).strip()


def check_passkey_permission(module, enabled):
    permissions = module.get('requestPermissions', [])
    if sum(item.get('name') == FIDO_PERMISSION for item in permissions) != int(enabled):
        raise ValueError(f'Expected {int(enabled)} declaration(s) of {FIDO_PERMISSION}')


def stage_manifests(project, native_passkeys):
    # DevEco reads these files independently of Hvigor during automatic signing.
    # Never expose an intermediate desktop manifest, or reuse its timestamp.
    for source, relative in PHONE_MANIFESTS.items():
        contents = (PHONE / source).read_bytes()
        if relative == ENTRY_MANIFEST:
            data = json.loads(contents)
            module = data['module']
            check_passkey_permission(module, True)
            if not native_passkeys:
                other = [p for p in module.pop('requestPermissions') if p.get('name') != FIDO_PERMISSION]
                if other:
                    module['requestPermissions'] = other
                contents = (json.dumps(data, indent=2, ensure_ascii=False) + '\n').encode()
        path = project / relative
        if not path.exists() or path.read_bytes() != contents:
            path.parent.mkdir(parents=True, exist_ok=True)
            with TemporaryDirectory(dir=path.parent) as temp:
                staged = Path(temp) / path.name
                staged.write_bytes(contents)
                staged.replace(path)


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
    # Keep launch retries, command IDs and the status bar bridge shared.
    for path in ('adapter/DisplayAdapter.ets', 'utils/CmdArgsHelper.ets',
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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=Path, default=ROOT.parent / 'chromium158-ohos')
    parser.add_argument('--studio', type=Path, default=Path('/mnt/c/Program Files/Huawei/DevEco Studio'))
    parser.add_argument('--reuse-phone-engine', action='store_true',
                        help='Reuse the two libraries already built by build-engine.sh')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--native-passkeys', action='store_true',
                      help='Keep the native-passkeys output subdirectory for existing scripts')
    mode.add_argument('--without-native-passkeys', action='store_true',
                      help='Build in a separate compatibility project for profiles without the web FIDO2 grant')
    parser.add_argument('--build-profile', type=Path,
                        help='Optional Hvigor profile configured for the phone bundle')
    args = parser.parse_args()
    web_fido = not args.without_native_passkeys
    project = PHONE / 'build' / ('project' if web_fido else 'compat-project')
    stage_manifests(project, web_fido)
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
    if not args.reuse_phone_engine:
        subprocess.run(['bash', PHONE / 'build-engine.sh', port, args.studio], check=True)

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
                       ('ets/PhonePrivateFill.ets', 'chromium/src/main/ets/pages/PhonePrivateFill.ets'),
                       ('ets/PhonePreference.ets', 'chromium/src/main/ets/pages/PhonePreference.ets'),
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

    copy(PHONE / 'build/runtime/resources.pak', project / 'web_engine/src/main/resources/resfile/resources.pak')
    native = project / 'chromium/libs/arm64-v8a'
    libs = ['libadapter.so', 'libchrome_main_web.so']
    for lib in libs:
        copy(PHONE / 'build/runtime' / lib, native / lib)
    subprocess.run(['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass',
                    '-File', win(PHONE / 'build.ps1'), '-Project', win(project),
                    '-Studio', win(args.studio)], check=True)
    output = project / 'chromium/build/default/outputs/default'
    identity = json.loads((PHONE / 'app.json5').read_text())['app']
    kinds = ['unsigned'] if not args.build_profile else ['unsigned', 'signed']
    artifacts = PHONE / 'outputs'
    if args.native_passkeys:
        artifacts /= 'native-passkeys'
    elif args.without_native_passkeys:
        artifacts /= 'compat'
    for kind in kinds:
        hap = output / f'chromium-default-{kind}.hap'
        with ZipFile(hap) as archive, TemporaryDirectory() as temp:
            metadata = json.loads(archive.read('module.json'))
            check_passkey_permission(metadata['module'], web_fido)
            assert metadata['app']['bundleName'] == identity['bundleName']
            assert metadata['module']['deviceTypes'] == ['phone']
            assert metadata['app']['versionName'] == identity['versionName']
            assert metadata['app']['versionCode'] == identity['versionCode']
            if [ability['name'] for ability in metadata['module']['abilities']] != ['EntryAbility']:
                raise ValueError('The phone HAP must have one browser UIAbility')
            if any(Path(name).name in {'libphoneprivate.so', 'libphoneprivate158.so'} for name in archive.namelist()):
                raise ValueError('The phone HAP contains a second incognito runtime')
            assert archive.testzip() is None
            for lib in libs:
                packed = archive.extract('libs/arm64-v8a/' + lib, temp)
                if allocated_sections(Path(packed)) != allocated_sections(native / lib):
                    raise ValueError(f'Packaged native code differs from phone build: {lib}')
        dest = artifacts / f'Chromium_phone_{kind}.hap'
        dest.parent.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(dir=dest.parent) as stage:
            staged = Path(stage) / dest.name
            shutil.copy2(hap, staged)
            staged.replace(dest)
        print(dest, flush=True)
    if not args.build_profile:
        (artifacts / 'Chromium_phone_signed.hap').unlink(missing_ok=True)


if __name__ == '__main__':
    main()
