import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const code = stripTypeScriptTypes(
  'export ' + source.slice(source.indexOf('function pdfHintDays('), source.indexOf("PersistentStorage.persistProp('phonePdfHintDays'")) +
  'export class Menu {\n' + source.slice(source.indexOf('  private canDownloadPage()'), source.indexOf('  private openMenu()')) + '}');
const { Menu, pdfHintDays } = await import('data:text/javascript,' + encodeURIComponent(code));
const id = '04ba1d3d-0130-4676-b9fa-06dd719545a8';
function menu(values) {
  const calls = [];
  return Object.assign(new Menu(), {
    calls, pdfHintHistory: '', pdfDownloadedDay: 0, pdfHintDocument: '', pdfHighlight: '',
    pdfPreview: id, regularWebDocument: true, activeId: 7, tabCanReturnToTop: () => true,
    action: (...args) => calls.push(args)
  }, values);
}

test('mobile icon and wide menu dispatch the document ID and never save placeholder HTML', () => {
  assert.equal(source.match(/=> this.downloadPage\(\)/g).length, 2);
  const page = menu();
  page.downloadPage();
  assert.deepEqual(page.calls, [['savePdf', id]]);
  assert.ok(page.pdfDownloadedDay > 0);
  page.offerPdfHint(id);
  assert.equal(page.pdfHintDocument, '');
  const web = menu({pdfPreview: ''});
  web.downloadPage();
  assert.deepEqual(web.calls, [['save', '7']]);
  assert.equal(web.pdfDownloadedDay, 0);
  for (const flags of [{pdfPreview:'loading'}, {pdfPreview:'error'}, {privateMode:true}, {regularWebDocument:false}]) {
    const blocked = menu(flags);
    blocked.downloadPage();
    assert.deepEqual(blocked.calls, []);
  }
});

test('PDF education follows the Android 14/360-day limits and actual menu use', () => {
  assert.deepEqual(pdfHintDays('', 0, 500), [500]);
  assert.deepEqual(pdfHintDays('487', 0, 500), []);
  assert.deepEqual(pdfHintDays('486', 0, 500), [486, 500]);
  assert.deepEqual(pdfHintDays('141,200,300', 0, 500), []);
  assert.deepEqual(pdfHintDays('140,200,300', 0, 500), [200,300,500]);
  assert.deepEqual(pdfHintDays('', 141, 500), []);
  assert.deepEqual(pdfHintDays('', 140, 500), [500]);
});

test('only a visible and current regular document consumes a hint; it highlights just that download', () => {
  for (const flags of [{privateMode:true}, {sitePromptId:1}, {tabCanReturnToTop:()=>false}, {pdfPreview:'other'}]) {
    const blocked = menu(flags);
    blocked.offerPdfHint(id);
    assert.equal(blocked.pdfHintDocument, '');
  }
  const page = menu();
  page.offerPdfHint(id);
  assert.equal(page.pdfHintDocument, id);
  assert.equal(page.pdfHintHistory, '');
  page.pdfHintVisibility(true);
  assert.match(page.pdfHintHistory, /^\d+$/);
  assert.equal(page.highlightDownload(), true);
  page.pdfPreview = 'next';
  assert.equal(page.highlightDownload(), false);
  page.pdfHintVisibility(false);
  page.pdfHintHistory = '';
  page.offerPdfHint('next');
  assert.equal(page.pdfHintDocument, '');
});
