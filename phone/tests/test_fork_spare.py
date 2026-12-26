"""Synthetic CDP and CrForkReuse samples for spare Renderer navigation."""
from copy import deepcopy
import json
import subprocess
import sys
from unittest import TestCase

from phone.experiments.phone_fork.bench import spare


def histogram(metric, values):
    return {
        'name': spare.PREFIX + metric,
        'count': sum(values.values()),
        'sum': sum(low * n for low, n in values.items()),
        'buckets': [{'low': low, 'high': low + 1, 'count': n} for low, n in values.items()],
    }


def snapshot(histograms, reuse=None):
    return {'histograms': [histogram(name, values) for name, values in histograms.items()],
            'reuse': reuse}


def warm_sample():
    baseline = {
        spare.DISPATCH: {1: 8}, spare.ACTION: {0: 8}, spare.NAVIGATION: {0: 8},
        spare.ABSENCE: {2: 8},
    }
    after = {
        **baseline, spare.DISPATCH: {0: 1, 1: 8}, spare.READY: {0: 0, 1: 1},
        spare.ACTION: {0: 8, 4: 1}, spare.NAVIGATION: {0: 8, 4: 1},
    }
    return {'baseline': snapshot(baseline), 'before': snapshot(baseline), 'after': snapshot(after)}


def cold_sample():
    baseline = {
        spare.DISPATCH: {0: 4, 1: 2}, spare.ACTION: {0: 2, 4: 4},
        spare.NAVIGATION: {0: 2, 4: 4}, spare.ABSENCE: {2: 2}, spare.READY: {1: 4},
    }
    before = {**baseline, spare.DISPATCH: {0: 4, 1: 3}}
    after = {**before, spare.ACTION: {0: 3, 4: 4}, spare.NAVIGATION: {0: 3, 4: 4},
             spare.ABSENCE: {2: 3}}
    reuse = {'fresh': 9, 'unassigned': 1, 'web': 7, 'reused': 4}
    return {
        'baseline': snapshot(baseline, reuse), 'before': snapshot(before, reuse),
        'after': snapshot(after, {**reuse, 'fresh': 10, 'web': 8}),
    }


