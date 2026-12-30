// Exercise the viewer callbacks with PDFKit, the timer and the local pasteboard controlled.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhonePdf.ets', import.meta.url), 'utf8');
const code = stripTypeScriptTypes(
    source.slice(source.indexOf('export function'), source.indexOf('@Component')).replaceAll('export ', '') +
    'class PhonePdfScroll { update() {} cancel() {} }\n' +
    'class Viewer {\n' + source.slice(source.indexOf('  private mounted:'), source.indexOf('  @Builder'))
        .replaceAll('@State ', '') + '}');
const instantiate = new Function('pdfService', 'pasteboard', 'setTimeout', 'clearTimeout',
    code + '\nreturn {Viewer, phonePdfPageNumber};');
const id = '8fac7156-5a1c-4a1a-9180-c847bdbbd2ac';
function viewer({pages = 5, encrypted = false, load = () => 0, address = ''} = {}) {
  const record = {ready: [], pages: [], copies: [], timers: new Map()};
  const pdfService = {
    ParseResult: {PARSE_SUCCESS: 0, PARSE_ERROR_PASSWORD: 1},
    PdfDocument: class {
      isEncrypted() {
        if (encrypted === 'error') throw Error();
        return encrypted;
      }
    }
  };
  const pasteboard = {
    MIMETYPE_TEXT_PLAIN: 'text/plain', ShareOption: {LOCALDEVICE: 'local'},
    createData: (type, text) => ({getProperty: () => ({}), setProperty({shareOption}) {
      this.data = {type, text, shareOption};
    }}),
    getSystemPasteboard: () => ({setData: value => record.copies.push(value.data)})
  };
  const {Viewer} = instantiate(pdfService, pasteboard,
      (fn, ms) => { record.timers.set(fn, ms); return fn; }, fn => record.timers.delete(fn));
  const controller = {
    loadDocument: load, releaseDocument() {}, getPageCount: () => pages,
    registerTextSelectedListener(fn) { this.select = text => fn({text}); },
    registerPageChangedListener(fn) { this.page = fn; },
    registerScrollListener(fn) { this.scroll = offsetY => fn({offsetY}); },
    goToPage(index) { record.pages.push(index); this.page(index); }
  };
  const view = Object.assign(new Viewer(), {
    source: id, address, controller, onReady: source => record.ready.push(source),
    getUIContext: () => ({getHostContext: () => ({getApplicationContext: () => ({tempDir: '/temp'})})})
  });
  view.aboutToAppear();
  return {view, controller, record};
}

test('Android PDF fragment parsing ignores query strings and invalid or overflowing page values', () => {
  const {phonePdfPageNumber: parse} = instantiate();
  assert.equal(parse('https://example.test/a.pdf#nameddest=chapter1&page=5&zoom=100'), 5);
  assert.equal(parse('#page=%20%31%30%20&page=2'), 10);
  for (const value of ['?page=2', '#Page=3', '#page=+0', '#page=-1', '#page=2.5', '#page=1e3',
                       '#page=2147483648', '#page=%', '#page=bad&page=3', '#page&page=4']) {
    assert.equal(parse(value), 0, value);
  }
});

test('a page target applies only after unlock, clamps to the document, then follows fragment changes', async () => {
  const {view, record, controller} = viewer({load: (_, password) => password ? 0 : 1, address: '#page=7'});
  await view.load();
  assert.deepEqual(record.ready, []);
  assert.deepEqual(record.pages, []);
  view.password = 'sample';
  await view.load();
  view.address = '#page=1';
  view.followPage();
  controller.select('protected');
  assert.equal(view.selection, '');
  view.aboutToDisappear();
  view.followPage();
  assert.deepEqual(record.pages, [4, 0]);
  assert.deepEqual(record.ready, [id]);
});

