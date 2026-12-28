"""Read anonymous process-leader and optional fork Renderer thread statistics."""

import argparse
import json
import re
import subprocess

if __package__:
    from .memory import STARTING_CHILD_NAMES, process_tree
else:
    from memory import STARTING_CHILD_NAMES, process_tree


ROLES = {'CrForkRenderer': 'renderer', 'CrForkUtility': 'utility',
         'ohos-fork-serve': 'server', 'ohos-fork-server': 'server'}
FIELDS = ('Pid', 'PPid', 'Uid', 'Threads', 'NoNewPrivs', 'Seccomp', 'Seccomp_filters')

# Read one Renderer per HDC call. The task glob expands before the loop,
# then globbing is disabled while splitting the numeric tail of stat.
# Only selected numeric values cross HDC.
THREAD_READER = r'''
    set -f
    tid=${task##*/}
    case "$tid" in ''|*[!0-9]*) exit 1 ;; esac
    {
        IFS= read -r stat && ! IFS= read -r extra
    } < "$task/stat" || exit 1
    case "$stat" in "$tid ("*") "*) ;; *) exit 1 ;; esac
    # stat field 22 is the 20th field following the parenthesized comm.
    set -- ${stat##*) }
    start=${20}
    case "$start" in ''|*[!0-9]*) exit 1 ;; esac
    seen=" "
    while read -r key first second third fourth extra; do
        case "$key" in
            Tgid:|Pid:|PPid:|Uid:|Threads:|NoNewPrivs:|Seccomp:|Seccomp_filters:) ;;
            *) continue ;;
        esac
        case "$seen" in *" $key "*) exit 1 ;; esac
        seen="$seen$key "
        case "$first" in ''|*[!0-9]*) exit 1 ;; esac
        if [ "$key" = Uid: ]; then
            for value in "$second" "$third" "$fourth"; do
                case "$value" in ''|*[!0-9]*) exit 1 ;; esac
            done
            [ -z "$extra" ] || exit 1
        else
            [ -z "$second" ] || exit 1
        fi
        case "$key" in
            Tgid:) tgid=$first ;;
            Pid:) pid=$first ;;
            PPid:) parent=$first ;;
            Uid:) uid="$first $second $third $fourth" ;;
            Threads:) threads=$first ;;
            NoNewPrivs:) nnp=$first ;;
            Seccomp:) seccomp=$first ;;
            Seccomp_filters:) filters=$first ;;
        esac
    done < "$task/status" || exit 1
    set -- $seen
    [ "$#" -eq 8 ] || exit 1
    printf '%s\n' "$tid $start $tgid $pid $parent $uid $threads $nnp $seccomp $filters"
done
printf 'END\n'
'''


def parse_status(fields, pid, parent):
    values = {}
    for key, columns in fields:
        count = 4 if key == 'Uid' else 1
        if (key not in FIELDS or key in values or len(columns) != count or
                any(not re.fullmatch('[0-9]+', c) for c in columns)):
            raise ValueError('Malformed status')
        # A mixed real/effective/saved/filesystem identity needs a separate
        # review. Do not silently report only one UID as representative.
        if len(set(columns)) != 1:
            raise ValueError('Mixed identities')
        values[key] = int(columns[0])
    if (len(values) != len(FIELDS) or values['Pid'] != pid or values['PPid'] != parent or
            values['Threads'] < 1 or values['NoNewPrivs'] not in (0, 1) or
            values['Seccomp'] not in (0, 1, 2) or
            (values['Seccomp'] == 2) != (values['Seccomp_filters'] > 0)):
        raise ValueError('Incomplete or inconsistent status')
    return values


def read_leader(section, pid, parent):
    name, *lines = section.strip().splitlines()
    if not name.strip() or name.strip() in STARTING_CHILD_NAMES:
        raise ValueError('Unstable process role')
    fields = [line.partition(':') for line in lines]
    if any(not colon for _, colon, _ in fields):
        raise ValueError('Malformed status')
    return name.strip(), parse_status(
        ((key, value.split()) for key, _, value in fields), pid, parent)


def read_leaders(shell, members):
    ids = ' '.join(map(str, members))
    fields = '|'.join(FIELDS)
    cmd = (f'for p in {ids}; do echo NEXT; cat /proc/$p/comm; '
           f'grep -E "^({fields}):" /proc/$p/status; done')
    report = shell(cmd).replace('\r', '')
    prefix, *sections = report.split('NEXT\n')
    if prefix.strip() or len(sections) != len(members):
        raise ValueError('Missing process status')
    return {pid: read_leader(section, pid, members[pid])
            for pid, section in zip(members, sections, strict=True)}


class ThreadListUnavailable(ValueError):
    """HDC can read the process leader but cannot enumerate its threads."""


