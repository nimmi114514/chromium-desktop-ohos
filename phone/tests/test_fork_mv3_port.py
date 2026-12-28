"""Stage and exercise the MV3 port fixture with a virtual clock, without a device."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from unittest import TestCase, skipUnless

from phone.experiments.phone_fork.bench import mv3_port


PAGE = 'http://127.0.0.1:18797/test-012345abcdef/hold'


class MV3PortTest(TestCase):
    def setUp(self):
        temporary = TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / 'extensions'

    def test_only_one_minimal_extension_and_no_overwrite(self):
        mv3_port.stage(self.root)
        folder = self.root / 'mv3_1'
        self.assertEqual(list(self.root.iterdir()), [folder])
        self.assertEqual({file.name for file in folder.iterdir()}, {'manifest.json', 'worker.js', 'panel.js'})
        manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
        self.assertEqual(manifest['manifest_version'], 3)
        self.assertNotIn('permissions', manifest)
        self.assertNotIn('host_permissions', manifest)
        self.assertEqual(manifest['background'], {'service_worker': 'worker.js'})
        self.assertEqual(manifest['content_scripts'], [{
            'matches': ['http://127.0.0.1/hold*'],
            'include_globs': [mv3_port.PAGE + suffix for suffix in
                              ('', '?case=idle', '?case=active', '?case=once')],
            'js': ['panel.js'],
        }])
        with self.assertRaises(FileExistsError):
            mv3_port.stage(self.root, PAGE)

    def test_reject_other_origins_and_extra_input_before_writing(self):
        for url in (
                'http://localhost:18797/hold', 'http://127.0.0.1:18797@localhost/hold',
                'http://127.0.0.1:80/hold', 'http://127.0.0.1:65536/hold',
                'http://127.0.0.1:18797/test-123/hold', PAGE + '*', PAGE + '?case=idle',
                PAGE + '#once', PAGE + '/extra'):
            with self.subTest(url=url), self.assertRaises(ValueError):
                mv3_port.stage(self.root, url)
            self.assertFalse(self.root.exists())

    def test_six_explicit_fixtures_share_only_the_local_trial_urls(self):
        for count in (0, 2, 5, 7, True, 6.0):
            with self.subTest(count=count), self.assertRaises(ValueError):
                mv3_port.stage(self.root, PAGE, count=count)
            self.assertFalse(self.root.exists())
        with self.assertRaises(ValueError):
            mv3_port.stage(self.root, PAGE + '?case=mixed', count=6)
        self.assertFalse(self.root.exists())
        subprocess.run([sys.executable, '-B', mv3_port.__file__, self.root, '--url', PAGE, '--count', '6'],
                       check=True, timeout=10)
        self.assertEqual({p.name for p in self.root.iterdir()}, {f'mv3_{i}' for i in range(1, 7)})
        names = set()
        for folder in self.root.iterdir():
            self.assertEqual({p.name for p in folder.iterdir()}, {'manifest.json', 'worker.js', 'panel.js'})
            manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
            names.add(manifest['name'])
            self.assertEqual(set(manifest), {'manifest_version', 'version', 'name', 'background', 'content_scripts'})
            self.assertEqual(manifest['background'], {'service_worker': 'worker.js'})
            self.assertEqual(manifest['content_scripts'], [{
                'matches': ['http://127.0.0.1/test-012345abcdef/hold*'],
                'include_globs': [PAGE + suffix for suffix in
                                  ('', '?case=idle', '?case=active', '?case=once', '?case=mixed')],
                'js': ['panel.js'],
            }])
        self.assertEqual(len(names), 6)
        with self.assertRaises(FileExistsError):
            mv3_port.stage(self.root, PAGE, count=6)

    @skipUnless(shutil.which('node'), 'Node.js required for the JS fixture')
    def test_cli_and_ui_worker_protocol(self):
        subprocess.run([sys.executable, '-B', mv3_port.__file__, self.root, '--url', PAGE],
                       check=True, timeout=10)
        folder = self.root / 'mv3_1'
        manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
        self.assertEqual(manifest['content_scripts'][0]['matches'],
                         ['http://127.0.0.1/test-012345abcdef/hold*'])
        self.assertIn(PAGE + '?case=idle', manifest['content_scripts'][0]['include_globs'])
        batch = self.root.parent / 'batch'
        mv3_port.stage(batch, PAGE, count=6)
        subprocess.run(['node', Path(__file__).with_suffix('.cjs'), folder, PAGE, batch],
                       check=True, timeout=10)