class ForkSpareTest(TestCase):
    def test_ready_spare_adoption_supports_missing_and_explicit_zero_buckets(self):
        sample = warm_sample()
        sample['baseline']['histograms'].append(histogram(spare.READY, {}))
        sample['before']['histograms'].append(histogram(spare.READY, {0: 0, 1: 0}))
        result = spare.summarize(sample)
        self.assertEqual(result['status'], 'warm')
        self.assertEqual(result['navigation']['histograms'][spare.DISPATCH], {0: 1})
        self.assertEqual(result['navigation']['histograms'][spare.READY], {1: 1})

    def test_timeout_must_precede_navigation_and_create_fresh_web_renderer(self):
        sample = cold_sample()
        result = spare.summarize(sample)
        self.assertEqual(result['status'], 'cold')
        self.assertEqual(result['wait']['histograms'][spare.DISPATCH], {1: 1})
        self.assertEqual(result['navigation']['histograms'][spare.ABSENCE], {2: 1})
        self.assertEqual(result['navigation']['reuse']['fresh'], 1)

        for baseline, before in [('before', 'before'), ('baseline', 'baseline')]:
            wrong_window = {**sample, 'baseline': sample[baseline], 'before': sample[before]}
            with self.subTest(baseline=baseline):
                self.assertEqual(spare.summarize(wrong_window)['status'], 'uncertain')

    def test_cold_requires_new_web_assignment_and_no_reuse(self):
        for reuse in [None, {'fresh': 9, 'unassigned': 1, 'web': 7, 'reused': 5},
                      {'fresh': 10, 'unassigned': 2, 'web': 7, 'reused': 4},
                      {'fresh': 10, 'unassigned': 1, 'web': 8, 'reused': 5}]:
            sample = cold_sample()
            sample['after']['reuse'] = reuse
            with self.subTest(reuse=reuse):
                result = spare.summarize(sample)
                self.assertEqual(result['status'], 'uncertain')
                self.assertEqual(result['reason'], 'fresh_web_renderer_unconfirmed')

    def test_warm_excludes_unready_and_conflicting_assignments(self):
        sample = warm_sample()
        ready = next(i for i, record in enumerate(sample['after']['histograms'])
                     if record['name'] == spare.PREFIX + spare.READY)
        sample['after']['histograms'][ready] = histogram(spare.READY, {0: 1})
        self.assertEqual(spare.summarize(sample)['status'], 'uncertain')

        sample = warm_sample()
        sample['before']['reuse'] = {'fresh': 3, 'unassigned': 0, 'web': 2, 'reused': 1}
        sample['after']['reuse'] = {**sample['before']['reuse'], 'fresh': 4, 'web': 3}
        self.assertEqual(spare.summarize(sample)['reason'], 'conflicting_reuse_counters')
        sample['after']['reuse'] = {**sample['before']['reuse'], 'reused': 2}
        self.assertEqual(spare.summarize(sample)['status'], 'warm')

    def test_ambiguous_dispatch_or_allocation_does_not_classify(self):
        for phase, metric, values in [
            ('before', spare.DISPATCH, {0: 4, 1: 2, 7: 1}),
            ('before', spare.DISPATCH, {0: 4, 1: 4}),
            ('after', spare.DISPATCH, {0: 5, 1: 3}),
            ('after', spare.ACTION, {0: 3, 4: 4, 1: 1}),
            ('after', spare.NAVIGATION, {0: 4, 4: 4}),
            ('after', spare.ABSENCE, {2: 2, 5: 1}),
        ]:
            with self.subTest(phase=phase, metric=metric, values=values):
                sample = cold_sample()
                records = sample[phase]['histograms']
                index = next(i for i, item in enumerate(records) if item['name'] == spare.PREFIX + metric)
                records[index] = histogram(metric, values)
                self.assertEqual(spare.summarize(sample)['status'], 'uncertain')

    def test_detects_bucket_regression_even_when_histogram_total_is_unchanged(self):
        sample = warm_sample()
        sample['before']['histograms'][0] = histogram(spare.DISPATCH, {0: 1, 1: 7})
        self.assertEqual(spare.summarize(sample)['reason'], 'histogram_counter_decreased')

        sample = cold_sample()
        sample['after']['reuse']['reused'] -= 1
        self.assertEqual(spare.summarize(sample)['reason'], 'reuse_counter_change_invalid')

    def test_rejects_malformed_or_duplicate_histograms(self):
        valid = warm_sample()
        record = valid['after']['histograms'][0]
        bucket = record['buckets'][0]
        for replacement in [
            {**record, 'count': True}, {**record, 'count': record['count'] + 1},
            {**record, 'sum': record['sum'] + 1}, {**record, 'buckets': [bucket, bucket]},
            {**record, 'buckets': [{**bucket, 'high': 2147483647}, *record['buckets'][1:]]},
        ]:
            sample = deepcopy(valid)
            sample['after']['histograms'][0] = replacement
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                spare.summarize(sample)
        valid['after']['histograms'].append(record)
        with self.assertRaises(ValueError):
            spare.summarize(valid)

    def test_cli_uses_cdp_response_and_does_not_echo_input_metadata(self):
        sample = warm_sample()
        sample['baseline']['histograms'] = {'histograms': sample['baseline']['histograms']}
        sample['after']['histograms'] = {'id': 1, 'result': {'histograms': sample['after']['histograms']}}
        sample['after']['url'] = 'http://localhost:1234/do-not-output'
        sample['after']['pid'] = 12345
        command = [sys.executable, '-B', spare.__file__]
        result = subprocess.run(command, input=json.dumps(sample), capture_output=True, text=True, timeout=5)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)['status'], 'warm')
        self.assertNotIn('12345', result.stdout)
        self.assertNotIn('localhost', result.stdout)

        result = subprocess.run(command, input='{"before":0,"before":1}', capture_output=True,
                                text=True, timeout=5)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, '')
