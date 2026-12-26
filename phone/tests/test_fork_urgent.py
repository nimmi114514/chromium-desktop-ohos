"""Exercise the urgent-discard loopback pages on an ephemeral host port."""

from base64 import b64encode
from hashlib import sha256
from http.client import HTTPConnection
import json
import re
import shutil
import subprocess
from threading import Thread
from unittest import TestCase, skipUnless
from unittest.mock import call, patch

from phone.experiments.phone_fork.bench import urgent


HOST = ('Host', urgent.HOST)
ORIGIN = ('Origin', 'http://' + urgent.HOST)
EMPTY = ('Content-Length', '0')
POST = (HOST, ORIGIN, EMPTY)


class ForkUrgentTest(TestCase):
    @classmethod
    def setUpClass(cls):
        server = urgent.ThreadingHTTPServer(('127.0.0.1', 0), urgent.Handler)
        cls.address = server.server_address
        worker = Thread(target=server.serve_forever, kwargs={'poll_interval': 0.02})
        worker.start()
        cls.addClassCleanup(server.server_close)
        cls.addClassCleanup(worker.join)
        cls.addClassCleanup(server.shutdown)

    def request(self, method, path, headers, body=b''):
        client = HTTPConnection(*self.address, timeout=3)
        try:
            # Explicit headers allow duplicate, absent and malformed cases.
            client.putrequest(method, path, skip_host=True)
            for key, value in headers:
                client.putheader(key, value)
            client.endheaders(body)
            response = client.getresponse()
            return response.status, response.headers, response.read().decode()
        finally:
            client.close()

    @patch.object(urgent, 'event')
    def test_pages_have_memory_markers_and_no_store(self, event):
        for name in ('form', 'post', 'plain', 'front'):
            method, headers = ('POST', POST) if name == 'post' else ('GET', (HOST,))
            status, fields, page = self.request(method, '/' + name, headers)
            self.assertEqual(status, 200)
            self.assertEqual(fields['Cache-Control'], 'no-store')
            self.assertIn('window.marker = ', page)
            self.assertNotIn('localStorage', page)
            self.assertNotIn('sessionStorage', page)
            if name == 'form':
                note = re.search(r'<input\b[^>]*\bid="note"[^>]*>', page)
                self.assertIsNotNone(note)
                self.assertLess(note.end(), page.index('<form '))
                self.assertNotRegex(note[0], r'(?i)\s(?:name|form)\s*=')
                self.assertIn('method="post" action="/post" target="_blank" rel="noopener"', page)
                self.assertNotIn(' name=', page.split('<form ')[1].split('</form>')[0])
            else:
                self.assertNotIn('<form ', page)
            if name == 'front':
                self.assertIn("navigator.wakeLock.request('screen')", page)
            csp = fields['Content-Security-Policy']
            for directive in ("default-src 'none'", "form-action 'self'", "connect-src 'self'",
                              "frame-ancestors 'none'", "base-uri 'none'"):
                self.assertIn(directive, csp)
            for tag in ('style', 'script'):
                source = re.search(f'<{tag}>(.*?)</{tag}>', page, re.S)[1]
                digest = b64encode(sha256(source.encode()).digest()).decode()
                self.assertIn(f"{tag}-src 'sha256-{digest}'", csp)
        self.assertEqual(event.call_args_list, [call('GET', 'form'), call('POST', 'post'),
                                                call('GET', 'plain'), call('GET', 'front')])

    @skipUnless(shutil.which('node'), 'Node.js required for the inline page script')
    @patch.object(urgent, 'event')
    def test_page_reports_only_on_load_and_visibility_changes(self, event):
        # Run the served script with an in-memory fetch recorder and no network.
        _, _, page = self.request('GET', '/form', (HOST,))
        source = re.search(r'<script>(.*?)</script>', page, re.S)[1]
        harness = """
const script = new (require('node:vm').Script)(require('node:fs').readFileSync(0, 'utf8'));
function run(wasDiscarded) {
  const window = new EventTarget();
  const document = new EventTarget();
  const note = {value: ''};
  document.querySelector = key => key === '#note' ? note : {};
  if (wasDiscarded !== undefined) document.wasDiscarded = wasDiscarded;
  document.visibilityState = 'visible';
  const calls = [];
  function fetch(url, options) { calls.push([url, options]); }
  script.runInNewContext({window, document, location: {pathname: '/form'}, fetch});
  const counts = [calls.length];
  window.dispatchEvent(new Event('load'));
  counts.push(calls.length);
  note.value = 'fixture-only text';
  for (const state of ['hidden', 'visible']) {
    document.visibilityState = state;
    document.dispatchEvent(new Event('visibilitychange'));
    counts.push(calls.length);
  }
  return {counts, calls};
}
console.log(JSON.stringify([run(false), run(true), run(undefined)]));
"""
        result = subprocess.run(['node', '-e', harness], input=source, encoding='utf-8',
                                stdout=subprocess.PIPE, check=True, timeout=5)
        options = dict(method='POST', keepalive=True, credentials='omit')
        self.assertEqual(json.loads(result.stdout), [
            dict(counts=[0, 1, 2, 3], calls=[
                [f'/status/form/ready/{flag}/1', options],
                [f'/status/form/visibility/{flag}/0', options],
                [f'/status/form/visibility/{flag}/1', options]])
            for flag in (0, 1, -1)])
        event.assert_called_once_with('GET', 'form')

    @patch.object(urgent, 'event')
    def test_reports_only_fixture_flags(self, event):
        for path in ('/status/form/ready/0/1', '/status/post/visibility/0/0',
                     '/status/plain/ready/1/1', '/status/front/ready/-1/1'):
            status, fields, body = self.request('POST', path, POST)
            self.assertEqual((status, body), (204, ''))
            self.assertEqual(fields['Cache-Control'], 'no-store')
        self.assertEqual(event.call_args_list, [
            call('ready', 'form', 'discarded=0', 'visible=1'),
            call('visibility', 'post', 'discarded=0', 'visible=0'),
            call('ready', 'plain', 'discarded=1', 'visible=1'),
            call('ready', 'front', 'discarded=-1', 'visible=1')])

    @patch.object(urgent, 'event')
    def test_rejects_non_fixture_requests_without_logging(self, event):
        for path in ('/post', '/form?q=1', '//plain', '/front/', '/status/form/ready/0/1'):
            self.assertEqual(self.request('GET', path, (HOST,))[0], 404)
        for path in ('/form', '/post?q=1', '/status/other/ready/0/1', '/status/post/ready/2/0',
                     '/status/post/ready/1/1?note=test', '/status/form/visibility/0/2'):
            self.assertEqual(self.request('POST', path, POST)[0], 404)
        for headers in ((), (('Host', 'other.invalid'),), (HOST, HOST),
                        (HOST, ('Origin', 'http://other.invalid')),
                        (HOST, ('Sec-Fetch-Site', 'cross-site'))):
            self.assertEqual(self.request('GET', '/form', headers)[0], 404)
        for path in ('/post', '/status/plain/ready/0/0'):
            for headers in ((HOST, EMPTY), (HOST, ORIGIN), (ORIGIN, EMPTY),
                            (HOST, ('Origin', 'null'), EMPTY),
                            (HOST, ('Origin', f'http://localhost:{urgent.PORT}'), EMPTY),
                            POST + (HOST,), POST + (ORIGIN,), POST + (EMPTY,),
                            POST + (('Transfer-Encoding', ''),),
                            POST + (('Transfer-Encoding', 'chunked'),),
                            POST + (('Sec-Fetch-Site', 'same-site'),),
                            POST + (('Sec-Fetch-Site', 'cross-site'),)):
                self.assertEqual(self.request('POST', path, headers)[0], 403)
            self.assertEqual(self.request('POST', path, (HOST, ORIGIN, ('Content-Length', '4')),
                                          b'test')[0], 403)
        event.assert_not_called()
