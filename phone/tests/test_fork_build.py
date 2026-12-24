"""Check that renderer reuse experiments cannot affect regular phone packages."""
from itertools import product
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

from phone.build import PHONE, ROOT, stage_fork_policy


class PhoneForkBuildTest(unittest.TestCase):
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
            for limit, per_site in product((2, 3, 4), (False, True)):
                with self.subTest(limit=limit, per_site=per_site):
                    helper.write_text(regular)
                    stage_fork_policy(project, limit, per_site)
                    staged = helper.read_text()
                    self.assertEqual(re.findall(r'--renderer-process-limit=(\d+)', staged),
                                     [str(limit)])
                    self.assertEqual('--process-per-site' in staged, per_site)
                    self.assertIn('--ohos-phone-fork', staged)
                    self.assertIn('--ohos-phone-renderer-fallback', staged)
            helper.write_text(regular)
            with self.assertRaises(ValueError):
                stage_fork_policy(project, 1)
            self.assertEqual(helper.read_text(), regular)

    def test_limit_requires_opt_in(self):
        modes = ([], ['--phone-fork-probe'], ['--child-process-probe'])
        policies = (['--phone-renderer-limit', '2'], ['--phone-process-per-site'])
        for flags, policy in product(modes, policies):
            with self.subTest(flags=flags, policy=policy):
                result = subprocess.run(
                    [sys.executable, '-B', PHONE / 'build.py', *flags, *policy],
                    text=True, capture_output=True)
                self.assertEqual(result.returncode, 2)
                self.assertIn('requires --experimental-phone-fork', result.stderr)
