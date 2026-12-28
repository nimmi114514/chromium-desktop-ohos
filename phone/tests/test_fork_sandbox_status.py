"""Offline tests for anonymous process and thread protection summaries."""

from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import Mock

from phone.experiments.phone_fork.bench.sandbox_status import sample


# pidof can also return children. The browser need not have the lowest PID.
TREE = """7193 7111
PID PPID
7111 1
7193 7111
7108 7193
7120 7193
7107 7193
7141 7111
7199 1"""


def status(name, pid, parent, uid, threads, nnp, seccomp, filters):
    return (f'NEXT\n{name}\nPid: {pid}\nPPid: {parent}\n'
            f'Uid: {uid} {uid} {uid} {uid}\nThreads: {threads}\n'
            f'NoNewPrivs: {nnp}\nSeccomp: {seccomp}\nSeccomp_filters: {filters}')


REPORT = '\n'.join((
    status('CrForkRenderer', 7107, 7193, 98901, 9, 1, 2, 3),
    status('CrForkRenderer', 7108, 7193, 98902, 7, 0, 2, 2),
    status('fixture-root', 7111, 1, 98901, 31, 0, 2, 2),
    status('CrForkUtility', 7120, 7193, 98901, 8, 0, 2, 2),
    status('fixture-other', 7141, 7111, 98901, 2, 0, 0, 0),
    status('ohos-fork-serve', 7193, 7111, 98901, 1, 1, 2, 2),
))

THREAD_LEADERS = REPORT.replace('Threads: 9', 'Threads: 2', 1).replace('Threads: 7', 'Threads: 2', 1)
FIRST_RENDERER = (
    '7107 123456 7107 7107 7193 98901 98901 98901 98901 2 1 2 3\n'
    '8101 123457 7107 8101 7193 98901 98901 98901 98901 2 0 0 0\n'
    'END'
)
SECOND_RENDERER = (
    '7108 123458 7108 7108 7193 98902 98902 98902 98902 2 0 2 2\n'
    '8102 123459 7108 8102 7193 98901 98901 98901 98901 2 1 1 0\n'
    'END'
)


def thread_fixture(first=FIRST_RENDERER, second=SECOND_RENDERER, leaders=THREAD_LEADERS, tree=TREE):
    return Mock(side_effect=[TREE, THREAD_LEADERS, FIRST_RENDERER, SECOND_RENDERER,
                             first, second, leaders, tree])