test('multi-page indicators follow progress, hide after scrolling and stop on detach', async () => {
  const {view, controller, record} = viewer();
  await view.load();
  controller.page(3);
  controller.page(5);
  controller.scroll(0.75);
  assert.equal(view.pageIndex, 3);
  assert.equal(view.scrollFraction, 0.75);
  assert.equal(view.indicatorVisible, true);
  assert.deepEqual([...record.timers.values()], [1300]);
  [...record.timers.keys()][0]();
  assert.equal(view.indicatorVisible, false);
  controller.scroll(1.2);
  assert.equal(view.scrollFraction, 1);
  assert.equal(view.indicatorVisible, true);
  view.aboutToDisappear();
  controller.page(4);
  controller.scroll(0);
  assert.equal(view.pageIndex, 3);
  assert.equal(record.timers.size, 0);
  const single = viewer({pages: 1});
  await single.view.load();
  single.controller.scroll(0.5);
  assert.equal(single.view.indicatorVisible, false);
});

test('native-only selection never adds an overlay and loses copy on scroll, deselection or detach', async () => {
  const {view, controller, record} = viewer();
  await view.load();
  controller.select('old');
  assert.equal(view.selectionVisible, false);
  assert.equal(view.startHandle, undefined);
  assert.equal(view.endHandle, undefined);
  controller.scroll(0.3);
  await view.copySelection();
  controller.select('preview');
  controller.select('');
  await view.copySelection();
  controller.select('selected');
  assert.deepEqual(record.copies, []);
  await view.copySelection();
  await view.copySelection();
  controller.select('stale');
  view.aboutToDisappear();
  controller.select('late callback');
  await view.copySelection();
  assert.equal(view.selection, '');
  assert.deepEqual(record.copies, [{type: 'text/plain', text: 'selected', shareOption: 'local'}]);
});

test('a restricted document or a failed encryption check never exports the selected text', async () => {
  for (const encrypted of [true, 'error']) {
    const {view, controller, record} = viewer({encrypted});
    await view.load();
    controller.select('protected');
    assert.equal(view.selection, '');
    await view.copySelection();
    assert.deepEqual(record.copies, []);
  }
});

test('native PDF menu ignores dismissed selections and only shares or searches on explicit action', async () => {
  const {view, controller, record} = viewer();
  const actions = [];
  view.onAction = (...args) => actions.push(args);
  await view.load();
  controller.select('first');
  const initial = view.menuRevision;
  assert.equal(view.menuModel().selectedText, 'first');
  view.menuAction(initial, 'more');
  assert.equal(view.expanded, true);
  view.menuAction(initial, 'search');
  assert.deepEqual(actions, []);
  view.menuAction(view.menuRevision, 'share');
  assert.equal(view.selection, '');
  controller.select('second');
  view.menuAction(view.menuRevision, 'search');
  controller.select('third');
  view.visibilityChanged();
  view.menuAction(view.menuRevision, 'share');
  assert.deepEqual(actions, [[id, 'share', 'first'], [id, 'search', 'second']]);
  assert.deepEqual(record.copies, []);
});

test('double tap uses the fit scale, preserves the touch point and cancels on detach', async () => {
  const frames = [];
  let ms = 0;
  const run = new Function('PhoneMotionFrame', 'toolbarSpring', 'Date',
      code + '\nreturn Viewer;')(class {constructor(fn) {this.run = fn;}},
      {interpolate: t => t}, {now: () => ms});
  const page = {viewWidth: 1200, pdfWidth: 1200, viewHeight: 2400, pdfHeight: 12000, offsetX: 0, offsetY: 0.3};
  const ui = {vp2px: v => 3*v, postFrameCallback: cb => frames.push(cb)};
  let zoom = 1.5;
  const pdf = {getPageZoom: () => zoom, getMinZoom: () => 0.1, getMaxZoom: () => 10,
    setPageZoom(value) { zoom = value; },
    setViewOffset(offsetX, offsetY) {
      Object.assign(page, {offsetX, offsetY, pdfWidth: 800 * zoom, pdfHeight: 8000 * zoom});
    }};
  const view = Object.assign(new run(), {controller: pdf, scroll: {metrics: page, cancel() {}},
    fitZoom: zoom, phase: 'ready', mounted: true, getUIContext: () => ui});
  const tap = () => view.doubleTap(100, 200);
  const frame = () => { ms += 200; frames.shift().run(); };
  tap(); frame();
  assert.equal(zoom, 3);
  assert.equal(page.offsetX, .25);
  assert.ok(Math.abs(page.offsetY - ((.3 * 9600 + 600) * 2 - 600) / 21600) < 1e-6);
  tap(); frame();
  assert.equal(zoom, 1.5);
  assert.equal(page.offsetX, 0);
  assert.ok(Math.abs(page.offsetY - .3) < 1e-6);
  for (const pinched of [1, 2.4, 5]) {
    zoom = pinched;
    pdf.setViewOffset(0, .4);
    tap(); frame();
    assert.equal(zoom, 1.5);
  }
  tap();
  view.aboutToDisappear();
  frame();
  assert.equal(zoom, 1.5);
});

