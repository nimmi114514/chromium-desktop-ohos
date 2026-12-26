"""Read one phone process-tree sample. Print aggregates only, in KiB."""

import argparse
import json
import re
import statistics
import subprocess
import time


BUNDLE = 'com.example.ohos.chromium.phone'
# fork_server_ohos.cc sets these before RunBrowserChild assigns a role.
STARTING_CHILD_NAMES = ('ohos-fork-child', 'ohos-fork-load', 'ohos-fork-entry')
CHILD_ROLES = {
    'ohos-fork-serve': 'server',  # The Linux comm field truncates the full name.
    'ohos-fork-server': 'server',
    'CrForkRenderer': 'renderer',
    'CrForkUtility': 'utility',
}
ROLE_ROW = re.compile(r'(native\s+heap|anonpage\s+other|\.so|total)\s+(.+)', re.IGNORECASE)
ROLE_FIELDS = ('processes', 'pss', 'private_clean', 'private_dirty', 'swap_pss',
               'native_heap_pss', 'anon_other_pss', 'so_pss', 'so_private_dirty')


def process_tree(shell):
    # Forked children can retain the original command line and match pidof.
    report = shell(f'pidof {BUNDLE} && ps -A -o PID,PPID').replace('\r', '')
    ids, _, rows = report.partition('\n')
    if not re.fullmatch(r'\d+(?:\s+\d+)*', ids):
        raise ValueError('No phone process')
    parents = {int(p): int(pp) for p, pp in re.findall(r'(?m)^[ \t]*(\d+)[ \t]+(\d+)[ \t]*$', rows)}
    members = set(map(int, ids.split()))
    if not members.issubset(parents):
        raise ValueError('Process exited')
    while True:
        expanded = members | {p for p, pp in parents.items() if pp in members}
        if expanded == members:
            break
        members = expanded
    root, = (p for p in members if parents[p] not in members)
    # Keep sorted dump order and compare parent links only within this tree.
    return root, {p: parents[p] for p in sorted(members)}


def parse_role_rows(lines):
    rows = {}
    for line in lines:
        match = ROLE_ROW.fullmatch(line.strip())
        if not match:
            raise ValueError('Unexpected memory report')
        label = ' '.join(match[1].lower().split())
        columns = match[2].split()[:7]
        if (label in rows or len(columns) != 7 or
                not all(value.isdecimal() for value in columns)):
            raise ValueError('Missing, duplicate or invalid memory row')
        rows[label] = list(map(int, columns))
    if rows.keys() != {'native heap', 'anonpage other', '.so', 'total'}:
        raise ValueError('Missing memory row')
    # API 26 orders these as PSS, Shared Clean/Dirty, Private Clean/Dirty,
    # Swap Total, and SwapPss Total.
    pss, _, _, private_clean, private_dirty, _, swap_pss = rows['total']
    return dict(processes=1, pss=pss, private_clean=private_clean,
                private_dirty=private_dirty, swap_pss=swap_pss,
                native_heap_pss=rows['native heap'][0], anon_other_pss=rows['anonpage other'][0],
                so_pss=rows['.so'][0], so_private_dirty=rows['.so'][4])


def sample(shell, *, by_role=False):
    start = time.monotonic()
    root, members = process_tree(shell)
    ids = ' '.join(map(str, members))
    mem_rows = 'grep -Ei "^ +(total|[.]so) +[0-9]" | head -2'
    if by_role:
        # A second header line also starts with "Total".
        mem_rows = ('grep -Ei "^[[:blank:]]*(native[[:blank:]]+heap|'
                    'anonpage[[:blank:]]+other|[.]so|total)[[:blank:]]+[0-9]"')
    report = shell(f'for p in {ids}; do echo NEXT; cat /proc/$p/comm; '
                   f'hidumper --mem $p | {mem_rows}; done').replace('\r', '')
    if process_tree(shell) != (root, members):
        raise ValueError('Process tree changed')
    pss = main = libraries = dirty = 0
    renderer_pss = []
    renderer_dirty = []
    roles = {}
    if by_role:
        for role in ('browser', 'server', 'renderer', 'utility', 'other'):
            roles[role] = dict.fromkeys(ROLE_FIELDS, 0)
    for pid, section in zip(members, report.split('NEXT\n')[1:], strict=True):
        name, *lines = section.strip().splitlines()
        name = name.strip()
        if name in STARTING_CHILD_NAMES:
            raise ValueError('Child role not yet assigned')
        role = 'browser' if pid == root else CHILD_ROLES.get(name, 'other')
        if by_role:
            metrics = parse_role_rows(lines)
            cost, so_cost, so_dirty = metrics['pss'], metrics['so_pss'], metrics['so_private_dirty']
            for field, value in metrics.items():
                roles[role][field] += value
        else:
            library, total = lines
            row, total_row = library.split(), total.split()
            if (len(row) < 6 or row[0] != '.so' or len(total_row) < 6 or
                    total_row[0].lower() != 'total' or
                    not all(value.isdecimal() for value in (row[1], row[5], total_row[1]))):
                raise ValueError('Unexpected memory report')
            cost, so_cost, so_dirty = int(total_row[1]), int(row[1]), int(row[5])
        if so_cost > cost:
            raise ValueError('Library PSS exceeds total PSS')
        pss += cost
        libraries += so_cost
        dirty += so_dirty
        if role == 'browser':
            main = cost
        elif role == 'renderer':
            renderer_pss.append(cost)
            renderer_dirty.append(so_dirty)
    result = dict(seconds=round(time.monotonic() - start, 2), processes=len(members),
                  renderers=len(renderer_dirty), tree_pss=pss, browser_pss=main,
                  renderer_pss=sum(renderer_pss), largest_renderer_pss=max(renderer_pss, default=0),
                  so_pss=libraries, so_private_dirty=dirty,
                  median_renderer_so_private_dirty=statistics.median(renderer_dirty) if renderer_dirty else None)
    if by_role:
        result['by_role'] = roles
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--hdc', default='hdc')
    parser.add_argument('--by-role', action='store_true', help='Include anonymous process role totals')
    args = parser.parse_args()

    def run(*command):
        return subprocess.run([args.hdc, *command], capture_output=True, text=True,
                              timeout=90, check=True).stdout.strip()

    try:
        target = run('list', 'targets')
        if not re.fullmatch(r'[a-zA-Z0-9:._-]+', target):
            parser.error('Connect one test phone')

        def shell(command):
            return run('-t', target, 'shell', command)

        if shell('param get const.product.devicetype') != 'phone':
            parser.error('Expected a phone')
        print(json.dumps(sample(shell, by_role=args.by_role)))
    except (ValueError, IndexError, OSError, subprocess.SubprocessError):
        parser.error('Missing or unstable sample. Check HDC, API 26 output and process lifetimes.')


if __name__ == '__main__':
    main()