class ForkSandboxStatusTest(TestCase):
    def test_anonymous_role_totals_count_leaders_separately_from_threads(self):
        shell = Mock(side_effect=[TREE, REPORT, TREE])
        output = StringIO()
        with redirect_stdout(output), redirect_stderr(output):
            data = sample(shell)
        self.assertEqual(shell.call_count, 3)
        self.assertEqual(output.getvalue(), '')
        self.assertEqual(data, dict(processes=6, distinct_uids=2, roles={
            'browser': dict(processes=1, same_uid=1, threads=31, leaders_nnp=0,
                            leaders_filtered=1, min_filters=2, max_filters=2),
            'renderer': dict(processes=2, same_uid=1, threads=16, leaders_nnp=1,
                             leaders_filtered=2, min_filters=2, max_filters=3),
            'server': dict(processes=1, same_uid=1, threads=1, leaders_nnp=1,
                           leaders_filtered=1, min_filters=2, max_filters=2),
            'utility': dict(processes=1, same_uid=1, threads=8, leaders_nnp=0,
                            leaders_filtered=1, min_filters=2, max_filters=2),
            'other': dict(processes=1, same_uid=1, threads=2, leaders_nnp=0,
                          leaders_filtered=0, min_filters=0, max_filters=0),
        }))
        encoded = json.dumps(data)
        for raw in ('7107', '7108', '7111', '7120', '7141', '7193', '98901', '98902',
                    'CrForkRenderer', 'CrForkUtility', 'fixture-root', 'fixture-other',
                    'ohos-fork-serve', 'NoNewPrivs:', 'Seccomp_filters:'):
            self.assertNotIn(raw, encoded)

    def test_hdc_tabs_and_windows_line_endings(self):
        report = REPORT.replace(': ', ':\t').replace(' 98901', '\t98901')
        responses = [s.replace('\n', '\r\n') for s in (TREE, report, TREE)]
        self.assertEqual(sample(Mock(side_effect=responses)),
                         sample(Mock(side_effect=[TREE, REPORT, TREE])))

    def test_root_role_follows_tree_and_strict_mode_has_no_filters(self):
        tree = '7111\nPID PPID\n7111 1'
        report = status('CrForkUtility', 7111, 1, 98901, 1, 1, 1, 0)
        data = sample(Mock(side_effect=[tree, report, tree]))
        self.assertEqual(data, dict(processes=1, distinct_uids=1, roles={
            'browser': dict(processes=1, same_uid=1, threads=1, leaders_nnp=1,
                            leaders_filtered=0, min_filters=0, max_filters=0),
        }))

    def test_missing_duplicate_and_negative_fields_are_rejected(self):
        first = REPORT.split('NEXT\n')[1]
        for row in first.splitlines()[1:]:
            field = row.partition(':')[0]
            for case, replacement in [('missing', ''), ('duplicate', (row + '\n') * 2),
                                      ('negative', row.replace(': ', ': -', 1) + '\n')]:
                with self.subTest(field=field, case=case), self.assertRaises(ValueError):
                    invalid = REPORT.replace('\n' + row + '\n', '\n' + replacement, 1)
                    sample(Mock(side_effect=[TREE, invalid, TREE]))

    def test_invalid_identity_and_unstable_trees_are_rejected(self):
        for report, after in (
            (REPORT.replace('Pid: 7107', 'Pid: 7108'), TREE),
            (REPORT.replace('PPid: 7193', 'PPid: 7111', 1), TREE),
            (REPORT.rsplit('NEXT', 1)[0], TREE),
            (REPORT + '\n' + REPORT, TREE),
            (REPORT, TREE.replace('7107 7193', '7107 7111')),
            (REPORT, TREE.replace('7107 7193', '7109 7193')),
        ):
            with self.assertRaises(ValueError):
                sample(Mock(side_effect=[TREE, report, after]))

    def test_starting_children_are_not_counted_as_other(self):
        for name in ('ohos-fork-child', 'ohos-fork-load', 'ohos-fork-entry'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                report = REPORT.replace('CrForkRenderer', name, 1)
                sample(Mock(side_effect=[TREE, report, TREE]))

    def test_mixed_uids_or_inconsistent_flags_are_rejected_without_raw_output(self):
        for field in ('Uid: 98901 98902 98901 98901', 'Uid: 98901', 'Threads: 0',
                      'NoNewPrivs: 2', 'Seccomp: 3', 'Seccomp: 0', 'Seccomp_filters: 0'):
            key = field.partition(':')[0]
            original = next(line for line in REPORT.splitlines() if line.startswith(key + ':'))
            report = REPORT.replace(original, field, 1)
            output = StringIO()
            with self.subTest(field=key), redirect_stdout(output), redirect_stderr(output):
                with self.assertRaises(ValueError) as caught:
                    sample(Mock(side_effect=[TREE, report, TREE]))
                self.assertEqual(output.getvalue(), '')
                for raw in ('7107', '98901', '98902', 'CrForkRenderer', field):
                    self.assertNotIn(raw, str(caught.exception))

    def test_opt_in_summarizes_threads_across_renderers_without_exposing_ids(self):
        # Ordering differences in glob output do not change the sampled set.
        leader, worker, end = FIRST_RENDERER.splitlines()
        shell = thread_fixture(first='\r\n'.join((worker, leader, end)))
        data = sample(shell, renderer_threads=True)
        self.assertEqual(data.pop('renderer_threads'), dict(
            processes=2, threads=4, same_uid=3, nnp=2, min_filters=0, max_filters=3,
            seccomp=dict(disabled=1, strict=1, filter=2)))
        self.assertEqual(data, sample(Mock(side_effect=[TREE, THREAD_LEADERS, TREE])))
        thread_calls = [call.args[0] for call in shell.call_args_list if '/task/' in call.args[0]]
        self.assertEqual(len(thread_calls), 4)
        for command, pid in zip(thread_calls, (7107, 7108, 7107, 7108), strict=True):
            self.assertIn(f'/proc/{pid}/task/[0-9]*', command)
        encoded = json.dumps(sample(thread_fixture(), renderer_threads=True))
        for raw in ('7107', '7108', '7193', '8101', '8102', '98901', '98902', '123456',
                    'CrForkRenderer', 'fixture-root', 'Uid:'):
            self.assertNotIn(raw, encoded)

    def test_empty_renderer_set_is_reported_with_empty_aggregates(self):
        tree = '7111\nPID PPID\n7111 1'
        report = status('CrForkRenderer', 7111, 1, 98901, 1, 0, 2, 2)
        shell = Mock(side_effect=[tree, report, report, tree])
        result = sample(shell, renderer_threads=True)
        self.assertEqual(result['renderer_threads'], dict(
            processes=0, threads=0, same_uid=0, nnp=0, min_filters=None, max_filters=None,
            seccomp=dict(disabled=0, strict=0, filter=0)))

    def test_unreadable_thread_directory_is_not_a_measurement_of_zero_threads(self):
        shell = Mock(side_effect=[TREE, THREAD_LEADERS, 'THREAD_LIST_UNAVAILABLE\r\n'])
        with self.assertRaisesRegex(ValueError, '^Renderer thread list unavailable$'):
            sample(shell, renderer_threads=True)
        self.assertEqual(shell.call_count, 3)

    def test_thread_changes_and_incomplete_snapshots_are_rejected(self):
        leader, worker, _ = FIRST_RENDERER.splitlines()
        for first in (
            FIRST_RENDERER[:-1],
            '\n'.join((leader, 'END')),
            '\n'.join((leader, leader, 'END')),
            '\n'.join((worker, worker.replace('8101', '8103'), 'END')),
            FIRST_RENDERER.replace('8101', '8103'),
            FIRST_RENDERER.replace('123457', '123460'),
            FIRST_RENDERER.replace('7107 8101', '7108 8101'),
            FIRST_RENDERER.replace('8101 7193', '8101 7111'),
            FIRST_RENDERER.replace('8101 7193', '8103 7193'),
            FIRST_RENDERER.replace('2 0 0 0', '3 0 0 0'),
            FIRST_RENDERER.replace('2 0 0 0', '2 1 0 0'),
            FIRST_RENDERER.replace('2 0 0 0', '2 0 2 0'),
            FIRST_RENDERER.replace('2 0 0 0', '2 0 0'),
            FIRST_RENDERER.replace('2 0 0 0', '2 0 0 private-fixture'),
            FIRST_RENDERER.replace('8101 7193 98901', '8101 7193 98902'),
            FIRST_RENDERER.replace('2 1 2 3', '2 1 2 4'),
        ):
            with self.subTest(report=first), self.assertRaises(ValueError) as caught:
                sample(thread_fixture(first=first), renderer_threads=True)
            for raw in ('7107', '8101', '98901', 'private-fixture'):
                self.assertNotIn(raw, str(caught.exception))

    def test_process_changes_during_thread_sampling_are_rejected(self):
        for shell in (
            thread_fixture(leaders=THREAD_LEADERS.replace('CrForkRenderer', 'fixture-other', 1)),
            thread_fixture(leaders=THREAD_LEADERS.replace('Threads: 31', 'Threads: 30', 1)),
            thread_fixture(tree=TREE.replace('7141 7111', '7141 7193')),
            thread_fixture(tree=TREE.replace('7141 7111\n', '')),
        ):
            with self.assertRaises(ValueError):
                sample(shell, renderer_threads=True)

    def test_shell_reader_collects_only_numeric_status_and_rejects_damaged_files(self):
        # Exercise the actual remote command against a synthetic proc subtree.
        with TemporaryDirectory() as temp:
            tasks = Path(temp, '7107', 'task')
            leader = tasks / '7107'
            worker = tasks / '8101'
            for task, start, nnp, seccomp, filters in (
                (leader, 123456, 1, 2, 3), (worker, 123457, 0, 0, 0),
            ):
                task.mkdir(parents=True)
                fields = status('private', task.name, 7193, 98901, 2, nnp, seccomp, filters)
                fields = fields.split('\n', 2)[2].replace(' ', '\t')
                (task / 'status').write_text(f'Name:\tprivate-thread\nTgid:\t7107\n{fields}\n')
                # Distinct values before and after field 22 catch off-by-one extraction.
                (task / 'stat').write_text(f'{task.name} (private ) name) S' + ' 0' * 17 +
                                           f' 7 {start} 8\n')
            tree = '7111\nPID PPID\n7111 1\n7193 7111\n7107 7193'
            sections = THREAD_LEADERS.split('NEXT\n')
            report = 'NEXT\n'.join(sections[i] for i in (0, 1, 3, 6))
            snapshots = []

            def shell(command):
                if '/task/' in command:
                    result = subprocess.run(['sh', '-c', command.replace('/proc/', temp + '/')],
                                            capture_output=True, text=True, check=False)
                    self.assertNotIn('private', result.stdout)
                    snapshots.append(result.stdout.strip())
                    return result.stdout
                return report if '/status' in command else tree

            self.assertEqual(sample(shell, renderer_threads=True)['renderer_threads']['threads'], 2)
            self.assertEqual(snapshots, [FIRST_RENDERER, FIRST_RENDERER])

            # Leave the numeric TID and status equal while changing its start time.
            proc_stat = worker / 'stat'
            stat_text = proc_stat.read_text()

            def changing_shell(command):
                output = shell(command)
                if '/task/' in command:
                    proc_stat.write_text(stat_text.replace('123457', '123458'))
                return output

            with self.assertRaisesRegex(ValueError, 'Renderer threads changed'):
                sample(changing_shell, renderer_threads=True)
            proc_stat.write_text(stat_text)

            proc_status = worker / 'status'
            status_text = proc_status.read_text()
            for damaged in (status_text.replace('Tgid:', 'Unknown:'),
                            status_text + 'Pid: 7107\n',
                            status_text.replace('NoNewPrivs:\t0', 'NoNewPrivs:\t0\t1')):
                proc_status.write_text(damaged)
                with self.assertRaisesRegex(ValueError, 'Missing Renderer thread status'):
                    sample(shell, renderer_threads=True)
            proc_status.write_text(status_text)
            proc_stat.write_text(stat_text.replace('private ) name', 'private\nname'))
            with self.assertRaises(ValueError):
                sample(shell, renderer_threads=True)