def read_renderer_threads(shell, pid, leader):
    directory = f'/proc/{pid}/task'
    cmd = (f'if [ -d {directory} ] && [ ! -r {directory} ]; then '
           'echo THREAD_LIST_UNAVAILABLE; exit 0; fi\n'
           f'for task in {directory}/[0-9]*; do\n{THREAD_READER}')
    report = shell(cmd).replace('\r', '').splitlines()
    if report == ['THREAD_LIST_UNAVAILABLE']:
        raise ThreadListUnavailable('Renderer thread list unavailable')
    if not report or report[-1] != 'END' or len(report) - 1 != leader['Threads']:
        raise ValueError('Missing Renderer thread status')
    threads = {}
    for line in report[:-1]:
        columns = line.split()
        if len(columns) != 13 or any(not re.fullmatch('[0-9]+', c) for c in columns):
            raise ValueError('Malformed Renderer thread status')
        tid, start, tgid = map(int, columns[:3])
        if tid < 1 or tid in threads or tgid != pid:
            raise ValueError('Inconsistent Renderer thread identity')
        pid_column, parent, real, effective, saved, filesystem, count, nnp, seccomp, filters = columns[3:]
        status = parse_status(zip(FIELDS, ([pid_column], [parent], [real, effective, saved, filesystem],
                                           [count], [nnp], [seccomp], [filters]), strict=True),
                              tid, leader['PPid'])
        if status['Threads'] != leader['Threads']:
            raise ValueError('Renderer thread count changed')
        threads[tid] = (start, status)
    if pid not in threads or threads[pid][1] != leader:
        raise ValueError('Renderer leader changed')
    return threads


def summarize_renderer_threads(shell, root, leaders):
    renderers = {pid: status for pid, (name, status) in leaders.items()
                 if pid != root and ROLES.get(name) == 'renderer'}
    snapshots = {pid: read_renderer_threads(shell, pid, status)
                 for pid, status in renderers.items()}
    for pid, status in renderers.items():
        if read_renderer_threads(shell, pid, status) != snapshots[pid]:
            raise ValueError('Renderer threads changed')
    browser_uid = leaders[root][1]['Uid']
    seccomp = {'disabled': 0, 'strict': 0, 'filter': 0}
    total = same_uid = nnp = 0
    filters = []
    for threads in snapshots.values():
        for _, status in threads.values():
            total += 1
            same_uid += status['Uid'] == browser_uid
            nnp += status['NoNewPrivs']
            seccomp[('disabled', 'strict', 'filter')[status['Seccomp']]] += 1
            filters.append(status['Seccomp_filters'])
    return dict(processes=len(renderers), threads=total, same_uid=same_uid, nnp=nnp,
                seccomp=seccomp, min_filters=min(filters, default=None),
                max_filters=max(filters, default=None))


def sample(shell, *, renderer_threads=False):
    root, members = process_tree(shell)
    leaders = read_leaders(shell, members)
    if renderer_threads:
        threads = summarize_renderer_threads(shell, root, leaders)
        if read_leaders(shell, members) != leaders:
            raise ValueError('Process leaders changed')
    if process_tree(shell) != (root, members):
        raise ValueError('Process tree changed')
    browser_uid = leaders[root][1]['Uid']
    roles = {}
    for pid, (name, status) in leaders.items():
        role = 'browser' if pid == root else ROLES.get(name, 'other')
        filters = status['Seccomp_filters']
        info = roles.setdefault(role, dict(processes=0, same_uid=0, threads=0, leaders_nnp=0,
                                           leaders_filtered=0, min_filters=filters, max_filters=filters))
        info['processes'] += 1
        info['same_uid'] += status['Uid'] == browser_uid
        info['threads'] += status['Threads']
        info['leaders_nnp'] += status['NoNewPrivs']
        info['leaders_filtered'] += status['Seccomp'] == 2
        info['min_filters'] = min(info['min_filters'], filters)
        info['max_filters'] = max(info['max_filters'], filters)
    result = dict(processes=len(leaders), distinct_uids=len({s['Uid'] for _, s in leaders.values()}),
                  roles=roles)
    if renderer_threads:
        result['renderer_threads'] = threads
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--hdc', default='hdc')
    parser.add_argument('--renderer-threads', action='store_true',
                        help='Include stable per-thread fork Renderer aggregates')
    args = parser.parse_args()

    def run(*command):
        return subprocess.run([args.hdc, *command], capture_output=True, text=True,
                              timeout=30, check=True).stdout.strip()

    try:
        target = run('list', 'targets')
        if not re.fullmatch(r'[a-zA-Z0-9:._-]+', target):
            parser.error('Connect one test phone')

        def shell(cmd):
            return run('-t', target, 'shell', cmd)

        if shell('param get const.product.devicetype') != 'phone':
            parser.error('Expected a phone')
        print(json.dumps(sample(shell, renderer_threads=args.renderer_threads), sort_keys=True))
    except ThreadListUnavailable:
        parser.error('HDC cannot enumerate Renderer threads. Omit --renderer-threads '
                     'to check process leaders only.')
    except (ValueError, OSError, subprocess.SubprocessError):
        parser.error('No reliable sample. Check HDC, process lifetimes and status field availability.')


if __name__ == '__main__':
    main()
