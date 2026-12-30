import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhonePdfRange.ets', import.meta.url), 'utf8');
const code = stripTypeScriptTypes(source.slice(source.indexOf('export interface'))
    .replaceAll('export ', '').replace('@Concurrent', ''));
const instantiate = new Function('pdfService', 'pdfViewManager', 'taskpool', 'fileIo',
    code + '\nreturn PhonePdfRange;');

function line(value, x = 0, y = 30) {
  const chars = [...value];
  return {type: 1, fillOpacity: 255, strokeOpacity: 0,
    charUnicodes: chars.map(c => c.codePointAt(0)),
    charRects: chars.map((_, i) => ({left: x + i * 10, right: x + (i + 1) * 10, top: y + 10, bottom: y}))};
}

function fixture(objects, {encrypted = false, size = 1000} = {}) {
  const calls = [];
  const pdfService = {
    ParseResult: {PARSE_SUCCESS: 0}, GraphicsObjectType: {OBJECT_TEXT: 1},
    PdfRect: class {},
    PdfDocument: class {
      isEncrypted() { return encrypted; }
      loadDocument() { calls.push('open'); return 0; }
      getPageCount() { return 120; }
      getPage(index) {
        calls.push(index);
        return {getWidth: () => 500, getHeight: () => 600,
          getGraphicsObjects: () => objects(index),
          release() { calls.push('release ' + index); }};
      }
      releaseDocument() { calls.push('close'); }
    }
  };
  const pdfViewManager = {PageRects: class {
    constructor(pageIndex, rectArray) { Object.assign(this, {pageIndex, rectArray}); }
  }};
  const taskpool = {execute: async (fn, ...args) => structuredClone(fn(...args))};
  return {calls, Range: instantiate(pdfService, pdfViewManager, taskpool, {statSync: () => ({size})})};
}

function rect(pageIndex, left, right, bottom = 30) {
  return {pageIndex, rectArray: [{left, right, top: bottom + 10, bottom}]};
}

test('hit coordinates disambiguate repeated words, handles span lines and adjacent pages', async () => {
  const {Range, calls} = fixture(index => index === 12 ?
    [line('AB AB'), line('中文', 0, 12)] : [line('Next')]);
  const selection = await Range.hit('sample', 12, {x: 35, y: 35}, 2);
  assert.equal(selection.word().text, 'AB');
  assert.deepEqual(calls, ['open', 11, 'release 11', 12, 'release 12', 13, 'release 13', 'close']);
  const moved = selection.move(false, 12, {x: 16, y: 15});
  assert.equal(moved.text, 'AB\n中文');
  assert.deepEqual(structuredClone(moved.rects), [
    {pageIndex: 12, rectArray: [...rect(12, 30, 50).rectArray, ...rect(12, 0, 20, 12).rectArray]}
  ]);
  assert.equal(selection.move(true, 12, {x: 0, y: 35}).text, 'AB AB\n中文');
  assert.equal(selection.move(false, 13, {x: 20, y: 37}).text, 'AB AB\n中文\nNe');
  assert.equal(selection.move(true, 13, {x: 30, y: 37}).text, 'e');
  assert.equal(selection.move(false, 15, {x: 30, y: 39}), undefined);
  assert.equal(selection.move(true, 12, {x: NaN, y: 30}), undefined);
  assert.equal(calls.length, 8);
});

test('skip hidden, clipped, non-text and formatting objects, preserve Unicode code points', async () => {
  const {Range} = fixture(() => [
    line('A'), {...line('X'), fillOpacity: 0}, {...line('X'), type: 3},
    {...line('X'), clipRect: {left: 50, right: 60, top: 40, bottom: 30}},
    line('X', -40), line('X', 0, 700), line('\u200b\u202e'), line('😀', 10)
  ]);
  const selection = await Range.hit('sample', 0, {x: 5, y: 35}, 2);
  assert.equal(selection.move(false, 0, {x: 20, y: 35}).text, 'A😀');
  assert.equal(selection.move(true, 0, {x: 10, y: 35}).text, '😀');
});

test('protected and oversized documents never open, errors release page and document', async () => {
  for (const options of [{encrypted: true}, {size: 33 * 1024 * 1024}]) {
    const {Range, calls} = fixture(() => [], options);
    assert.equal(await Range.hit('sample', 0, {x: 5, y: 35}, 2), undefined);
    assert.deepEqual(calls, []);
  }
  for (const objects of [() => { throw Error(); }, () => [line('A'.repeat(8193))]]) {
    const {Range, calls} = fixture(objects);
    assert.equal(await Range.hit('sample', 0, {x: 5, y: 35}, 2), undefined);
    assert.deepEqual(calls, ['open', 0, 'release 0', 'close']);
  }
});

