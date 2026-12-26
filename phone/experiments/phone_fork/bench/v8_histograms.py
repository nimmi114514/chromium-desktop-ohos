"""Check one refreshed pair of Chromium 158 V8 sandbox histograms offline."""
import argparse
import json
import sys


MODE = 'V8.SandboxMode'
RESERVATION = 'V8.SandboxReservationSizeGB'
# kSandboxSize excluding guards, in GiB. The build determines the layout.
LAYOUTS = {'baseline': 1024, '39bit': 128}


def histogram(data, name, allowed):
    if not isinstance(data, dict) or data.keys() != {'count', 'sum', 'buckets'}:
        raise ValueError(f'{name} missing or malformed')
    count, total, buckets = data['count'], data['sum'], data['buckets']
    if (type(count) is not int or count <= 0 or type(total) is not int or
            not isinstance(buckets, list) or not buckets):
        raise ValueError(f'{name} invalid totals or empty buckets')
    counts = {}
    for pair in buckets:
        if not isinstance(pair, (list, tuple)) or len(pair) != 2:
            raise ValueError(f'{name} invalid bucket')
        low, n = pair
        if (type(low) is not int or low not in allowed or low in counts or
                type(n) is not int or n <= 0):
            raise ValueError(f'{name} invalid or duplicate bucket')
        counts[low] = n
    if sum(counts.values()) != count or sum(k * n for k, n in counts.items()) != total:
        raise ValueError(f'{name} inconsistent count or sum')
    return counts


def summarize(sample, layout):
    if layout not in LAYOUTS:
        raise ValueError('unknown build layout')
    if not isinstance(sample, dict) or sample.keys() != {MODE, RESERVATION}:
        raise ValueError('expected one complete pair of sandbox histograms')
    modes = histogram(sample[MODE], MODE, range(5))
    size = LAYOUTS[layout]
    # Full reservations include both 64 GiB guards. Partial reservations
    # have no guards and can halve down to kSandboxMinimumReservationSize.
    full = size + 128
    allowed = {full} | {1 << bit for bit in range(3, size.bit_length() - 1)}
    sizes = histogram(sample[RESERVATION], RESERVATION, allowed)
    n = sum(modes.values())
    if n != sum(sizes.values()):
        raise ValueError('histogram sample counts differ')
    secure, unknown, partial_ok_smi, full_bad_smi, partial_bad_smi = (
        modes.get(k, 0) for k in range(5))
    full_count = sizes.get(full, 0)
    # These are independent marginal distributions. Mode 1 gives no reason.
    if full_count < secure + full_bad_smi or n - full_count < partial_ok_smi + partial_bad_smi:
        raise ValueError('reservation counts contradict V8 modes for this layout')
    return {
        'layout': layout, 'samples': n, 'all_mode_0': secure == n,
        'modes': sorted(modes.items()), 'reservation_gib': sorted(sizes.items()),
        'full': full_count, 'partial': n - full_count,
        'smi_inaccessible': secure + partial_ok_smi,
        'smi_accessible': full_bad_smi + partial_bad_smi,
        'unknown_reason': unknown, 'process_roles': None, 'physical_memory_bytes': None,
    }


def unique_keys(pairs):
    values = dict(pairs)
    if len(values) != len(pairs):
        raise ValueError('duplicate JSON key')
    return values


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--layout', choices=LAYOUTS, required=True)
    parser.add_argument('sample', nargs='?', type=argparse.FileType('r', encoding='utf-8'),
                        default=sys.stdin)
    args = parser.parse_args()
    try:
        sample = json.load(args.sample, object_pairs_hook=unique_keys)
        print(json.dumps(summarize(sample, args.layout)))
    except (ValueError, RecursionError) as error:
        parser.error(str(error))
