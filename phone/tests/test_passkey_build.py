"""Run with python3 -B -m unittest phone.tests.test_passkey_build."""
import json
import subprocess
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from phone.build import (ENTRY_MANIFEST, FIDO_PERMISSION, PHONE, PHONE_MANIFESTS,
                         check_passkey_permission, prepare_signing_profile,
                         profile_has_web_fido, stage_manifests)


class PhonePasskeyBuildTest(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.project = Path(directory.name)
        self.profile = self.project / 'build-profile.json5'
        self.profile.write_text(json.dumps({'app': {
            'products': [{'name': 'default', 'signingConfig': 'phone'}],
            'signingConfigs': [
                {'name': 'other', 'material': {'profile': 'other.p7b'}},
                {'name': 'phone', 'material': {'profile': 'phone.p7b'}}]
        }}))
        self.bundle = json.loads((PHONE / 'app.json5').read_text())['app']['bundleName']

    def inspect(self, bundle, permissions):
        contents = json.dumps({'bundle-info': {'bundle-name': bundle},
                               'acls': {'allowed-acls': permissions}}).encode()
        with patch('phone.build.subprocess.run') as run:
            run.return_value.stdout = contents
            outcome = profile_has_web_fido(self.profile, self.project)
            self.assertEqual(run.call_args.args[0][-1], self.project / 'phone.p7b')
            return outcome

    def test_permission_must_be_granted_to_the_phone_bundle(self):
        self.assertIs(self.inspect(self.bundle, [FIDO_PERMISSION]), True)
        self.assertIs(self.inspect(self.bundle, []), False)
        self.assertIs(self.inspect(self.bundle, [FIDO_PERMISSION + '_OTHER']), False)
        self.assertIsNone(self.inspect('com.example.other', [FIDO_PERMISSION]))

    def test_uninspectable_provision_is_not_treated_as_a_grant(self):
        with patch('phone.build.subprocess.run', side_effect=subprocess.CalledProcessError(1, 'openssl')):
            self.assertIsNone(profile_has_web_fido(self.profile, self.project))

    def test_deveco_project_keeps_permission_and_local_signing_config(self):
        initial = self.profile.read_bytes()
        stage_manifests(self.project, True)
        prepare_signing_profile(self.project, None)
        prepare_signing_profile(self.project, self.profile)
        self.assertEqual(self.profile.read_bytes(), initial)
        for source, dest in PHONE_MANIFESTS.items():
            self.assertEqual((self.project / dest).read_bytes(), (PHONE / source).read_bytes())
        module = json.loads((self.project / ENTRY_MANIFEST).read_bytes())['module']
        self.assertEqual([p['name'] for p in module['requestPermissions']].count(FIDO_PERMISSION), 1)

    def test_compatibility_variant_only_removes_fido_in_its_own_project(self):
        stage_manifests(self.project, True)
        original = (self.project / ENTRY_MANIFEST).read_bytes()
        compat = self.project / 'compat-project'
        sources = self.project / 'sources'
        sources.mkdir()
        for source in PHONE_MANIFESTS:
            (sources / source).write_bytes((PHONE / source).read_bytes())
        data = json.loads(original)
        internet = {'name': 'ohos.permission.INTERNET'}
        data['module']['requestPermissions'].append(internet)
        (sources / 'module.json5').write_text(json.dumps(data))
        with patch('phone.build.PHONE', sources):
            stage_manifests(compat, False)
        module = json.loads((compat / ENTRY_MANIFEST).read_bytes())['module']
        self.assertEqual([p['name'] for p in module['requestPermissions']],
                         ['ohos.permission.KEEP_BACKGROUND_RUNNING',
                          'ohos.permission.VIBRATE',
                          'ohos.permission.READ_PASTEBOARD',
                          'ohos.permission.ACCESS_BLUETOOTH',
                          'ohos.permission.kernel.ALLOW_WRITABLE_CODE_MEMORY',
                          internet['name']])
        self.assertIn('dataTransfer', module['abilities'][0]['backgroundModes'])
        self.assertEqual((self.project / ENTRY_MANIFEST).read_bytes(), original)

    def test_reject_missing_duplicate_and_unexpected_permissions(self):
        for count, enabled in ((0, True), (2, True), (1, False)):
            with self.subTest(count=count, enabled=enabled), self.assertRaises(ValueError):
                check_passkey_permission({'requestPermissions': [{'name': FIDO_PERMISSION}] * count}, enabled)
