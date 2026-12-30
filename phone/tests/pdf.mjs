// Run the real ArkTS lifecycle against a controlled PDFKit promise.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhonePdf.ets', import.meta.url), 'utf8');
const code = stripTypeScriptTypes(
    source.slice(source.indexOf('export function'), source.indexOf('@Component')) +
    'const pdfService = {ParseResult:{PARSE_SUCCESS:0, PARSE_ERROR_PASSWORD:1}};\n' +
    'class PhonePdfScroll { update() {} cancel() {} }\n' +
    'export class Viewer {\n' + source.slice(source.indexOf('  private mounted:'), source.indexOf('  @Builder')).replaceAll('@State ', '') + '}');
const { phonePdfPath, Viewer } = await import('data:text/javascript,' + encodeURIComponent(code));
const id = '8fac7156-5a1c-4a1a-9180-c847bdbbd2ac';
const path = '/temp/phone-pdf/' + id + '.pdf';

function create(loadDocument, source = id) {
  const view = Object.assign(new Viewer(), {
    source, releases: 0,
    controller: {loadDocument, releaseDocument() { ++view.releases; }},
    getUIContext: () => ({getHostContext: () => ({getApplicationContext: () => ({tempDir: '/temp'})})})
  });
  view.aboutToAppear();
  return view;
}

test('only native document IDs resolve inside the preview cache', () => {
  assert.equal(phonePdfPath('/temp', id), path);
  assert.equal(phonePdfPath('', id), '');
  for (const value of ['loading', 'error', '../' + id, id + '.pdf', id + '/..', 'https://example.test/test.pdf']) {
    assert.equal(phonePdfPath('/temp', value), '');
  }
});

test('a status bar tap returns only a visible, ready PDF to page zero', async () => {
  const view = create(() => 0);
  const targets = [];
  view.controller.goToPage = index => targets.push(index);
  view.backToTop = true;
  view.returnToTop();
  await view.load();
  view.returnToTop();
  view.backToTop = false;
  view.returnToTop();
  view.aboutToDisappear();
  view.backToTop = true;
  view.returnToTop();
  assert.deepEqual(targets, [0]);
});

test('wait until the response body completes and keep errors local to the viewer', async () => {
  let calls = 0;
  for (const source of ['loading', 'error']) {
    const view = create(() => ++calls, source);
    await view.load();
    assert.equal(view.phase, source);
  }
  assert.equal(calls, 0);
  for (const result of [() => 2, async () => { throw Error(); }]) {
    const view = create(result);
    await view.load();
    assert.equal(view.phase, 'error');
    view.aboutToDisappear();
    assert.equal(view.releases, 1);
  }
});

test('a pending parse cannot repaint a different tab or release the reader twice', async () => {
  const {promise, resolve} = Promise.withResolvers();
  let calls = 0;
  const view = create(() => { calls++; return promise; });
  const pending = view.load();
  await view.load();
  assert.equal(calls, 1);
  view.aboutToDisappear();
  assert.equal(view.releases, 0);
  resolve(0);
  await pending;
  assert.notEqual(view.phase, 'ready');
  assert.equal(view.releases, 1);
});

test('an encrypted document can be retried without retaining its password', async () => {
  const attempts = [];
  const view = create((file, secret) => { attempts.push([file, secret]); return secret === 'example' ? 0 : 1; });
  await view.load();
  assert.equal(view.phase, 'password');
  assert.equal(view.wrongPassword, false);
  view.password = 'wrong';
  await view.load();
  assert.equal(view.wrongPassword, true);
  view.password = 'example';
  await view.load();
  assert.equal(view.phase, 'ready');
  assert.equal(view.password, '');
  assert.deepEqual(attempts, [[path, ''], [path, 'wrong'], [path, 'example']]);
  view.aboutToDisappear();
  assert.equal(view.releases, 3);
});