function interactive() {
  const timers = new Map();
  let top = 405, scale = 1;
  let resolve;
  const Viewer = new Function('selectionMenuPlacement', 'TouchType', 'deviceInfo', 'setTimeout', 'clearTimeout',
      'PhonePdfRange', 'pdfService', code + '\nreturn Viewer;')(() => ({center: 84}), {Down: 0, Move: 1, Up: 2, Cancel: 3},
      {sdkApiVersion: 26}, (fn, ms) => { timers.set(ms, fn); return ms; }, id => timers.delete(id),
      {hit: () => new Promise(done => { resolve = done; })}, {PdfPoint: class {}});
  const paints = [];
  const controller = {
    setHighlightRects: (rects, color) => paints.push({rects, color}),
    getPageIndexFromViewPoint: () => 2,
    viewPointToPDFPoint: (_, pt) => pt,
    pdfRectToViewRect: (page, rect) => {
      assert.equal(page, 2);
      return {left: rect.left * scale, right: rect.right * scale,
        top: top + rect.offset, bottom: top + rect.offset + 60 * scale};
    }
  };
  const view = Object.assign(new Viewer(), {mounted: true, phase: 'ready', path: 'test.pdf', canCopy: true,
    controller, getUIContext: () => ({px2vp: px => px / 3, vp2px: n => n * 3}), viewWidth: 420, viewHeight: 800});
  function result(text, right) {
    return {text, rects: [{pageIndex: 2, rectArray: [{left: 270, right, offset: 0}]}]};
  }
  const range = {
    word: () => result('Sample', 510),
    extend: (page, point) => {
      assert.equal(page, 2);
      assert.deepEqual(point, {x: 630, y: 435});
      return result('Sample PDF', 654);
    }
  };
  function touch(type, x, y = 145) {
    view.documentTouch({type, touches: x === undefined ? [] : [{x, y}]});
  }
  function fire(ms) {
    const fn = timers.get(ms);
    timers.delete(ms);
    fn();
  }
  return {view, range, touch, fire, paints, parsed: () => resolve(range),
    move(y, factor = 1) { top = y; scale = factor; view.selectionMoved(); }};
}

test('press S and keep the same finger down through F, scroll away, return, zoom and tap to clear', () => {
  const {view, range, touch, fire, move, paints} = interactive();
  touch(0, 95);
  view.candidate = range;
  view.holdSelection();
  fire(190);
  assert.equal(view.selection, 'Sample');
  assert.equal(view.dragging, true);
  touch(1, 210);
  assert.equal(view.selection, 'Sample PDF');
  assert.equal(view.endHandle.x, 218);
  assert.equal(view.dragLines[0].right, 218);
  assert.equal(paints.length, 0);
  touch(2);
  assert.equal(view.dragging, false);
  assert.deepEqual(view.dragLines, []);
  assert.equal(paints.length, 1);
  touch(0, 310, 505);
  touch(1, 310, 605);
  move(705);
  touch(2);
  assert.equal(view.selection, 'Sample PDF');
  assert.equal(view.menuHidden, true);
  assert.equal(paints.length, 1);
  assert.equal(paints.at(-1).color, 0x94001980);
  assert.equal(paints.at(-1).rects[0].rectArray[0].right, 654);
  assert.equal(view.startHandle.top, 135);
  fire(110);
  assert.equal(view.startHandle.top, 235);
  assert.equal(view.menuHidden, false);
  move(-200);
  fire(110);
  assert.equal(view.startHandle, undefined);
  assert.equal(view.endHandle, undefined);
  assert.equal(view.selectionVisible, false);
  assert.equal(view.selection, 'Sample PDF');
  move(660, 1.5);
  fire(110);
  assert.equal(view.startHandle.x, 135);
  assert.equal(view.endHandle.x, 327);
  assert.equal(view.selectionVisible, true);
  // Scrolling must not repaint the selection from a lagging screen rect.
  assert.equal(paints.length, 1);
  touch(0, 70, 610);
  assert.equal(view.selection, 'Sample PDF');
  touch(2);
  assert.deepEqual(paints.at(-1).rects, []);
  assert.equal(view.selection, '');
  assert.equal(view.selectionVisible, false);
});

