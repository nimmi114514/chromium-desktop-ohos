"""Classify an isolated navigation from cumulative Renderer diagnostics."""
import argparse
import json
import sys


PREFIX = 'BrowserRenderProcessHost.'
DISPATCH = 'SpareRendererDispatchResult'
ACTION = 'SpareProcessMaybeTakeAction'
NAVIGATION = ACTION + '.NavigationRequest'
READY = 'SpareRendererTaken.IsReady'
ABSENCE = 'NoSparePresentReason2'
MAX_BUCKET = {DISPATCH: 8, ACTION: 10, NAVIGATION: 10, READY: 1, ABSENCE: 10}
REUSE_KEYS = ('fresh', 'unassigned', 'web', 'reused')


def histogram_buckets(record, metric):
    count, total, buckets = (record.get(key) for key in ('count', 'sum', 'buckets'))
    if type(count) is not int or count < 0 or type(total) is not int or not isinstance(buckets, list):
        raise ValueError(f'{metric}: invalid histogram totals or buckets')

    values = {}
    for bucket in buckets:
        if not isinstance(bucket, dict):
            raise ValueError(f'{metric}: invalid bucket')
        low, high, n = (bucket.get(key) for key in ('low', 'high', 'count'))
        if (type(low) is not int or type(high) is not int or not 0 <= low < high
                or type(n) is not int or n < 0 or low in values):
            raise ValueError(f'{metric}: invalid or duplicate bucket')
        if n and (low > MAX_BUCKET[metric] or high != low + 1):
            raise ValueError(f'{metric}: nonempty bucket cannot identify an enum value')
        values[low] = n

    if sum(values.values()) != count or sum(low * n for low, n in values.items()) != total:
        raise ValueError(f'{metric}: inconsistent histogram count or sum')
    return {low: n for low, n in values.items() if n}


def snapshot(data):
    if not isinstance(data, dict):
        raise ValueError('expected a snapshot object')
    records = data.get('histograms')
    if isinstance(records, dict):
        result = records.get('result', records)
        records = result.get('histograms') if isinstance(result, dict) else None
    if not isinstance(records, list):
        raise ValueError('expected a Browser.getHistograms response or histogram list')

    histograms = {}
    for record in records:
        if not isinstance(record, dict) or not isinstance(record.get('name'), str):
            raise ValueError('expected a named histogram')
        name = record['name']
        metric = name.removeprefix(PREFIX)
        if not name.startswith(PREFIX) or metric not in MAX_BUCKET:
            continue
        if metric in histograms:
            raise ValueError(f'{metric}: duplicate histogram')
        histograms[metric] = histogram_buckets(record, metric)

    reuse = data.get('reuse')
    if reuse is not None:
        if not isinstance(reuse, dict) or any(type(reuse.get(k)) is not int or reuse[k] < 0
                                              for k in REUSE_KEYS):
            raise ValueError('expected nonnegative CrForkReuse counters')
        if reuse['web'] + reuse['unassigned'] > reuse['fresh']:
            raise ValueError('CrForkReuse fresh counters are inconsistent')
        reuse = {k: reuse[k] for k in REUSE_KEYS}
    return histograms, reuse


def changes(earlier, later):
    previous_histograms, previous_reuse = earlier
    current_histograms, current_reuse = later
    histograms = {}
    for metric in MAX_BUCKET:
        previous = previous_histograms.get(metric, {})
        current = current_histograms.get(metric, {})
        diff = {k: current.get(k, 0) - previous.get(k, 0) for k in previous.keys() | current.keys()}
        histograms[metric] = {k: n for k, n in diff.items() if n}
    reuse = None
    if previous_reuse is not None and current_reuse is not None:
        reuse = {k: current_reuse[k] - previous_reuse[k] for k in REUSE_KEYS}
    return {'histograms': histograms, 'reuse': reuse}


