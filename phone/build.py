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


def copy(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def win(path):
    return subprocess.check_output(['wslpath', '-w', str(path)], text=True).strip()


def stage_shared_sources(project):
    project.mkdir(parents=True, exist_ok=True)
    paths = ['AppScope', 'chromium', 'web_engine', 'hvigor', 'hvigorfile.ts',
             'oh-package*.json5', 'scripts/prepare_chromium_runtime.sh']
    with subprocess.Popen(['git', 'archive', DESKTOP_BASE, '--', *paths], cwd=ROOT,
                          stdout=subprocess.PIPE) as process:
        with tarfile.open(fileobj=process.stdout, mode='r|') as archive:
            archive.extractall(project, filter='data')
        if process.wait():
            raise RuntimeError('Cannot stage shared sources for the phone build')
    # The per-display capabilities must match the shared native ScreenAdapter.
    display_adapter = Path('web_engine/src/main/ets/adapter/DisplayAdapter.ets')
    copy(ROOT / display_adapter, project / display_adapter)
    subprocess.run(['patch', '--batch', '--forward', '--fuzz=0', '-p1',
                    '-i', PHONE / 'native/phone-hap.patch'], cwd=project, check=True)


FIDO_PERMISSION = 'ohos.permission.ACCESS_FIDO2_ONLINEAUTH'


def configure_passkeys(project):
    # Restricted system_grant. Only the phone entry HAP should request it,
    # and only when the developer has provisioned this bundle for web FIDO2.
    manifest = project / 'chromium/src/main/module.json5'
    data = json.loads(manifest.read_text())
    permissions = data['module'].setdefault('requestPermissions', [])
    if not any(item.get('name') == FIDO_PERMISSION for item in permissions):
        permissions.append({'name': FIDO_PERMISSION})
    manifest.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=Path, default=ROOT.parent / 'chromium158-ohos')
    parser.add_argument('--studio', type=Path, default=Path('/mnt/c/Program Files/Huawei/DevEco Studio'))
    parser.add_argument('--reuse-phone-engine', action='store_true',
                        help='Reuse the two libraries already built by build-engine.sh')
    parser.add_argument('--native-passkeys', action='store_true',
                        help='Declare the restricted web FIDO2 permission (approved profile required)')
    parser.add_argument('--build-profile', type=Path,
                        help='Optional Hvigor profile configured for the phone bundle')
    args = parser.parse_args()
    project = PHONE / 'build/project'
    port = args.port.resolve()
    if not args.reuse_phone_engine:
        subprocess.run(['bash', PHONE / 'build-engine.sh', port, args.studio], check=True)

    # Materialize a separate DevEco project. The desktop signing profile and
    # desktop build outputs are never inputs to the phone build.
    stage_shared_sources(project)

    if args.build_profile:
        profile = project / 'build-profile.json5'
        if args.build_profile.resolve() != profile.resolve():
            copy(args.build_profile, profile)
    else:
        template = subprocess.check_output(['git', 'show', DESKTOP_BASE + ':build-profile.json5'], cwd=ROOT)
        (project / 'build-profile.json5').write_bytes(template)
    for name, dest in [('hvigorfile.ts', 'chromium/hvigorfile.ts'),
                       ('app.json5', 'AppScope/app.json5'),
                       ('module.json5', 'chromium/src/main/module.json5'),
                       ('engine-module.json5', 'web_engine/src/main/module.json5'),
                       ('ets/EntryAbility.ets', 'chromium/src/main/ets/entryability/EntryAbility.ets'),
                       ('ets/PhonePrivateTab.ets', 'chromium/src/main/ets/pages/PhonePrivateTab.ets'),
                       ('ets/PhonePrivateFill.ets', 'chromium/src/main/ets/pages/PhonePrivateFill.ets'),
                       ('ets/PhonePreference.ets', 'chromium/src/main/ets/pages/PhonePreference.ets'),
                       ('ets/PhoneNotice.ets', 'web_engine/src/main/ets/utils/PhoneNotice.ets'),
                       ('ets/PhoneSnackbar.ets', 'chromium/src/main/ets/pages/PhoneSnackbar.ets'),
                       ('ets/PhoneMotion.ets', 'chromium/src/main/ets/pages/PhoneMotion.ets'),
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
                       ('ets/PhoneDownloads.ets', 'chromium/src/main/ets/pages/PhoneDownloads.ets'),
                       ('ets/PhoneLibrary.ets', 'chromium/src/main/ets/pages/PhoneLibrary.ets'),
                       ('ets/PhoneLayout.ets', 'chromium/src/main/ets/pages/PhoneLayout.ets'),
                       ('ets/PhoneThemeColors.ets', 'chromium/src/main/ets/pages/PhoneThemeColors.ets'),
                       ('ets/PhoneWallpaper.ets', 'chromium/src/main/ets/pages/PhoneWallpaper.ets'),
                       ('ets/PhoneSecurityModel.ets', 'chromium/src/main/ets/pages/PhoneSecurityModel.ets'),
                       ('ets/PhoneSync.ets', 'chromium/src/main/ets/pages/PhoneSync.ets'),
                       ('ets/PhoneVault.ets', 'chromium/src/main/ets/pages/PhoneVault.ets'),
                       ('ets/PhonePrivacy.ets', 'chromium/src/main/ets/pages/PhonePrivacy.ets'),
                       ('ets/PhoneOmnibox.ets', 'chromium/src/main/ets/pages/PhoneOmnibox.ets'),
                       ('ets/PhoneTabStrip.ets', 'chromium/src/main/ets/pages/PhoneTabStrip.ets'),
                       ('ets/PhoneBrowser.ets', 'chromium/src/main/ets/pages/PhoneBrowser.ets')]:
        copy(PHONE / name, project / dest)
    if args.native_passkeys:
        configure_passkeys(project)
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
    for kind in kinds:
        hap = output / f'chromium-default-{kind}.hap'
        with ZipFile(hap) as archive, TemporaryDirectory() as temp:
            metadata = json.loads(archive.read('module.json'))
            requests = metadata['module'].get('requestPermissions', [])
            if any(item.get('name') == FIDO_PERMISSION for item in requests) != args.native_passkeys:
                raise ValueError('Incorrect FIDO2 permission in phone HAP')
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
        (PHONE / 'outputs/Chromium_phone_signed.hap').unlink(missing_ok=True)


if __name__ == '__main__':
    main()