test('moving a handle previews each line without clearing and repainting the page on every move', () => {
  const {view, range, paints} = interactive();
  view.candidate = range;
  view.startSelection();
  view.finishDrag();
  assert.equal(paints.length, 1);
  range.move = (first, page, point) => {
    assert.equal(first, false);
    return {text: 'Sample PDF\nwords', rects: [{pageIndex: page, rectArray: [
      {left: 270, right: 654, offset: 0}, {left: 270, right: point.x, offset: 90}]}]};
  };
  view.beginHandleDrag(false, {offsetX: 0, offsetY: 30});
  for (let offsetX = 0; offsetX < 100; ++offsetX) {
    view.dragHandle(false, {offsetX, offsetY: 30});
    assert.equal(view.dragLines.length, 2);
    assert.equal(view.dragLines[1].right, 170 + offsetX);
    assert.equal(view.endHandle.x, 170 + offsetX);
  }
  assert.equal(paints.length, 2);
  assert.deepEqual(paints[1].rects, []);
  view.finishDrag();
  view.finishDrag();
  assert.deepEqual(view.dragLines, []);
  assert.equal(paints.length, 3);
  assert.equal(paints[2].rects[0].rectArray[1].right, 807);
  view.beginHandleDrag(false, {offsetX: 0, offsetY: 0});
  view.clearSelection();
  view.finishDrag();
  assert.deepEqual(view.dragLines, []);
  assert.deepEqual(paints.at(-1).rects, []);
});

test('a pinch during a long press hands the range back to the page only once', () => {
  const {view, range, paints, move, fire} = interactive();
  view.candidate = range;
  view.startSelection();
  assert.equal(view.dragLines.length, 1);
  move(600, 1.3);
  assert.equal(view.dragLines.length, 0);
  assert.equal(view.dragging, false);
  assert.equal(view.extending, false);
  assert.equal(view.menuHidden, true);
  move(630, 1.5);
  view.finishDrag();
  fire(110);
  assert.equal(view.menuHidden, false);
  assert.equal(view.endHandle.x, 255);
  assert.equal(paints.length, 1);
});

test('PDF margins exclude the document and scrollbar, and disappear at fit or higher zoom', () => {
  const {view} = interactive();
  const metrics = {viewWidth: 1200, viewHeight: 2400, pdfWidth: 750, pdfHeight: 3000};
  view.updateMargins(metrics);
  assert.deepEqual(view.margins, [
    {left: 0, top: 0, right: 75, bottom: 800}, {left: 325, top: 0, right: 400, bottom: 800}
  ]);
  view.updateMargins({...metrics, pdfHeight: 1800});
  assert.deepEqual(view.margins.slice(2), [
    {left: 75, top: 0, right: 325, bottom: 100}, {left: 75, top: 700, right: 325, bottom: 800}
  ]);
  view.updateMargins({...metrics, pdfWidth: 1200});
  assert.deepEqual(view.margins, []);
  view.updateMargins({...metrics, pdfWidth: 1800});
  assert.deepEqual(view.margins, []);
});

