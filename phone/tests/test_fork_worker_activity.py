"""Exercise the loopback Worker activity fixture without a browser or device."""

import json
from http.client import HTTPConnection
from pathlib import Path
import shutil
import subprocess
from threading import Event, Thread
from unittest import TestCase, skipUnless
from unittest.mock import call, patch

from phone.experiments.phone_fork.bench import worker_activity


class ForkWorkerActivityTest(TestCase):
    def setUp(self):
        self.server = worker_activity.TrialServer(0)
        thread = Thread(target=self.server.serve_forever, args=(0.02,))
        thread.start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)
        self.scope = self.server.scope
        self.origin = f'http://127.0.0.1:{self.server.server_port}'

    def request(self, path, method='GET', headers=None):
        connection = HTTPConnection(*self.server.server_address, timeout=3)
        try:
            body = b'' if method == 'POST' else None
            connection.request(method, self.scope + path, body=body, headers=headers or {})
            response = connection.getresponse()
            self.assertEqual(response.headers['Cache-Control'], 'no-store')
            return response.status, response.headers, response.read()
        finally:
            connection.close()

    def test_scope_and_origin(self):
        with patch.object(self.server, 'event') as event:
            status, headers, page = self.request('owner/')
            self.assertEqual(status, 200)
            self.assertIn(b'../activity.js', page)
            self.assertIn("worker-src 'self'", headers['Content-Security-Policy'])
            self.assertEqual(self.request('front/')[0], 200)
            self.assertEqual(self.request('activity.js')[0], 200)
            for kind in worker_activity.KINDS:
                status, headers, _ = self.request(f'owner/{kind}.js')
                self.assertEqual(status, 200)
                self.assertEqual(headers.get_content_type(), 'text/javascript')
                self.assertNotIn('Service-Worker-Allowed', headers)
            for path in ('front/service.js', 'service.js', 'owner/service.js?x', 'owner/../front/'):
                self.assertEqual(self.request(path)[0], 404)
            for headers in ({'Host': 'localhost'}, {'Sec-Fetch-Site': 'cross-site'},
                            {'Origin': 'http://example.invalid'}):
                self.assertEqual(self.request('owner/', headers=headers)[0], 403)
            self.assertEqual(self.request('owner/loaded/1', 'POST')[0], 403)
            headers = {'Origin': self.origin}
            self.assertEqual(self.request('owner/loaded/1', 'POST', headers)[0], 204)
            self.assertEqual(self.request('owner/loaded/2', 'POST', headers)[0], 404)
            self.assertEqual(self.request('task/unknown', 'POST', headers)[0], 404)
            self.assertEqual(event.call_args_list, [call('get', 'owner'), call('get', 'front'),
                                                   call('owner', 'wasDiscarded', '1')])

    def test_duration_is_local_to_one_server(self):
        with worker_activity.TrialServer(0, task_seconds=60) as other:
            self.assertEqual(other.task_seconds, 60)
            self.assertIn(b'Start 60-second request', other.page)
            self.assertNotIn(b'{{TASK_SECONDS}}', other.page)
            self.assertIn(b'Start 12-second request', self.server.page)
        for seconds in [0, -1, 81, True, 1.5, '12']:
            with self.subTest(seconds=seconds), self.assertRaises(ValueError):
                worker_activity.TrialServer(0, task_seconds=seconds)

    def test_single_inflight_task_per_kind(self):
        started = Event()
        finish = Event()
        responses = []
        headers = {'Origin': self.origin}

        def wait(seconds):
            self.assertEqual(seconds, 12)
            started.set()
            self.assertTrue(finish.wait(2))

        def make_request():
            responses.append(self.request('task/shared', 'POST', headers)[0])

        with patch.object(worker_activity, 'sleep', wait), patch.object(self.server, 'event') as event:
            thread = Thread(target=make_request)
            thread.start()
            try:
                self.assertTrue(started.wait(2))
                self.assertEqual(self.request('task/shared', 'POST', headers)[0], 409)
            finally:
                finish.set()
                thread.join()
            self.assertEqual(responses, [204])
            self.assertEqual(self.request('task/shared', 'POST', headers)[0], 204)
            self.assertEqual(event.call_args_list, [call('task', 'started', 'shared'),
                                                   call('task', 'response', 'shared')] * 2)

    def test_forward_requires_service_worker_marker(self):
        origin = {'Origin': self.origin}
        relay = {**origin, 'X-Worker-Relay': '1'}
        for kind, script in (('forward', 'relay.js'), ('forwardshared', 'relayshared.js'),
                             ('forwardpair', 'relaypair.js')):
            with self.subTest(kind=kind), patch.object(self.server, 'task_seconds', 23), \
                    patch.object(worker_activity, 'sleep') as wait, patch.object(self.server, 'event') as event:
                task = f'task/{kind}'
                self.assertEqual(self.request(f'owner/{script}')[0], 200)
                self.assertEqual(self.request(f'front/{script}')[0], 404)
                self.assertEqual(self.request(task, 'POST', origin)[0], 403)
                self.assertEqual(self.request(task, 'POST', {**origin, 'X-Worker-Relay': '0'})[0], 403)
                self.assertEqual(self.request(task, 'POST', {'X-Worker-Relay': '1'})[0], 403)
                self.assertEqual(self.request(task + '?x', 'POST', relay)[0], 404)
                self.assertEqual(self.request(task, 'POST', relay)[0], 204)
                self.assertEqual(self.request(f'owner/received/{kind}', 'POST', origin)[0], 204)
                self.assertEqual(self.request(f'front/received/{kind}', 'POST', origin)[0], 404)
                wait.assert_called_once_with(23)
                self.assertEqual(event.call_args_list, [call('task', 'rejected', kind)] * 2 +
                                 [call('task', 'started', kind), call('task', 'response', kind),
                                  call('owner', 'received', kind)])

    def test_early_reply_and_background_completion_are_distinct(self):
        origin = {'Origin': self.origin}
        relay = {**origin, 'X-Worker-Relay': '1'}
        with patch.object(self.server, 'task_seconds', 60), patch.object(worker_activity, 'sleep') as delay, \
                patch.object(self.server, 'event') as event:
            self.assertEqual(self.request('owner/relayafter.js')[0], 200)
            self.assertEqual(self.request('front/relayafter.js')[0], 404)
            self.assertEqual(self.request('task/after', 'POST', origin)[0], 403)
            self.assertEqual(self.request('task/after?x', 'POST', relay)[0], 404)
            self.assertEqual(self.request('owner/accepted/after', 'POST', origin)[0], 204)
            self.assertEqual(self.request('task/after', 'POST', relay)[0], 204)
            delay.assert_called_once_with(60)
            for outcome in ('empty', 'present', 'unknown', 'failed'):
                path = 'service/after/' + outcome
                self.assertEqual(self.request(path, 'POST', origin)[0], 403)
                self.assertEqual(self.request(path, 'POST', relay)[0], 204)
            for path in ('owner/received/after', 'owner/peer/accepted/after', 'front/accepted/after',
                         'service/after/empty?x', 'service/after/other'):
                self.assertEqual(self.request(path, 'POST', relay)[0], 404)
            self.assertEqual(event.call_args_list, [
                call('task', 'rejected', 'after'), call('owner', 'accepted', 'after', '202'),
                call('task', 'started', 'after'), call('task', 'response', 'after'),
                call('service', 'received', 'after', 'empty'), call('service', 'received', 'after', 'present'),
                call('service', 'received', 'after', 'unknown'), call('service', 'failed', 'after')])

    def test_forward_pair_separate_receipts(self):
        headers = {'Origin': self.origin}
        with patch.object(self.server, 'event') as event:
            self.assertEqual(self.request('owner/peer')[0], 200)
            self.assertEqual(self.request('owner/peer/')[0], 404)
            for client in ('owner/', 'owner/peer/'):
                for receipt in ('loaded/0', 'connected/forwardpair', 'received/forwardpair', 'loaded/1'):
                    self.assertEqual(self.request(client + receipt, 'POST', headers)[0], 204)
            for path in ('front/connected/forwardpair', 'owner/peer/received/forwardshared',
                         'owner/peer/received/forwardpair?x', 'owner/connected/forward'):
                self.assertEqual(self.request(path, 'POST', headers)[0], 404)
            expected = [call('get', 'peer')]
            for role in ('owner', 'peer'):
                expected.extend([call(role, 'wasDiscarded', '0'), call(role, 'connected', 'forwardpair'),
                                 call(role, 'received', 'forwardpair'), call(role, 'wasDiscarded', '1')])
            self.assertEqual(event.call_args_list, expected)

    def run_script(self, case):
        scripts = [self.server.page_script.decode(), self.server.worker_script.decode()]
        subprocess.run(['node', Path(__file__).with_suffix('.cjs'), case],
                       input=json.dumps(scripts), text=True, check=True, timeout=8)

    @skipUnless(shutil.which('node'), 'Node.js is required for Worker script tests')
    def test_worker_script(self):
        self.run_script('worker')

    @skipUnless(shutil.which('node'), 'Node.js is required for Worker script tests')
    def test_forward_scripts(self):
        self.run_script('forward')