test('hit accepts reversed Y and a short line keeps its own right margin', async () => {
  const middle = line('F', 0, 15);
  middle.charRects[0] = {left: 0, right: 10, top: 15, bottom: 25};
  const {Range, calls} = fixture(() => [line('ABCDE'), middle, line('GH', 0, 0)]);
  const selection = await Range.hit('sample', 119, {x: 3, y: 22}, 2);
  assert.equal(selection.selection().text, 'F');
  selection.move(true, 119, {x: 20, y: 35});
  assert.equal(selection.move(false, 119, {x: 50, y: 20}).text, 'CDE\nF');
  assert.deepEqual(calls, ['open', 118, 'release 118', 119, 'release 119', 'close']);
});

test('one-letter selection expands within a word and a taller letter never captures a horizontal drag', async () => {
  const row = line('Portable document');
  row.charRects[0].top += 3;
  row.charRects[9].top += 3;
  const {Range} = fixture(() => [row, line('end', 0, 10)]);
  const selected = await Range.hit('sample', 4, {x: 54, y: 36}, 2);
  assert.equal(selected.word().text, 'Portable');
  assert.equal(selected.move(false, 4, {x: 170, y: 42}).text, 'Portable document');
  assert.equal(selected.move(true, 4, {x: 30, y: 42}).text, 'table document');
  assert.equal(selected.move(false, 4, {x: 10, y: 14}).text, 'table document\ne');
});

test('long press uses only the touched glyph, skips whitespace and refuses a protected or absent page', async () => {
  const run = line('document test');
  for (const rect of run.charRects.slice(4)) { rect.left += 3; rect.right += 3; }
  const {Range} = fixture(() => [run, line('中文', 0, 10)]);
  const hit = (x, y) => Range.hit('sample', 1, {x, y}, 3);
  const range = await hit(35, 38);
  assert.equal(range.selection().text, 'u');
  assert.equal(range.word().text, 'document');
  assert.equal(range.move(false, 1, {x: 20, y: 35}).text, 'do');
  assert.equal((await hit(12, 17)).selection().text, '文');
  assert.equal(await hit(88, 35), undefined);
  assert.equal(await hit(100, 200), undefined);
  assert.equal(await Range.hit('sample', -1, {x: 1, y: 35}, 3), undefined);
  const locked = fixture(() => [run], {encrypted: true});
  assert.equal(await locked.Range.hit('sample', 1, {x: 1, y: 35}, 3), undefined);
  assert.deepEqual(locked.calls, []);
});

test('one continuous drag from S through F includes both glyphs and returns to the original word', async () => {
  const {Range, calls} = fixture(() => [line('Sample PDF')]);
  const range = await Range.hit('sample', 1, {x: 2, y: 35}, 2);
  assert.equal(range.word().text, 'Sample');
  const at = x => range.extend(1, {x, y: 35});
  assert.equal(at(35).text, 'Sample');
  assert.equal(at(71).text, 'Sample P');
  assert.equal(at(81).text, 'Sample PD');
  const all = at(91);
  assert.equal(all.text, 'Sample PDF');
  assert.deepEqual(structuredClone(all.rects), [rect(1, 0, 100)]);
  assert.equal(at(18).text, 'Sample');
  assert.equal(at(99).text, 'Sample PDF');
  assert.equal(range.extend(3, {x: 75, y: 35}), undefined);
  assert.equal(range.extend(1, {x: 75, y: Infinity}), undefined);
  assert.equal(range.selection().text, 'Sample PDF');
  assert.equal(range.move(true, 1, {x: 70, y: 35}).text, 'PDF');
  assert.equal(calls.length, 8);
});

test('initial drag can reverse across an anchor, inferred spaces, lines and pages', async () => {
  const {Range} = fixture(p => p === 1 ? [line('A'), line('Sample', 15), line('PDF', 80), line('中文', 0, 15)] :
      [line(p === 0 ? 'Previous' : 'Next')]);
  const range = await Range.hit('sample', 1, {x: 47, y: 35}, 2);
  assert.equal(range.word().text, 'Sample');
  assert.equal(range.extend(1, {x: 101, y: 37}).text, 'Sample PDF');
  assert.equal(range.extend(1, {x: 9, y: 37}).text, 'A Sample');
  assert.equal(range.extend(1, {x: 14, y: 18}).text, 'Sample PDF\n中文');
  assert.equal(range.extend(0, {x: 68, y: 35}).text, 'us\nA Sample');
  assert.equal(range.extend(2, {x: 12, y: 35}).text, 'Sample PDF\n中文\nNe');
  assert.equal(range.extend(1, {x: 19, y: 31}).text, 'Sample');
});
