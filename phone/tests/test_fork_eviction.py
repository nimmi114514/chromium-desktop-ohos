"""Check the local tab eviction fixture without a phone or a fixed host port."""

from http.client import HTTPConnection
from threading import Thread
from unittest import TestCase
from unittest.mock import patch

from phone.experiments.phone_fork.bench import eviction


class ForkEvictionTest(TestCase):
    @classmethod
    def setUpClass(cls):
        server = eviction.ThreadingHTTPServer(('127.0.0.1', 0), eviction.Handler)
        cls.server = server
        cls.address = server.server_address
        worker = Thread(target=server.serve_forever, kwargs={'poll_interval': 0.02})
        worker.start()
        cls.addClassCleanup(server.server_close)
        cls.addClassCleanup(worker.join)
        cls.addClassCleanup(server.shutdown)

    def request_page(self, path, host=eviction.HOSTS[0], origin=None, body=b''):
        headers = [('Host', host)]
        if origin:
            headers.extend([('Origin', origin), ('Content-Length', str(len(body)))])
        return self.request_with_headers('POST' if origin else 'GET', path, headers, body)

    def request_with_headers(self, method, path, headers, body=b''):
        return self.response(method, path, headers, body)[0]

    def response(self, method, path, headers, body=b''):
        client = HTTPConnection(*self.address, timeout=3)
        try:
            client.putrequest(method, path, skip_host=True)
            for name, value in headers:
                client.putheader(name, value)
            client.endheaders(body)
            response = client.getresponse()
            return response.status, response.headers, response.read()
        finally:
            client.close()

    @patch.object(eviction, 'event')
    def test_isolation_only_on_opted_in_localhost_heavy_document(self, event):
        first, second = eviction.HOSTS

        def check(host, path, expected, *, isolated=False, method='GET', extra=()):
            status, fields, body = self.response(method, path, [('Host', host), *extra])
            self.assertEqual(status, expected)
            self.assertEqual(body, eviction.PAGE if status == 200 else b'')
            self.assertEqual(fields.get_all('Cross-Origin-Opener-Policy', []),
                             ['same-origin'] if isolated else [])
            self.assertEqual(fields.get_all('Cross-Origin-Embedder-Policy', []),
                             ['require-corp'] if isolated else [])

        with patch.object(eviction.time, 'sleep') as delay:
            check(second, '/heavy', 200)
            delay.assert_called_once_with(0.65)
            delay.reset_mock()
            event.reset_mock()
            with patch.object(self.server, 'isolated_heavy', True, create=True):
                check(second, '/heavy', 200, isolated=True)
                delay.assert_called_once_with(0.65)
                event.assert_called_once_with('get', 'heavy')
                for page in ('heavy', 'older', 'hold1', 'hold2', 'hold3', 'hold4', 'front'):
                    check(first, '/' + page, 200)
                event.reset_mock()
                check(second, '/front', 404)
                check(second, '/heavy', 404, extra=[('Origin', 'http://' + first)])
                event.assert_not_called()
                check(second, '/event/heavy/ready/0/12', 204, method='POST',
                      extra=[('Origin', 'http://' + second), ('Content-Length', '0')])
                event.assert_called_once_with('heavy', 'ready', '0', '12')

    @patch.object(eviction, 'event')
    def test_sites(self, event):
        with patch.object(eviction.time, 'sleep') as delay:
            for host in eviction.HOSTS:
                self.assertEqual(self.request_page('/heavy', host), 200)
                delay.assert_called_once_with(0.65)
                delay.reset_mock()
            self.assertEqual(self.request_page('/hold4'), 200)
            delay.assert_not_called()
        self.assertEqual(event.call_count, 3)
        self.assertEqual(self.request_page('/front', eviction.HOSTS[1]), 404)
        self.assertEqual(self.request_page('/hold5'), 404)
        self.assertEqual(self.request_page('/front', 'other.invalid'), 404)
        self.assertEqual(event.call_count, 3)

    @patch.object(eviction, 'event')
    def test_older_candidate_is_local_and_has_the_same_response_delay(self, event):
        first, second = eviction.HOSTS
        with patch.object(eviction.time, 'sleep') as delay:
            self.assertEqual(self.request_page('/older', second), 404)
            self.assertEqual(self.request_page('/older', first), 200)
            delay.assert_called_once_with(0.65)
        event.assert_called_once_with('get', 'older')
        event.reset_mock()
        path = '/event/older/ready/1/123'
        self.assertEqual(self.request_page(path, second, 'http://' + second), 404)
        self.assertEqual(self.request_page(path, first, 'http://' + first), 204)
        event.assert_called_once_with('older', 'ready', '1', '123')

    @patch.object(eviction, 'event')
    def test_only_same_origin_empty_events_are_counted(self, event):
        first, second = eviction.HOSTS
        origin = 'http://' + second
        path = '/event/heavy/ready/1/160'
        self.assertEqual(self.request_page(path, second, origin), 204)
        self.assertEqual(self.request_page(path, first, origin), 403)
        self.assertEqual(self.request_page(path, second, origin, b'test'), 403)
        self.assertEqual(self.request_page('/event/front/ready/0/0', second, origin), 404)
        self.assertEqual(self.request_page(path + '?q=0', second, origin), 404)
        event.assert_called_once_with('heavy', 'ready', '1', '160')

    @patch.object(eviction, 'event')
    def test_navigation_and_same_origin_fetch(self, event):
        first, second = eviction.HOSTS
        navigation = [('Host', first), ('Sec-Fetch-Site', 'none')]
        self.assertEqual(self.request_with_headers('GET', '/front', navigation), 200)
        event.assert_called_once_with('get', 'front')
        for host in (first, second):
            event.reset_mock()
            headers = [('Host', host), ('Origin', 'http://' + host),
                       ('Sec-Fetch-Site', 'same-origin'), ('Content-Length', '0')]
            path = '/event/heavy/hidden/0/86399999'
            self.assertEqual(self.request_with_headers('POST', path, headers), 204)
            event.assert_called_once_with('heavy', 'hidden', '0', '86399999')

    @patch.object(eviction, 'event')
    def test_ambiguous_and_cross_site_requests_never_count(self, event):
        first, second = eviction.HOSTS
        host = ('Host', first)
        origin = ('Origin', 'http://' + first)
        site = ('Sec-Fetch-Site', 'same-origin')
        length = ('Content-Length', '0')
        headers = [host, origin, site, length]
        self.assertEqual(self.request_with_headers('GET', '/front', headers), 200)
        event.reset_mock()
        invalid = [headers + [pair] for pair in headers]
        invalid.extend([headers + [('HOST', second)],
                        headers + [('Transfer-Encoding', '')],
                        headers + [('Transfer-Encoding', 'chunked')],
                        [origin, site, length],
                        [('Host', 'other.invalid'), ('Origin', 'http://other.invalid'), site, length],
                        [host, ('Origin', 'http://' + second), site, length],
                        [host, origin, ('Sec-Fetch-Site', 'cross-site'), length],
                        [host, origin, ('Sec-Fetch-Site', 'same-site'), length]])
        path = '/event/front/ready/0/1'
        for bad in invalid:
            with self.subTest(headers=bad):
                self.assertEqual(self.request_with_headers('GET', '/front', bad), 404)
                self.assertEqual(self.request_with_headers('POST', path, bad), 403)
        for bad in ([host, site, length], [host, origin, site]):
            self.assertEqual(self.request_with_headers('POST', path, bad), 403)
        event.assert_not_called()

    @patch.object(eviction, 'event')
    def test_noncanonical_paths_and_invalid_timestamps_never_count(self, event):
        host = eviction.HOSTS[0]
        for path in ('//front', '/front?x', '/%66ront', '/./front'):
            self.assertEqual(self.request_page(path), 404)
        for path in ('//event/front/ready/0/1', '/event/front/ready/0/86400000',
                     '/event/front/ready/0/1#', '/event/front/ready/0/%31'):
            self.assertIn(self.request_page(path, host, 'http://' + host), (403, 404))
        event.assert_not_called()


