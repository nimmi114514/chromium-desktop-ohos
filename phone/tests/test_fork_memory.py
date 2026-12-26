"""Offline tests for the API 26 aggregate memory sampler."""

import json
from unittest import TestCase
from unittest.mock import Mock, patch

from phone.experiments.phone_fork.bench.memory import main, sample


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
ROLE_REPORT = '''NEXT
CrForkRenderer
  native   heap 17 3 4 5 6 8 7
 AnonPage other 13 3 4 5 6 8 7
 .so 20 4 5 6 15 9 1
 Total 100 11 12 21 42 36 15
NEXT
browser
 NaTiVe Heap 27 3 4 5 6 8 7
 AnonPAGE\tOther 23 3 4 5 6 8 7
 .SO 50 4 5 6 23 9 1
 TOTAL 200 11 12 25 48 37 16
NEXT
ohos-fork-server
 .so 10 4 5 6 3 9 1
 ANONPAGE     OTHER 1 0 0 0 0 0 0
 native heap 2 0 0 0 0 0 0
 total 30 1 2 3 10 5 4'''


class ForkMemoryTest(TestCase):
    def test_pidof_may_include_children(self):
        data = sample(Mock(side_effect=[TREE, REPORT, TREE]))
        self.assertEqual(data['processes'], 3)
        self.assertEqual(data['renderers'], 1)
        self.assertEqual(data['tree_pss'], 330)
        self.assertEqual(data['browser_pss'], 200)
        self.assertEqual(data['renderer_pss'], 100)
        self.assertEqual(data['largest_renderer_pss'], 100)
        self.assertEqual(data['so_pss'], 80)
        self.assertEqual(data['so_private_dirty'], 41)
        self.assertEqual(data['median_renderer_so_private_dirty'], 15)
        self.assertNotIn('by_role', data)

    def test_incomplete_or_replaced_processes_are_rejected(self):
        for report, after in [(REPORT.rsplit('NEXT', 1)[0], TREE),
                              (REPORT.replace('.so', '.other'), TREE),
                              (REPORT, TREE.replace('7 93', '8 93'))]:
            with self.assertRaises(ValueError):
                sample(Mock(side_effect=[TREE, report, after]))

    def test_same_pids_with_changed_parents_are_rejected(self):
        for after in (TREE.replace('7 93', '7 11'), TREE.replace('11  1', '11  2')):
            with self.assertRaises(ValueError):
                sample(Mock(side_effect=[TREE, REPORT, after]))

    def test_unrelated_process_changes_do_not_invalidate_sample(self):
        after = TREE.replace('19 1', '19 2')
        shell = Mock(side_effect=[TREE, REPORT, after])
        self.assertEqual(sample(shell)['tree_pss'], 330)
        self.assertEqual(shell.call_count, 3)

    def test_rejects_incomplete_or_inconsistent_memory_rows(self):
        for old, new in [('Total 100 0 0 0 0 0', 'Total 100'),
                         ('.so 20 0 0 0 15 0', '.so 20 0 0 0'),
                         ('Total 100', 'Total 19'),
                         ('Total 100', 'Total -100'),
                         ('.so 20', '.so -20'),
                         ('0 15 0', '0 -15 0')]:
            with self.subTest(replacement=new), self.assertRaises(ValueError):
                sample(Mock(side_effect=[TREE, REPORT.replace(old, new), TREE]))

    def test_rejects_unassigned_child_roles(self):
        for name in ('ohos-fork-child', 'ohos-fork-load', 'ohos-fork-entry'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                sample(Mock(side_effect=[TREE, REPORT.replace('CrForkRenderer', name), TREE]))

    def test_browser_alone_with_no_extra_columns(self):
        tree = '11\nPID PPID\n11 1'
        report = 'NEXT\nbrowser\n .so 20 0 0 0 15\n TOTAL 100 0 0 0 15'
        data = sample(Mock(side_effect=[tree, report, tree]))
        self.assertEqual(data['tree_pss'], 100)
        self.assertEqual(data['renderers'], 0)
        self.assertIsNone(data['median_renderer_so_private_dirty'])

    def test_windows_hdc_line_endings(self):
        responses = [text.replace('\n', '\r\n') for text in (TREE, REPORT, TREE)]
        windows = sample(Mock(side_effect=responses))
        self.assertEqual(windows['tree_pss'], 330)
        self.assertEqual(windows['renderers'], 1)

    def test_renderer_pss_excludes_browser_and_utility(self):
        report = REPORT.replace('ohos-fork-serve', 'CrForkRenderer')
        data = sample(Mock(side_effect=[TREE, report, TREE]))
        self.assertEqual(data['renderer_pss'], 130)
        self.assertEqual(data['largest_renderer_pss'], 100)
        report = REPORT.replace('CrForkRenderer', 'CrForkUtility')
        data = sample(Mock(side_effect=[TREE, report, TREE]))
        self.assertEqual(data['renderer_pss'], 0)
        self.assertEqual(data['largest_renderer_pss'], 0)

    def test_role_totals_use_only_known_process_names(self):
        tree = '11\nPID PPID\n11 1\n12 11\n13 12\n14 12\n15 12\n16 12'
        report = '''NEXT
CrForkRenderer
 native heap 12 0 0 0 0 0 0
 AnonPage other 21 0 0 0 0 0 0
 .so 33 4 5 6 19 1 1
 Total 90 11 12 13 40 17 7
NEXT
ohos-fork-serve
 native heap 2 0 0 0 0 0 0
 AnonPage other 3 0 0 0 0 0 0
 .so 9 4 5 6 2 1 1
 Total 20 0 1 2 7 12 6
NEXT
CrForkRenderer
 native heap 5 0 0 0 0 0 0
 AnonPage other 7 0 0 0 0 0 0
 .so 11 4 5 6 3 1 1
 Total 40 11 12 7 16 11 5
NEXT
CrForkRenderer
 native heap 3 0 0 0 0 0 0
 AnonPage other 6 0 0 0 0 0 0
 .so 8 4 5 6 4 1 1
 Total 30 11 12 4 15 13 3
NEXT
CrForkUtility
 native heap 1 0 0 0 0 0 0
 AnonPage other 2 0 0 0 0 0 0
 .so 6 4 5 6 3 1 1
 Total 25 11 12 3 10 8 2
NEXT
ExtensionWorker
 native heap 0 0 0 0 0 0 0
 AnonPage other 2 0 0 0 0 0 0
 .so 5 4 5 6 2 1 1
 Total 15 11 12 2 8 7 1'''
        data = sample(Mock(side_effect=[tree, report, tree]), by_role=True)
        self.assertEqual(data['renderer_pss'], 70)
        self.assertEqual(data['by_role'], {
            'browser': dict(processes=1, pss=90, private_clean=13, private_dirty=40, swap_pss=7,
                            native_heap_pss=12, anon_other_pss=21, so_pss=33, so_private_dirty=19),
            'server': dict(processes=1, pss=20, private_clean=2, private_dirty=7, swap_pss=6,
                           native_heap_pss=2, anon_other_pss=3, so_pss=9, so_private_dirty=2),
            'renderer': dict(processes=2, pss=70, private_clean=11, private_dirty=31, swap_pss=8,
                             native_heap_pss=8, anon_other_pss=13, so_pss=19, so_private_dirty=7),
            'utility': dict(processes=1, pss=25, private_clean=3, private_dirty=10, swap_pss=2,
                            native_heap_pss=1, anon_other_pss=2, so_pss=6, so_private_dirty=3),
            'other': dict(processes=1, pss=15, private_clean=2, private_dirty=8, swap_pss=1,
                          native_heap_pss=0, anon_other_pss=2, so_pss=5, so_private_dirty=2),
        })

    def test_role_totals_reject_invalid_api_26_fields(self):
        for old, new in [('Total 100 11 12 21 42 36 15', 'Total 100 11 12 21 42 36'),
                         ('Total 100 11 12 21 42 36 15', 'Total 100 11 12 21 42 36 -1'),
                         ('.so 20 4 5 6 15 9 1', '.so 20 4 -- 6 15 9 1'),
                         ('heap 17 3 4 5 6 8 7', 'heap - 3 4 5 6 8 7')]:
            with self.subTest(replacement=new), self.assertRaises(ValueError):
                shell = Mock(side_effect=[TREE, ROLE_REPORT.replace(old, new), TREE])
                sample(shell, by_role=True)

    def test_role_totals_reject_missing_or_duplicate_rows(self):
        for line in ROLE_REPORT.splitlines()[2:6]:
            for replacement in ('', f'{line}\n{line}\n'):
                with self.subTest(line=line, replacement=replacement), self.assertRaises(ValueError):
                    report = ROLE_REPORT.replace(f'{line}\n', replacement, 1)
                    sample(Mock(side_effect=[TREE, report, TREE]), by_role=True)

    def test_role_totals_accept_case_whitespace_and_reordered_rows(self):
        report = ROLE_REPORT.replace('\n', '\r\n')
        data = sample(Mock(side_effect=[TREE, report, TREE]), by_role=True)
        self.assertEqual(data['by_role']['browser']['native_heap_pss'], 27)
        self.assertEqual(data['by_role']['browser']['anon_other_pss'], 23)
        self.assertEqual(data['by_role']['browser']['swap_pss'], 16)
        self.assertEqual(data['by_role']['server']['native_heap_pss'], 2)
        self.assertEqual(data['by_role']['server']['anon_other_pss'], 1)

    def test_role_totals_require_api_26_report_with_all_rows(self):
        with self.assertRaises(ValueError):
            shell = Mock(side_effect=[TREE, REPORT, TREE])
            sample(shell, by_role=True)

    def test_cli_by_role_keeps_empty_roles(self):
        stdout = ['test-target', 'phone', TREE, ROLE_REPORT, TREE]
        outputs = [Mock(stdout=value) for value in stdout]
        with patch('sys.argv', ['memory.py', '--by-role']), \
                patch('subprocess.run', side_effect=outputs), patch('builtins.print') as output:
            main()
        data = json.loads(output.call_args.args[0])
        self.assertEqual(data['by_role']['server']['processes'], 1)
        empty = dict(processes=0, pss=0, private_clean=0, private_dirty=0, swap_pss=0,
                     native_heap_pss=0, anon_other_pss=0, so_pss=0, so_private_dirty=0)
        self.assertEqual(data['by_role']['utility'], empty)
        self.assertEqual(data['by_role']['other'], empty)
