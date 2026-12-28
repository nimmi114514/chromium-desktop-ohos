"""Run the unpacked MV3 fixtures in isolated JS worlds without an OHOS device."""

import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from unittest import TestCase, skipUnless

from phone.experiments.phone_fork.bench import mv3_bench


class MV3BenchTest(TestCase):
    def setUp(self):
        temporary = TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / 'extensions'

    def test_stage_is_local_and_does_not_overwrite(self):
        with self.assertRaises(ValueError):
            mv3_bench.stage(self.root, 2, True)
        mv3_bench.stage(self.root, 6, True)
        with self.assertRaises(FileExistsError):
            mv3_bench.stage(self.root, 1, False)
        self.assertEqual(len(list(self.root.iterdir())), 6)
        for folder in self.root.iterdir():
            manifest = json.loads((folder / 'manifest.json').read_text(encoding='utf-8'))
            self.assertEqual(manifest['manifest_version'], 3)
            self.assertEqual(manifest['permissions'], ['storage'])
            self.assertNotIn('host_permissions', manifest)
            self.assertEqual(manifest['background'], {'service_worker': 'worker.js'})
            self.assertEqual(manifest['content_scripts'], [{
                'matches': ['http://127.0.0.1/hold'],
                'include_globs': ['http://127.0.0.1:18784/hold'],
                'js': ['panel.js'],
            }])

    @skipUnless(shutil.which('node'), 'Node.js required for the JS fixture')
    def test_restarted_and_active_workers_with_and_without_tab_events(self):
        for count, listen in [(6, True), (1, False)]:
            directory = self.root.with_name(str(count))
            mv3_bench.stage(directory, count, listen)
            subprocess.run(['node', '-e', FIXTURE, str(directory), str(count), str(int(listen))],
                           check=True, timeout=10)


FIXTURE = r"""
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const root = process.argv[1], count = Number(process.argv[2]), listen = Number(process.argv[3]);
const clicks = [];
class Element {
  children = {};
  rows = [];
  cells = [];
  constructor(type) { this.type = type; }
  append(node) { this.children[node.type] = node; }
  querySelector(type) { return this.children[type]; }
  insertRow() { this.rows.push(new Element('tr')); return this.rows.at(-1); }
  insertCell() { this.cells.push({}); return this.cells.at(-1); }
  deleteCell(index) { assert.equal(index, -1); this.cells.pop(); }
  addEventListener(type, listener) { assert.equal(type, 'click'); clicks.push(listener); }
}
const main = new Element('main');
const document = {
  getElementById: () => main.children.section,
  createElement: type => new Element(type),
  querySelector: type => { assert.equal(type, 'main'); return main; },
};
const read = (i, script) => fs.readFileSync(root + '/mv3_' + i + '/' + script + '.js', 'utf8');
const tab = new Proxy({}, {get() { throw new Error('Tab data must not be read'); }});
const stores = Array.from({length: count}, () => ({}));
let reads = 0, starts = 0;
for (let i = count; i >= 1; --i) {
  const local = {get: async () => { ++reads; return {...stores[i - 1]}; }};
  vm.runInNewContext(read(i, 'panel'), {document, chrome: {storage: {local}}});
}
function runWorker(i, events) {
  const listeners = {};
  const event = name => ({addListener: fn => { listeners[name] = fn; }});
  const local = {set: async values => Object.assign(stores[i - 1], values)};
  const chrome = {runtime: {onInstalled: event('install'), onStartup: event('startup')},
                  storage: {local}, tabs: {onCreated: event('tab')}};
  vm.runInNewContext(read(i, 'worker'), {chrome, crypto: {randomUUID: () => String(++starts)}});
  assert.equal(Number('tab' in listeners), listen);
  for (const name of events) listeners[name]?.(tab);
}
async function measure(expected) {
  const before = JSON.stringify(stores);
  await Promise.all(clicks.map(callback => callback()));
  assert.equal(JSON.stringify(stores), before);
  const rows = main.children.section.children.table.rows;
  for (let i = 1; i <= count; ++i) {
    assert.deepEqual(rows[i].cells.map(cell => cell.textContent), [i, ...expected]);
  }
}
(async () => {
  assert.equal(clicks.length, count);
  assert.equal(reads, 0);
  for (let i = 1; i <= count; ++i) runWorker(i, ['install', 'startup', 'tab']);
  await measure([1, 1, 1, listen, 0]);
  for (let round = 1; round <= 2; ++round) {
    if (listen) {
      for (let i = 1; i <= count; ++i) runWorker(i, ['tab', 'tab', 'tab']);
    }
    const expected = [1 + listen * round, 1, 1, listen * (1 + 3 * round), listen * round];
    await measure(expected);
    await measure(expected);
  }
  for (const store of stores) delete store['1/0']; // Missing start must not look like a good run.
  await Promise.all(clicks.map(callback => callback()));
  assert.equal(main.children.section.children.table.rows[1].cells[1].textContent, '无效');
})().catch(error => { console.error(error); process.exitCode = 1; });
"""
