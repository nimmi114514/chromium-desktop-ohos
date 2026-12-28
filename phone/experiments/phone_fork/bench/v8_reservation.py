"""Summarize V8 reservation diagnostics from a CDP Browser.getHistograms result."""
import argparse
from collections import Counter
import json
import re
import sys


PREFIX = 'V8.Sandbox.OhosTrial.'
ROLES = {'Browser', 'Renderer', 'Utility', 'Other'}
REQUEST = re.compile(r'(Hint|NoHint)\.([1-9][0-9]{0,9})'
                     r'(?:\.Data(Below|Equal|Above|Unlimited|Zero|Changed|Unknown))?')
MINIMUM = {
    'Layout': 8, 'Initial': 8, 'Reserved': 8, 'Mode': 0,
    'HighRetry': 0, 'Attempts': 1, 'AddressLimit': -2, 'DataLimit': -2,
}


def distribution(record, minimum, maximum=(1 << 31) - 1):
    name = record['name']
    count, total, buckets = (record.get(key) for key in ('count', 'sum', 'buckets'))
    if (type(count) is not int or count <= 0 or type(total) is not int
            or not isinstance(buckets, list) or not buckets):
        raise ValueError(f'{name}: invalid totals or empty buckets')
    values = {}
    for bucket in buckets:
        if not isinstance(bucket, dict):
            raise ValueError(f'{name}: invalid bucket')
        low, high, n = (bucket.get(key) for key in ('low', 'high', 'count'))
        if (type(low) is not int or not minimum <= low <= maximum
                or type(high) is not int or high != low + 1 or low in values
                or type(n) is not int or n <= 0):
            raise ValueError(f'{name}: invalid or duplicate sparse bucket')
        values[low] = n
    if sum(values.values()) != count or sum(k * n for k, n in values.items()) != total:
        raise ValueError(f'{name}: inconsistent count or weighted sum')
    return dict(sorted(values.items()))


def summarize(data):
    """Keep legacy marginals and, if reported, per-request soft-limit comparisons.

    data_limit maps a byte comparison to errno counts. Unknown and Changed
    mark missing or unequal snapshots. Never infer a pair from rounded GiB.
    """
    if not isinstance(data, dict) or not isinstance(data.get('histograms'), list):
        raise ValueError('expected a Browser.getHistograms result object')
    roles = {}
    seen = set()
    paired = {}
    for record in data['histograms']:
        if not isinstance(record, dict) or not isinstance(record.get('name'), str):
            raise ValueError('expected a named histogram')
        name = record['name']
        if not name.startswith(PREFIX):
            continue
        role, _, metric = name[len(PREFIX):].partition('.')
        if role not in ROLES or name in seen:
            raise ValueError(f'{name}: unknown role or duplicate histogram')
        seen.add(name)
        summary = roles.setdefault(role, {'metrics': {}, 'mmap': []})
        if metric in MINIMUM:
            maximum = {'Mode': 4, 'Attempts': 80}.get(metric, (1 << 31) - 1)
            summary['metrics'][metric] = distribution(record, MINIMUM[metric], maximum)
            continue
        match = REQUEST.fullmatch(metric)
        if not match or not 8 <= int(match[2]) < (1 << 31):
            raise ValueError(f'{name}: unknown metric or invalid request size')
        hint, size = match[1] == 'Hint', int(match[2])
        errors = distribution(record, 0)
        if match[3]:
            paired.setdefault((role, hint, size), {})[match[3]] = errors
        else:
            summary['mmap'].append({'hint': hint, 'request_gib': size, 'errno': errors})

    if 'Renderer' not in roles:
        raise ValueError('missing Renderer diagnostics')
    has_pairs = bool(paired)
    for role, summary in roles.items():
        metrics = summary['metrics']
        if metrics.keys() != MINIMUM.keys():
            raise ValueError(f'{role}: missing metrics {", ".join(sorted(MINIMUM.keys() - metrics.keys()))}')
        counts = {sum(values.values()) for values in metrics.values()}
        if len(counts) != 1:
            raise ValueError(f'{role}: inconsistent sample counts')
        attempts = sum(k * n for k, n in metrics['Attempts'].items())
        mmap = summary['mmap']
        if sum(sum(row['errno'].values()) for row in mmap) != attempts:
            raise ValueError(f'{role}: inconsistent mmap attempt total')
        if has_pairs:
            for row in mmap:
                group = paired.pop((role, row['hint'], row['request_gib']), {})
                combined = Counter()
                for errors in group.values():
                    combined.update(errors)
                if combined != row['errno']:
                    raise ValueError(f'{role}: missing or inconsistent data limit comparisons')
                row['data_limit'] = group
        mmap.sort(key=lambda row: (row['request_gib'], row['hint']))
        summary.update(samples=counts.pop(), attempt_total=attempts)
    if paired:
        raise ValueError('data limit comparison without a matching request')
    return roles


def unique_keys(pairs):
    values = dict(pairs)
    if len(values) != len(pairs):
        raise ValueError('duplicate JSON key')
    return values


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sample', nargs='?', type=argparse.FileType('r', encoding='utf-8'),
                        default=sys.stdin)
    args = parser.parse_args()
    try:
        print(json.dumps(summarize(json.load(args.sample, object_pairs_hook=unique_keys)),
                         sort_keys=True))
    except (ValueError, RecursionError) as error:
        parser.error(str(error))