class EvictionSummaryTest(TestCase):
    def setUp(self):
        self.events = []
        self.pages = ('hold1', 'hold2', 'hold3', 'hold4', 'heavy', 'front')
        for i, page in enumerate(self.pages):
            stamp = 86284990 + 1000 * i
            self.events.extend([f'get {page}', f'{page} ready 0 {stamp}'])
            if page != 'front':
                self.events.append(f'{page} hidden 0 {stamp + 200}')
        self.events.append('front hidden 0 86399990')

    def test_warm_return_across_midnight(self):
        self.assertEqual(eviction.summarize(self.events + ['heavy shown 0 25']),
                         dict(discarded=False, front_visible_ms=110000, return_ms=35))

    def test_missing_initial_hides_even_with_cleanup(self):
        end = ['heavy shown 0 25', 'heavy hidden 0 85']
        self.assertEqual(eviction.summarize(self.events + end)['return_ms'], 35)
        for page in self.pages:
            rows = [line for line in self.events if not line.startswith(page + ' hidden ')]
            with self.subTest(missing=page), self.assertRaises(ValueError):
                eviction.summarize(rows + end)

    def test_reversed_front_visibility_is_not_a_day_long_trial(self):
        for stamp in (86289989, 86284989):
            rows = self.events[:-1] + [f'front hidden 0 {stamp}', f'heavy shown 0 {stamp + 35}']
            with self.subTest(stamp=stamp), self.assertRaises(ValueError):
                eviction.summarize(rows)

    def test_reload_requires_one_extra_request(self):
        end = ['heavy ready 1 700', 'get heavy']
        self.assertEqual(eviction.summarize(self.events + end),
                         dict(discarded=True, front_visible_ms=110000, return_ms=710))
        for invalid in [[], end[:1], end * 2, end + ['get hold1'],
                        end + ['front error 0 1'], end + ['heavy shown 0 2']]:
            with self.subTest(events=invalid), self.assertRaises(ValueError):
                eviction.summarize(self.events + invalid)


