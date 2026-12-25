"""Offline tests for the API 26 aggregate memory sampler."""

from unittest import TestCase
from unittest.mock import Mock

from phone.experiments.phone_fork.bench.memory import sample


TREE = '93 11\nPID PPID\n 11  1\n 93 11\n  7 93\n 19 1'
REPORT = """NEXT
CrForkRenderer
  .so 20 0 0 0 15 0
 Total 100 0 0 0 0 0
NEXT
browser
  .so 50 0 0 0 23 0
 Total 200 0 0 0 0 0
NEXT
ohos-fork-serve
  .so 10 0 0 0 3 0
 Total 30 0 0 0 0 0"""


class ForkMemoryTest(TestCase):
    def test_pidof_may_include_children(self):
        data = sample(Mock(side_effect=[TREE, REPORT, TREE]))
        self.assertEqual(data['processes'], 3)
        self.assertEqual(data['renderers'], 1)
        self.assertEqual(data['tree_pss'], 330)
        self.assertEqual(data['browser_pss'], 200)
        self.assertEqual(data['so_pss'], 80)
        self.assertEqual(data['so_private_dirty'], 41)
        self.assertEqual(data['median_renderer_so_private_dirty'], 15)

    def test_incomplete_or_replaced_processes_are_rejected(self):
        for report, after in [(REPORT.rsplit('NEXT', 1)[0], TREE),
                              (REPORT.replace('.so', '.other'), TREE),
                              (REPORT, TREE.replace('7 93', '8 93'))]:
            with self.assertRaises(ValueError):
                sample(Mock(side_effect=[TREE, report, after]))

    def test_windows_hdc_line_endings(self):
        responses = [text.replace('\n', '\r\n') for text in (TREE, REPORT, TREE)]
        windows = sample(Mock(side_effect=responses))
        self.assertEqual(windows['tree_pss'], 330)
        self.assertEqual(windows['renderers'], 1)