def classify(wait, navigation):
    for window in (wait, navigation):
        if any(n < 0 for buckets in window['histograms'].values() for n in buckets.values()):
            return 'uncertain', 'histogram_counter_decreased'
        reuse = window['reuse']
        if reuse is not None and (any(n < 0 for n in reuse.values())
                                  or reuse['web'] + reuse['unassigned'] > reuse['fresh']):
            return 'uncertain', 'reuse_counter_change_invalid'

    idle = {metric: {} for metric in MAX_BUCKET}
    expired = {**idle, DISPATCH: {1: 1}}
    if wait['histograms'] not in (idle, expired) or any((wait['reuse'] or {}).values()):
        return 'uncertain', 'other_activity_while_waiting'

    warm = {**idle, DISPATCH: {0: 1}, ACTION: {4: 1}, NAVIGATION: {4: 1}, READY: {1: 1}}
    cold = {**idle, ACTION: {0: 1}, NAVIGATION: {0: 1}, ABSENCE: {2: 1}}
    if wait['histograms'] == idle and navigation['histograms'] == warm:
        adopted = {'fresh': 0, 'unassigned': 0, 'web': 0, 'reused': 1}
        if navigation['reuse'] is None or navigation['reuse'] == adopted:
            return 'warm', 'ready_spare_adopted'
        return 'uncertain', 'conflicting_reuse_counters'
    if wait['histograms'] == expired and navigation['histograms'] == cold:
        fresh = {'fresh': 1, 'unassigned': 0, 'web': 1, 'reused': 0}
        if navigation['reuse'] == fresh:
            return 'cold', 'timeout_followed_by_fresh_renderer'
        return 'uncertain', 'fresh_web_renderer_unconfirmed'
    return 'uncertain', 'navigation_does_not_match_either_case'


def classify_with_background(wait, navigation):
    """Also recognize a spare released while backgrounded in the OHOS trial."""
    idle = {metric: {} for metric in MAX_BUCKET}
    # Chromium 158: kKillAfterBackgrounded, then kOnceBackgrounded. Require
    # complete reuse deltas for both windows to rule out another allocation.
    released = {**idle, DISPATCH: {8: 1}}
    missing = {**idle, ACTION: {0: 1}, NAVIGATION: {0: 1}, ABSENCE: {10: 1}}
    if (wait['histograms'] == released and wait['reuse'] == dict.fromkeys(REUSE_KEYS, 0)
            and navigation['histograms'] == missing
            and navigation['reuse'] == {'fresh': 1, 'unassigned': 0, 'web': 1, 'reused': 0}):
        return 'background_cold', 'background_release_followed_by_fresh_renderer'
    return classify(wait, navigation)


def summarize(sample, *, background_spare=False):
    if not isinstance(sample, dict) or not {'baseline', 'before', 'after'} <= sample.keys():
        raise ValueError('expected baseline, before and after snapshots')
    baseline, before, after = (snapshot(sample[key]) for key in ('baseline', 'before', 'after'))
    wait = changes(baseline, before)
    navigation = changes(before, after)
    classify_sample = classify_with_background if background_spare else classify
    status, reason = classify_sample(wait, navigation)
    return {'status': status, 'reason': reason, 'wait': wait, 'navigation': navigation}


def unique_keys(pairs):
    values = dict(pairs)
    if len(values) != len(pairs):
        raise ValueError('duplicate JSON key')
    return values


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--background-spare', action='store_true',
                        help='also classify background_cold in the phone fork trial '
                             '(requires CrForkReuse in all three snapshots)')
    parser.add_argument('sample', nargs='?', type=argparse.FileType('r', encoding='utf-8'),
                        default=sys.stdin)
    args = parser.parse_args()
    try:
        sample = json.load(args.sample, object_pairs_hook=unique_keys)
        print(json.dumps(summarize(sample, background_spare=args.background_spare), sort_keys=True))
    except (ValueError, RecursionError) as error:
        parser.error(str(error))
