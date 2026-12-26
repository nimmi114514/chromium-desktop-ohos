"""Synthetic, offline V8 histogram checks for the two OHOS arm64 builds."""
import json
import subprocess
import sys
from unittest import TestCase

from phone.experiments.phone_fork.bench import v8_histograms as v8


def pair(modes, sizes):
    def histogram(values):
        return {'count': sum(values.values()), 'sum': sum(k * n for k, n in values.items()),
                'buckets': list(values.items())}
    return {v8.MODE: histogram(modes), v8.RESERVATION: histogram(sizes)}


class ForkV8HistogramTest(TestCase):
    def test_layout_disambiguates_256_gib(self):
        secure = pair({0: 3}, {256: 3})
        partial = pair({2: 3}, {256: 3})
        result = v8.summarize(secure, '39bit')
        self.assertTrue(result['all_mode_0'])
        self.assertEqual((result['samples'], result['full'], result['partial']), (3, 3, 0))
        self.assertEqual(v8.summarize(partial, 'baseline')['partial'], 3)
        for sample, layout in [(secure, 'baseline'), (partial, '39bit')]:
            with self.assertRaises(ValueError):
                v8.summarize(sample, layout)

    def test_full_is_not_sufficient_for_mode_zero(self):
        for layout, size in [('baseline', 1152), ('39bit', 256)]:
            result = v8.summarize(pair({3: 2}, {size: 2}), layout)
            self.assertFalse(result['all_mode_0'])
            self.assertEqual((result['full'], result['smi_accessible']), (2, 2))

    def test_mixed_modes_only_report_aggregate_evidence(self):
        modes = {0: 2, 1: 1, 2: 4, 3: 1, 4: 2}
        sizes = {8: 1, 16: 2, 32: 1, 64: 3, 256: 3}
        result = v8.summarize(pair(modes, sizes), '39bit')
        self.assertFalse(result['all_mode_0'])
        self.assertEqual((result['full'], result['partial']), (3, 7))
        self.assertEqual((result['smi_inaccessible'], result['smi_accessible']), (6, 3))
        self.assertEqual(result['unknown_reason'], 1)
        self.assertIsNone(result['process_roles'])
        self.assertIsNone(result['physical_memory_bytes'])

    def test_reject_missing_malformed_or_inconsistent(self):
        valid = pair({0: 1}, {256: 1})
        invalid = [
            None, {}, {v8.MODE: valid[v8.MODE]}, {**valid, 'rss': 5},
            {**valid, v8.MODE: 'absent'}, {**valid, v8.RESERVATION: 'absent'},
            pair({}, {}), pair({5: 1}, {256: 1}), pair({2: 1}, {128: 1}),
            pair({4: 1}, {4: 1}), pair({2: 1}, {12: 1}), pair({0: 1}, {256: 2}),
            pair({0: 1, 4: 2}, {256: 2, 8: 1}), pair({3: 1, 2: 1}, {64: 2}),
        ]
        for bad in [
            {'count': True}, {'count': 2}, {'sum': False}, {'sum': 1}, {'buckets': []},
            {'buckets': [[0]]}, {'buckets': [[0, 1], [1, 0]]},
            {'buckets': [[0, 2], [0, -1]]}, {'buckets': [[False, 1]]},
            {'buckets': [[0, True]]}, {'buckets': [[0, 1.0]]},
            {'count': 2, 'buckets': [[0, 1], [0, 1]]},
        ]:
            invalid.append({**valid, v8.MODE: {**valid[v8.MODE], **bad}})
        for sample in invalid:
            with self.subTest(sample=sample), self.assertRaises(ValueError):
                v8.summarize(sample, '39bit')

    def test_cli_requires_one_unambiguous_json_object(self):
        def run(data):
            return subprocess.run([sys.executable, '-B', v8.__file__, '--layout', 'baseline'],
                                  input=data, capture_output=True, text=True, timeout=5)
        data = json.dumps(pair({2: 2}, {8: 1, 512: 1}))
        result = run(data)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(json.loads(result.stdout)['partial'], 2)
        for bad in [data + data, data.replace('"sum":', '"sum": 0, "sum":', 1)]:
            result = run(bad)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, '')
