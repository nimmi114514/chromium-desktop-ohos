"""Read one phone process-tree sample. Print aggregates only, in KiB."""

import argparse
import json
import re
import statistics
import subprocess
import time


BUNDLE = 'com.example.ohos.chromium.phone'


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
    return root, sorted(members)


def sample(shell):
    start = time.monotonic()
    root, members = process_tree(shell)
    ids = ' '.join(map(str, members))
    # API 26 hidumper columns begin with PSS, shared clean/dirty, private clean/dirty.
    report = shell(f'for p in {ids}; do echo NEXT; cat /proc/$p/comm; '
                   'hidumper --mem $p | grep -Ei "^ +(total|[.]so) +[0-9]" | head -2; done').replace('\r', '')
    if process_tree(shell) != (root, members):
        raise ValueError('Process tree changed')
    pss = main = libraries = dirty = 0
    renderer_dirty = []
    for pid, section in zip(members, report.split('NEXT\n')[1:], strict=True):
        name, library, total = section.strip().splitlines()
        row, total_row = library.split(), total.split()
        if (len(row) < 6 or row[0] != '.so' or len(total_row) < 2 or
                total_row[0].lower() != 'total'):
            raise ValueError('Unexpected memory report')
        cost = int(total_row[1])
        pss += cost
        libraries += int(row[1])
        dirty += int(row[5])
        if pid == root:
            main = cost
        elif name.strip() == 'CrForkRenderer':
            renderer_dirty.append(int(row[5]))
    return dict(seconds=round(time.monotonic() - start, 2), processes=len(members),
                renderers=len(renderer_dirty), tree_pss=pss, browser_pss=main,
                so_pss=libraries, so_private_dirty=dirty,
                median_renderer_so_private_dirty=statistics.median(renderer_dirty) if renderer_dirty else None)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--hdc', default='hdc')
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
        print(json.dumps(sample(shell)))
    except (ValueError, IndexError, OSError, subprocess.SubprocessError):
        parser.error('Missing or unstable sample. Check HDC, API 26 output and process lifetimes.')


if __name__ == '__main__':
    main()
