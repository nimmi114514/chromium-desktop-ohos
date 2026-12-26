// Exercise the actual ArkTS methods without a device or private browsing data.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['receivePaint', 'paintDecoded', 'paintPoint', 'finishPaint', 'clearPaint',
  'updateRestorePreview', 'updateNavigation'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const code = stripTypeScriptTypes(`
  const settingsPageSpring = {}, Curve = { Linear: {} };
  class PhoneMotionFrame { constructor(action) { this.onFrame = action; } }
  export class Browser {
    ${methods.join('\n')}
  }
`);
const { Browser } = await import('data:text/javascript,' + encodeURIComponent(code));
const capture = { paintKey:'key', paintJpeg:'AA==', paintOffset:1.5, paintAspect:1/6, paintViewport:2 };
const loaded = { startupContentReady:true, loadProgress:0.6, loading:true };

function setup(t) {
  t.mock.timers.enable({apis:['setTimeout']});
  const tab = { id:7, url:'https://example.test/path', previewKey:'key' };
  const sent = [], frames = [], xy = { xOffset:0, yOffset:600 };
  const ui = { animateTo:(_, action) => action(), postFrameCallback:frame => frames.push(frame) };
  const page = Object.assign(new Browser(), {
    activeId:tab.id, regularTabs:[tab], currentUrl:tab.url, isStart:() => false, pageVisible:true,
    windowWidth:400, paintZoom:1, paintVisible:false, paintRun:0, paintProgress:-1,
    getUIContext:() => ui, paintScroller:{ currentOffset:() => xy },
    send:(command, value) => sent.push([command, command === 'paintRelease' ? value : JSON.parse(value)])
  });
  page.updateNavigation({restorePreviewKey:'key', loadProgress:0.1, loading:true});
  return { page, sent, frames, xy };
}

test('rejects stale recordings, hidden content and invalid clip geometry', t => {
  const { page, sent } = setup(t);
  for (const change of [{paintKey:'other'}, {paintOffset:-2}, {paintOffset:5}, {paintAspect:NaN},
    {paintAspect:0}, {paintViewport:Infinity}, {paintJpeg:''}]) {
    page.receivePaint({...capture, ...change});
    assert.equal(page.paint, undefined);
    assert.deepEqual(sent.pop(), ['paintRelease', change.paintKey || 'key']);
  }
  for (const state of [{privateMode:true}, {signinStage:'web'}, {activeId:8}, {pageFullscreen:true},
    {pageVisible:false}, {showStartPage:true}, {restoringWebPage:false}, {tabSheet:true},
    {currentUrl:page.currentUrl + '/redirect'}]) {
    const other = Object.assign(new Browser(), page, state);
    other.receivePaint(capture);
    assert.equal(other.paint, undefined);
  }
});

test('first content before decode keeps real progress and ignores late decode', t => {
  const { page, sent, frames } = setup(t);
  page.receivePaint(capture);
  const frame = page.paint;
  assert.equal(frame.height, 2400);
  assert.equal(page.paintVisible, false);
  page.updateNavigation(loaded);
  page.paintDecoded(frame);
  assert.equal(page.paintVisible, false);
  assert.equal(page.loadProgress, 0.6);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.paintProgress, -1);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
  assert.deepEqual(frames, []);
});

test('zoomed link hit testing and scroll handoff use the same image coordinates', t => {
  const { page, sent, frames, xy } = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  t.mock.timers.tick(4600);
  assert.equal(page.paintVisible, true);
  page.paintTouch = true;
  page.paintZoom = 2;
  Object.assign(xy, {xOffset:100, yOffset:1600});
  assert.deepEqual(page.paintPoint(page.paint, 100, 200), {key:'key', x:0.25, y:2.25, scale:2});
  page.updateNavigation(loaded);
  assert.equal(page.restoringWebPage, true);
  page.paintTouch = false;
  page.paintScrolling = true;
  page.finishPaint();
  assert.equal(sent.length, 0);
  page.paintScrolling = false;
  page.finishPaint();
  page.finishPaint();
  assert.deepEqual(sent, [['paintScroll', {key:'key', x:0.125, y:2, scale:2}]]);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.paintVisible, false);
  assert.equal(page.paintProgress, 0);
  frames.shift().onFrame();
  assert.equal(page.paintProgress, 1);
  t.mock.timers.tick(200);
  assert.equal(page.paintProgress, -1);
  assert.equal(page.loading, true);
  assert.equal(page.loadProgress, 0.6);
});

test('unchanged preview never overrides browser restoration or the following tab', t => {
  const { page, sent, frames } = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  page.updateNavigation(loaded);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
  page.updateRestorePreview('next');
  frames.shift().onFrame();
  assert.equal(page.paintProgress, -1);
  assert.equal(page.restorePreviewKey, 'next');
  assert.equal(page.restoringWebPage, true);
});

test('a redirect releases the old recording during drag without scrolling the destination', t => {
  const { page, sent, xy } = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  page.paintTouch = true;
  xy.yOffset += 400;
  page.updateNavigation({restorePreviewKey:'', loading:true});
  page.finishPaint();
  assert.equal(page.paintVisible, false);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.paint, undefined);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
});

test('a stalled restoration eventually uncovers the real page and keeps load state', t => {
  const { page, sent } = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  t.mock.timers.tick(15001);
  assert.equal(page.paintVisible, false);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.loadProgress, 0.1);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
});

test('only a warm return forgets the capture and private tabs never capture', () => {
  const start = source.indexOf('  onPageShow():');
  const hide = source.indexOf('  onPageHide():');
  assert.match(source.slice(start, hide), /if \(this\.paintBackgrounded\) \{\s*this\.paintBackgrounded = false;\s*this\.send\('paintForget'\)/);
  assert.match(source.slice(hide), /if \(!this\.privateMode\) \{\s*this\.paintBackgrounded = true;\s*this\.send\('paintCapture'\)/);
});

test('decode failure releases once and preserves the original thumbnail deadline', t => {
  const { page, sent } = setup(t);
  page.receivePaint(capture);
  page.receivePaint(capture);
  assert.deepEqual(sent, []);
  t.mock.timers.tick(3500);
  page.clearPaint();
  assert.deepEqual(sent, [['paintRelease', 'key']]);
  assert.equal(page.restoringWebPage, true);
  assert.equal(page.paintProgress, -1);
  t.mock.timers.tick(500);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.loadProgress, 0.1);
});


test('a relayout at first paint preserves the last completed drag without a competing release', t => {
  const {page, xy, sent} = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  Object.assign(xy, {xOffset:-0.002, yOffset:920});
  page.settledPaintPoint = page.paintPoint(page.paint, 0, 0);
  xy.yOffset = 0;
  page.updateNavigation(loaded);
  assert.deepEqual(sent, [['paintScroll', {key:'key', x:0, y:2.3, scale:1}]]);
  assert.equal(page.settledPaintPoint, undefined);
});
