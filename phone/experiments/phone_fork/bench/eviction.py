"""Local-only matched trials for the phone's proactive tab discard policy."""
import argparse
from collections import Counter, defaultdict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
import sys
import threading
import time


PORT = 18788
HOSTS = (f'127.0.0.1:{PORT}', f'localhost:{PORT}')
NAME = r'hold[1-4]|older|heavy|front'
PAGE = Path(__file__).with_suffix('.html').read_bytes()
EVENTS = threading.Lock()
REPORT = re.compile(f'({NAME}) (ready|hidden|shown|error) ([01]) ([0-9]{{1,8}})')
DAY_MS = 86400000


def return_ms(start, end):
    elapsed = (end - start) % DAY_MS
    if elapsed > 60000:
        raise ValueError('Reversed timestamps or return took over a minute')
    return elapsed


def summarize(lines):
    """Validate one run. Fetch events from separate processes may arrive out of order."""
    requests = Counter()
    ready = {}
    hidden = defaultdict(list)
    returned = {}
    for line in lines:
        line = line.strip()
        if match := re.fullmatch(f'get ({NAME})', line):
            requests[match[1]] += 1
            continue
        report = REPORT.fullmatch(line)
        if not report or report[2] == 'error' or int(report[4]) >= DAY_MS:
            raise ValueError('Invalid page event')
        page, stage, flag, timestamp = report.groups()
        stamp = int(timestamp)
        if stage == 'ready' and flag == '0':
            if page in ready:
                raise ValueError('Repeated initial load')
            ready[page] = stamp
        elif stage == 'hidden':
            hidden[page].append((stamp, flag == '1'))
        elif page in ('older', 'heavy') and (stage, flag) in [('ready', '1'), ('shown', '0')]:
            if page in returned:
                raise ValueError('Repeated return')
            returned[page] = (stamp, flag == '1')
        else:
            raise ValueError('Unexpected activation')
    pair = 'older' in ready
    candidates = ('older', 'heavy') if pair else ('heavy',)
    if returned.keys() != set(candidates):
        raise ValueError('Expected one return to each candidate')
    pages = ('hold1', 'hold2', 'hold3', 'older' if pair else 'hold4', 'heavy', 'front')
    expected = Counter(pages)
    discarded = [page for page, (_, flag) in returned.items() if flag]
    if len(discarded) > 1:
        raise ValueError('Both candidates were discarded')
    if ready.keys() != expected.keys() or requests != expected + Counter(discarded):
        raise ValueError('Unexpected load count')
    if hidden.keys() != ready.keys():
        raise ValueError('Unexpected or missing page hide')

    # Anchor all pages to the same device timestamp despite HTTP reordering.
    # These short trials can cross midnight. Beyond half a day the direction
    # of a difference between two time-of-day readings becomes ambiguous.
    def elapsed(stamp):
        return (stamp - ready['hold1']) % DAY_MS

    timeline = []
    for page in pages:
        transitions = hidden[page]
        transitions.sort(key=lambda event: elapsed(event[0]))
        first, flagged = transitions[0]
        if flagged:
            raise ValueError('Invalid initial page hide')
        timeline.extend((elapsed(ready[page]), elapsed(first)))
        if len(transitions) > (2 if page in candidates else 1):
            raise ValueError('Unexpected repeated page hide')

    if pair and len(hidden['older']) != 2:
        raise ValueError('Expected one switch from older to heavy')
    for page in candidates:
        end, discarded_flag = returned[page]
        timeline.append(elapsed(end))
        # The final heavy page may also report its hide when the fixture closes.
        if len(hidden[page]) == 2:
            last, flag = hidden[page][1]
            if flag != discarded_flag:
                raise ValueError('Invalid hide after return')
            timeline.append(elapsed(last))
    if timeline != sorted(timeline) or timeline[-1] >= DAY_MS // 2:
        raise ValueError('Reversed or ambiguous page timestamps')

    front_hidden = hidden['front'][0][0]
    visible_ms = (front_hidden - ready['front']) % DAY_MS
    heavy_end, heavy_discarded = returned['heavy']
    if not pair:
        return dict(discarded=heavy_discarded, front_visible_ms=visible_ms,
                    return_ms=return_ms(front_hidden, heavy_end))

    # The older page also went into the background during the initial six loads.
    # Only its second transition starts the switch to the other candidate.
    older_end = returned['older'][0]
    heavy_start = hidden['older'][1][0]
    return dict(discarded=discarded[0] if discarded else None, front_visible_ms=visible_ms,
                return_ms=dict(older=return_ms(front_hidden, older_end),
                               heavy=return_ms(heavy_start, heavy_end)),
                requests=dict(requests))


def event(*fields):
    with EVENTS:
        print(*fields, flush=True)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, body=b'', *, isolated=False):
        self.send_response(status)
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Content-Security-Policy',
                         "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; "
                         "img-src data:; connect-src 'self'; frame-ancestors 'none'")
        if isolated:
            self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
            self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        self.end_headers()
        self.wfile.write(body)

    def valid_request(self, host):
        post = self.command == 'POST'
        origins = self.headers.get_all('Origin', [])
        lengths = self.headers.get_all('Content-Length', [])
        # BaseHTTPRequestHandler normalizes leading double slashes.
        return (self.requestline.split()[1] == self.path and not self.headers.defects and
                host in HOSTS and self.headers.get_all('Host') == [host] and
                (origins == ['http://' + host] or (not post and not origins)) and
                self.headers.get_all('Sec-Fetch-Site', []) in ([], ['none'], ['same-origin']) and
                (lengths == ['0'] or (not post and not lengths)) and
                'Transfer-Encoding' not in self.headers)

    def do_GET(self):
        host = self.headers.get('Host')
        if (not self.valid_request(host) or not re.fullmatch(f'/({NAME})', self.path) or
                (host == HOSTS[1] and self.path != '/heavy')):
            return self.reply(404)
        event('get', self.path[1:])
        if self.path in ('/older', '/heavy'):
            time.sleep(0.65)
        isolated = (host == HOSTS[1] and self.path == '/heavy' and
                    getattr(self.server, 'isolated_heavy', False))
        self.reply(200, PAGE, isolated=isolated)

    def do_POST(self):
        host = self.headers.get('Host')
        if not self.valid_request(host):
            return self.reply(403)
        match = re.fullmatch(f'/event/({NAME})/(ready|hidden|shown|error)/([01])/([0-9]{{1,8}})', self.path)
        if not match or int(match[4]) >= DAY_MS or (host == HOSTS[1] and match[1] != 'heavy'):
            return self.reply(404)
        event(*match.groups())
        self.reply(204)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--summary', action='store_true', help='Read one trial from stdin')
    parser.add_argument('--isolated-heavy', action='store_true',
                        help='Send COOP and COEP only on the localhost /heavy document')
    args = parser.parse_args()
    if args.summary:
        try:
            print(json.dumps(summarize(sys.stdin)))
        except ValueError as error:
            parser.error(str(error))
        sys.exit(0)
    with ThreadingHTTPServer(('127.0.0.1', PORT), Handler) as server:
        server.isolated_heavy = args.isolated_heavy
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