test('dark PDF dividers follow individual page edges, leave the scrollbar free and hide during motion', () => {
  const {view, fire} = interactive();
  const edges = [-480, 300, 1350, 3200];
  let zoom = 1.5;
  const metrics = {viewWidth: 1200, viewHeight: 2400, pdfWidth: 1200, pdfHeight: 6200};
  Object.assign(view, {pageCount: edges.length, dark: true, scroll: {metrics, cancel() {}}});
  Object.assign(view.controller, {
    getPageZoom: () => zoom,
    getPageIndexFromViewPoint: ({y}) => edges.findIndex(edge => y < edge),
    pdfPointToViewPoint: (page, point) => {
      assert.deepEqual([point.x, point.y], [0, 0]);
      return {x: 0, y: edges[page]};
    }
  });
  view.queuePageGaps();
  fire(80);
  assert.deepEqual(view.pageGaps, [
    {left: 0, right: 400, top: 100, bottom: 105}, {left: 0, right: 400, top: 450, bottom: 455}
  ]);
  view.queuePageGaps();
  assert.deepEqual(view.pageGaps, []);
  zoom = 3;
  edges.splice(0, 4, -3100, -1050, 1050, 4750);
  fire(80);
  assert.deepEqual(view.pageGaps, [{left: 0, right: 400, top: 350, bottom: 360}]);
  view.controller.pdfPointToViewPoint = () => ({x: 0, y: 735});
  view.queuePageGaps();
  fire(80);
  assert.deepEqual(view.pageGaps, []);
  view.dark = false;
  view.queuePageGaps();
  assert.deepEqual(view.pageGaps, []);
});

test('a slow glyph task can finish after the hold threshold, but never after release', async () => {
  for (const released of [false, true]) {
    const {view, touch, fire, parsed} = interactive();
    touch(0, 95);
    fire(110);
    assert.equal(view.resolving, true);
    view.holdSelection();
    fire(190);
    if (released) touch(2);
    parsed();
    await Promise.resolve();
    assert.equal(view.selection, released ? '' : 'Sample');
    assert.equal(view.selectionVisible, !released);
  }
});

test('only real endpoints are shown when a multi-line selection is partly offscreen', () => {
  const {view, range, move, fire} = interactive();
  view.range = range;
  view.applySelection({text: 'two lines', rects: [{pageIndex: 2, rectArray: [
    {left: 100, right: 300, offset: 0}, {left: 70, right: 260, offset: 90}]}]});
  move(-70);
  fire(110);
  assert.equal(view.selectionVisible, true);
  assert.equal(view.startHandle, undefined);
  assert.ok(view.endHandle);
  move(2350);
  fire(110);
  assert.equal(view.selectionVisible, true);
  assert.ok(view.startHandle);
  assert.equal(view.endHandle, undefined);
});

test('a newer touch, a pinch or a tab change invalidates pending long press work', async () => {
  const timers = new Map();
  let resolve;
  const Viewer = new Function('TouchType', 'deviceInfo', 'setTimeout', 'clearTimeout', 'PhonePdfRange',
      code + '\nreturn Viewer;')({Down: 0, Move: 1, Up: 2}, {sdkApiVersion: 26},
          fn => { timers.set(1, fn); return 1; }, k => timers.delete(k),
          {hit: () => new Promise(done => resolve = done)});
  const view = Object.assign(new Viewer(), {mounted: true, phase: 'ready', canCopy: true, path: '/tmp/synthetic',
    getUIContext: () => ({vp2px: n => n}), controller: {getPageIndexFromViewPoint: () => 0,
    viewPointToPDFPoint: (_, point) => point}});
  const touch = (type, ...positions) => view.trackPress({type, touches: positions.map(x => ({x, y: 80}))});
  touch(0, 22);
  touch(1, 25);
  assert.equal(timers.size, 1);
  touch(1, 68);
  assert.equal(timers.size, 0);
  for (const interrupt of [() => touch(0, 3, 50), () => touch(2), () => view.visibilityChanged(),
                           () => view.aboutToDisappear()]) {
    touch(0, 22);
    timers.get(1)();
    interrupt();
    resolve({});
    await Promise.resolve();
    assert.equal(view.candidate, undefined);
  }
});

test('gesture reservation does not show a selection before the hold finishes', () => {
  const {view, record} = viewer();
  let selected = 0;
  view.startSelection = () => { ++selected; };
  view.holdSelection();
  assert.equal(record.timers.size, 0);
  view.candidate = {};
  view.holdSelection();
  const [cancelled] = record.timers.keys();
  assert.equal(record.timers.get(cancelled), 190);
  assert.equal(selected, 0);
  view.cancelPress();
  cancelled();
  assert.equal(selected, 0);
  view.candidate = {};
  view.holdSelection();
  [...record.timers.keys()].at(-1)();
  assert.equal(selected, 1);
});
