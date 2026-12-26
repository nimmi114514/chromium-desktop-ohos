"""Synthetic role-level CDP histogram samples for the diagnostic overlay."""
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from unittest import TestCase

from phone.experiments.phone_fork.bench import v8_reservation as v8


def histogram(role, metric, values):
    return {
        'name': f'{v8.PREFIX}{role}.{metric}',
        'count': sum(values.values()),
        'sum': sum(k * n for k, n in values.items()),
        'buckets': [{'low': k, 'high': k + 1, 'count': n} for k, n in values.items()],
    }


def role_sample(role):
    metrics = {
        'Layout': {128: 2}, 'Initial': {128: 2}, 'Reserved': {64: 1, 256: 1},
        'Mode': {0: 1, 2: 1}, 'HighRetry': {0: 2}, 'Attempts': {1: 1, 3: 1},
        'AddressLimit': {0: 2}, 'DataLimit': {-2: 1, 0: 1},
        'Hint.256': {12: 1, 0: 1}, 'NoHint.256': {22: 1}, 'Hint.64': {0: 1},
    }
    return [histogram(role, metric, values) for metric, values in metrics.items()]


class ForkV8ReservationTest(TestCase):
    def test_keeps_role_and_errno_distributions(self):
        sample = {'histograms': [
            *role_sample('Renderer'), *role_sample('Browser'),
            {'name': 'V8.SandboxMode', 'buckets': []},
        ]}
        result = v8.summarize(sample)
        self.assertEqual(set(result), {'Renderer', 'Browser'})
        renderer = result['Renderer']
        self.assertEqual(renderer['samples'], 2)
        self.assertEqual(renderer['attempt_total'], 4)
        self.assertEqual(renderer['metrics']['Reserved'], {64: 1, 256: 1})
        self.assertEqual(renderer['metrics']['DataLimit'], {-2: 1, 0: 1})
        self.assertEqual(renderer['mmap'], [
            {'hint': True, 'request_gib': 64, 'errno': {0: 1}},
            {'hint': False, 'request_gib': 256, 'errno': {22: 1}},
            {'hint': True, 'request_gib': 256, 'errno': {0: 1, 12: 1}},
        ])

    def test_rejects_missing_and_inconsistent_histograms(self):
        records = role_sample('Renderer')
        for bad in [
            [], role_sample('Utility'), records[1:], records[:-1],
            [*records, records[0]], [*records, histogram('Browser', 'Mode', {0: 2})],
            [*records, histogram('GPU', 'Mode', {0: 1})],
            [*records, histogram('Renderer', 'Hint.08', {0: 1})],
            [*records, histogram('Renderer', 'NoHint.7', {0: 1})],
            [*records[:-1], histogram('Renderer', 'Hint.64', {-1: 1})],
            [*records[:5], histogram('Renderer', 'Attempts', {-1: 1, 5: 1}), *records[6:]],
            [*records[:5], histogram('Renderer', 'Attempts', {1: 1, 81: 1}), *records[6:]],
            [histogram('Renderer', 'Layout', {128: 1}), *records[1:]],
        ]:
            with self.subTest(names=[record['name'] for record in bad]):
                with self.assertRaises(ValueError):
                    v8.summarize({'histograms': bad})

    def test_rejects_invalid_totals_and_sparse_buckets(self):
        records = role_sample('Renderer')
        valid = records[0]
        bucket = valid['buckets'][0]
        for update in [
            {'count': True}, {'count': 3}, {'sum': 255}, {'sum': 256.0},
            {'buckets': []}, {'buckets': [None]},
            {'buckets': [{**bucket, 'high': 130}]},
            {'buckets': [{**bucket, 'count': 0}]},
            {'buckets': [{**bucket, 'count': 1}] * 2},
        ]:
            with self.subTest(update=update), self.assertRaises(ValueError):
                v8.summarize({'histograms': [{**valid, **update}, *records[1:]]})

    def test_cli_accepts_stdin_and_file_and_fails_without_summary(self):
        command = [sys.executable, '-B', v8.__file__]
        valid = json.dumps({'histograms': role_sample('Renderer')})
        with TemporaryDirectory() as directory:
            sample = Path(directory) / 'sample.json'
            sample.write_text(valid, encoding='utf-8')
            from_file = subprocess.run([*command, str(sample)], capture_output=True, timeout=5)
        from_stdin = subprocess.run(command, input=valid.encode(), capture_output=True, timeout=5)
        self.assertEqual(from_file.returncode, 0, from_file.stderr)
        self.assertEqual(from_stdin.returncode, 0, from_stdin.stderr)
        self.assertEqual(from_file.stdout, from_stdin.stdout)
        self.assertEqual(json.loads(from_stdin.stdout)['Renderer']['samples'], 2)
        for bad in ['{}', valid + valid, '{"histograms": 0,' + valid[1:]]:
            result = subprocess.run(command, input=bad.encode(), capture_output=True, timeout=5)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, b'')
