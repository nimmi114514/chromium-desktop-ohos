"""Check that renderer reuse experiments cannot affect regular phone packages."""
from itertools import product
import json
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from phone.build import PHONE, ROOT, stage_fork_policy, stage_manifests


class PhoneForkBuildTest(unittest.TestCase):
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
        patch = (PHONE / 'native/phone-hap.patch').read_text()
        start = patch.index(f'diff --git a/{relative} ')
        helper_patch = patch[start:].split('\ndiff --git ', 1)[0] + '\n'
        with TemporaryDirectory() as directory:
            project = Path(directory)
            helper = project / relative
            helper.parent.mkdir(parents=True)
            helper.write_bytes((ROOT / relative).read_bytes())
            subprocess.run(['patch', '--batch', '--fuzz=0', '-p1'], cwd=project,
                           input=helper_patch, text=True, check=True)
            regular = helper.read_text()
            self.assertNotIn('--renderer-process-limit', regular)
            self.assertNotIn('--ohos-phone-fork', regular)
            for limit, per_site, size_trial in product((2, 3, 4), (False, True), (False, True)):
                with self.subTest(limit=limit, per_site=per_site, size_trial=size_trial):
                    helper.write_text(regular)
                    stage_fork_policy(project, limit, per_site, size_trial)
                    staged = helper.read_text()
                    self.assertEqual(re.findall(r'--renderer-process-limit=(\d+)', staged),
                                     [str(limit)])
                    self.assertEqual('--process-per-site' in staged, per_site)
                    self.assertEqual('--ohos-phone-v8-optimize-for-size' in staged, size_trial)
                    self.assertEqual(staged.count('--enable-features'), regular.count('--enable-features'))
                    self.assertIn('--ohos-phone-fork', staged)
                    self.assertIn('--ohos-phone-renderer-fallback', staged)
            helper.write_text(regular)
            with self.assertRaises(ValueError):
                stage_fork_policy(project, 1)
            self.assertEqual(helper.read_text(), regular)

    def test_limit_requires_opt_in(self):
        modes = ([], ['--phone-fork-probe'], ['--child-process-probe'])
        policies = (['--phone-renderer-limit', '2'], ['--phone-process-per-site'],
                    ['--phone-v8-optimize-for-size'])
        for flags, policy in product(modes, policies):
            with self.subTest(flags=flags, policy=policy):
                result = subprocess.run(
                    [sys.executable, '-B', PHONE / 'build.py', *flags, *policy],
                    text=True, capture_output=True)
                self.assertEqual(result.returncode, 2)
                self.assertIn('requires --experimental-phone-fork', result.stderr)