class EvictionCandidateTest(TestCase):
    def setUp(self):
        self.pages = ('hold1', 'hold2', 'hold3', 'older', 'heavy', 'front')
        self.events = []
        for i, page in enumerate(self.pages):
            stamp = 86280000 + 1000 * i
            self.events.extend([f'get {page}', f'{page} ready 0 {stamp}'])
            if page != 'front':
                self.events.append(f'{page} hidden 0 {stamp + 200}')
        self.events.append('front hidden 0 86399990')

    def test_candidate_returns_and_requests(self):
        for victim in ('older', 'heavy', None):
            with self.subTest(victim=victim):
                # The second page's report can arrive before the first page's hide.
                end = ['older ready 1 740' if victim == 'older' else 'older shown 0 15',
                       'heavy ready 1 1750' if victim == 'heavy' else 'heavy shown 0 1030',
                       f'older hidden {int(victim == "older")} 1000']
                if victim:
                    end.append(f'get {victim}')
                result = eviction.summarize(self.events + end)
                cleanup = f'heavy hidden {int(victim == "heavy")} 3000'
                self.assertEqual(eviction.summarize(self.events + end + [cleanup]), result)
                self.assertEqual(result, dict(
                    discarded=victim,
                    front_visible_ms=114990,
                    return_ms=dict(older=750 if victim == 'older' else 25,
                                   heavy=750 if victim == 'heavy' else 30),
                    requests={p: 2 if p == victim else 1 for p in self.pages}))

    def test_setup_across_midnight_with_reordered_reports(self):
        end = ['older shown 0 15', 'older hidden 0 1000', 'heavy ready 1 1750',
               'get heavy', 'heavy hidden 1 3000']
        rows = self.events + end
        shifted = []
        for line in reversed(rows):
            if not line.startswith('get '):
                prefix, stamp = line.rsplit(' ', 1)
                line = f'{prefix} {(int(stamp) + 118000) % eviction.DAY_MS}'
            shifted.append(line)
        self.assertEqual(eviction.summarize(shifted), eviction.summarize(rows))

    def test_rejects_inconsistent_candidate_times(self):
        rows = self.events + ['older shown 0 15', 'older hidden 0 1000', 'heavy shown 0 1030']
        for old, new in [('older hidden 0 86283200', 'older hidden 0 86284500'),
                         ('heavy hidden 0 86284200', 'heavy hidden 0 86399989'),
                         ('older hidden 0 1000', 'older hidden 0 10'),
                         ('front ready 0 86285000', 'front ready 0 86399991')]:
            with self.subTest(replacement=new), self.assertRaises(ValueError):
                eviction.summarize([new if row == old else row for row in rows])

    def test_reject_mismatched_returns_and_control_reloads(self):
        end = ['older shown 0 15', 'older hidden 0 1000', 'heavy ready 1 1750']
        for invalid in [end, end + ['get older'], end + ['get heavy', 'get hold3'],
                        end + ['get heavy', 'heavy shown 0 1900'],
                        end[1:] + ['get heavy'], end[::2] + ['get heavy'],
                        ['older shown 0 15', 'older hidden 1 1000', 'heavy shown 0 1030'],
                        ['older ready 1 740', 'older hidden 1 1000', 'heavy ready 1 1750',
                         'get older', 'get heavy']]:
            with self.subTest(events=invalid), self.assertRaises(ValueError):
                eviction.summarize(self.events + invalid)

    def test_invalid_cleanup_or_missing_initial_hides(self):
        end = ['older shown 0 15', 'older hidden 0 1000', 'heavy ready 1 1750', 'get heavy']
        for extra in [['heavy hidden 0 3000'], ['heavy hidden 1 500'],
                      ['heavy hidden 1 2700'] * 2, ['hold1 hidden 0 3000'],
                      ['older hidden 0 3000'], ['hold4 hidden 0 3000']]:
            with self.subTest(events=extra), self.assertRaises(ValueError):
                eviction.summarize(self.events + end + extra)
        for page in self.pages:
            rows = [v for v in self.events if not v.startswith(page + ' hidden ')]
            with self.subTest(missing=page), self.assertRaises(ValueError):
                eviction.summarize(rows + end)
