// Exercise the actual ArkTS methods without a device or private browsing data.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['armPrivateStartupTimer', 'pausePrivateStartup', 'resumePrivateStartup', 'pauseStartupPaint', 'hideStartupPaint', 'resumeStartupPaint', 'makePaintTile', 'layoutPaint', 'paintTileFailed', 'updatePaintTiles', 'attachStartupPaint', 'receivePaint', 'paintDecoded', 'paintPoint', 'finishPaint', 'showWebProgress', 'clearPaint',
  'updateRestorePreview', 'updateNavigation'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const stageHook = source.slice(source.indexOf('  private onPaintStage ='), source.indexOf('  private pauseStartupPaint('));
const code = stripTypeScriptTypes(`
  export const previewMemory = { blocksCapture:() => false };
  const window = { WindowStageEventType: { PAUSED: 6, RESUMED: 5 } };
  const settingsPageSpring = {}, Curve = { EaseInOut: {} };
  class PhoneMotionFrame { constructor(action) { this.onFrame = action; } }
  export class Browser {
    ${stageHook}
    ${methods.join('\n')}
  }
`);
const { Browser, previewMemory } = await import('data:text/javascript,' + encodeURIComponent(code));
const capture = { paintKey:'key', paintJpeg:'AA==', paintRow:0, paintRows:800, paintColumns:400, paintAnchor:600, paintHeight:2400, paintViewport:2 };
const loaded = { startupContentReady:true, loadProgress:0.6, loading:true };

function setup(t) {
  t.mock.timers.enable({apis:['setTimeout']});
  const tab = { id:7, url:'https://example.test/path', previewKey:'key' };
  const shown = [], sent = [], frames = [], xy = { xOffset:0, yOffset:600 };
  const animations = [];
  const ui = { animateTo:(options, action) => {
    animations.push(options);
    action();
    if (options.onFinish) frames.push({onFrame:options.onFinish, duration:options.duration});
  } };
  const page = Object.assign(new Browser(), {
    activeId:tab.id, regularTabs:[tab], currentUrl:tab.url, isStart:() => false, pageVisible:true,
    windowWidth:400, paintFading:false, paintOpacity:1, completedPaintTab:-1, paintZoom:1, paintVisible:false, paintRun:0,
    getUIContext:() => ui, paintScroller:{ currentOffset:() => xy },
    send:(command, value) => command === 'paintShown' ? shown.push(value) : sent.push([command, command === 'paintRelease' ? value : JSON.parse(value)])
  });
  page.updateNavigation({restorePreviewKey:'key', loadProgress:0.1, loading:true});
  return { page, shown, sent, frames, xy, animations };
}

test('rejects stale recordings, hidden content and invalid clip geometry', t => {
  const { page, sent } = setup(t);
  for (const change of [{paintKey:'other'}, {paintAnchor:-2}, {paintAnchor:2000}, {paintHeight:NaN},
    {paintColumns:0}, {paintViewport:Infinity}, {paintJpeg:''}]) {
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
  assert.deepEqual(sent, [['paintRelease', 'key']]);
  assert.deepEqual(frames, []);
});

test('zoomed link hit testing and scroll handoff use the same image coordinates', t => {
  const { page, sent, frames, xy, animations } = setup(t);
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
  assert.equal(page.paintVisible, true);
  assert.equal(page.paintFading, true);
  assert.equal(page.paintZoom, 2);
  assert.equal(page.paintTiles.length, 1);
  assert.equal(frames.length, 1);
  assert.equal(frames[0].duration, 500);
  assert.equal(animations.length, 1);
  assert.equal(page.showWebProgress(), false);
  t.mock.timers.tick(500);
  assert.equal(page.showWebProgress(), false);
  frames.shift().onFrame();
  assert.equal(page.paintVisible, false);
  assert.equal(page.paintZoom, 1);
  assert.deepEqual(page.paintTiles, []);
  assert.equal(sent.length, 1);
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

test('a failed renderer drops the preview immediately, even during a zoom or pending handoff', t => {
  const {page, sent, frames} = setup(t);
  page.receivePaint(capture);
  const frame = page.paint;
  page.paintDecoded(frame);
  Object.assign(page, {paintTouch:true, paintZoom:2, requestedPaintRow:1});
  page.updateNavigation(loaded);
  assert.equal(page.paintReady, true);
  assert.equal(page.paintVisible, true);
  page.updateNavigation({restorePreviewKey:'', startupContentReady:false, previewReady:false,
    loading:false, loadProgress:-1});
  assert.equal(page.paintVisible, false);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.paintTouch, false);
  assert.equal(page.paintZoom, 1);
  assert.equal(page.requestedPaintRow, undefined);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
  page.receivePaint({...capture, paintRow:1});
  page.paintDecoded(frame);
  page.finishPaint();
  assert.deepEqual(page.paintTiles, []);
  assert.equal(page.paint, undefined);
  assert.deepEqual(frames, []);
  assert.ok(sent.every(([command]) => command === 'paintRelease'));
  page.updateNavigation({restorePreviewKey:'', loading:true, loadProgress:0.2});
  assert.equal(page.showWebProgress(), true);
});

test('a failed initial load clears the pending preview before its first tile arrives', t => {
  const {page, sent} = setup(t);
  page.updateNavigation({restorePreviewKey:'key', paintPending:true, loading:true, loadProgress:0.1});
  assert.equal(page.paintPending, true);
  page.updateNavigation({restorePreviewKey:'', startupContentReady:false, previewReady:false,
    loading:false, loadProgress:-1});
  page.receivePaint(capture);
  assert.equal(page.paintPending, false);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.paint, undefined);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
});

test('switching B to A and back rejects late B tiles without replaying or reloading either tab', t => {
  const {page, sent} = setup(t);
  const b = page.regularTabs[0];
  const a = {id:8, url:b.url, previewKey:'a'};
  page.regularTabs.push(a);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  page.activeId = a.id;
  page.updateNavigation({restorePreviewKey:'a', loading:true, loadProgress:0.1});
  assert.equal(page.paintVisible, false);
  assert.equal(page.restorePreviewKey, 'a');
  assert.deepEqual(sent, [['paintRelease', 'key']]);
  page.receivePaint(capture);
  assert.equal(page.restorePreviewKey, 'a');
  page.activeId = b.id;
  page.updateNavigation({...loaded, restorePreviewKey:''});
  page.receivePaint(capture);
  assert.equal(page.paintVisible, false);
  assert.equal(page.restoringWebPage, false);
  assert.ok(sent.every(([command, key]) => command === 'paintRelease' && key === 'key'));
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

function stagePage(t) {
  const { page, sent } = setup(t);
  Object.assign(page, { loading:false, restoringWebPage:false, send:action => sent.push(action) });
  return {page, sent};
}

test('recents starts capture before page hide and preserves the same recording', t => {
  const { page, sent } = stagePage(t);
  page.onPaintStage(5);
  page.onPaintStage(3);
  assert.deepEqual(sent, []);
  page.onPaintStage(6);
  assert.deepEqual(sent, ['paintCapture']);
  page.onPaintStage(6);
  page.hideStartupPaint();
  assert.deepEqual(sent, ['paintCapture']);
  page.onPaintStage(5);
  page.resumeStartupPaint();
  assert.deepEqual(sent, ['paintCapture', 'paintForget']);
  page.onPaintStage(6);
  assert.equal(sent.at(-1), 'paintCapture');
});

test('normal hide still captures when paused is absent or the document changed', t => {
  const {page, sent} = stagePage(t);
  page.hideStartupPaint();
  page.resumeStartupPaint();
  page.onPaintStage(6);
  page.regularTabs[0].previewKey = 'next';
  page.hideStartupPaint();
  assert.deepEqual(sent, ['paintCapture','paintForget','paintCapture','paintCapture']);
});

test('recents excludes private and incomplete pages and leaves a cold ticket alone', t => {
  const {page, sent} = stagePage(t);
  for (const state of [{privateMode:true}, {vaultRequest:'challenge'}, {awaitingRestore:true},
    {pageVisible:false}, {restoringWebPage:true}, {loading:true}, {activeId:8}, {signinStage:'web'}]) {
    const other = Object.assign(new Browser(), { regularTabs:page.regularTabs, currentUrl:page.currentUrl,
      activeId:7, pageVisible:true, send:page.send }, state);
    other.onPaintStage(6);
    if (state.privateMode || state.vaultRequest || state.awaitingRestore) other.hideStartupPaint();
    other.onPaintStage(5);
  }
  assert.deepEqual(sent, []);
  assert.match(source, /stage\.on\('windowStageEvent', this\.onPaintStage\)/);
  assert.match(source, /paintStage\?\.off\('windowStageEvent', this\.onPaintStage\)/);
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

test('a recording arriving before the model is attached only to the restored tab', t => {
  const { page, sent } = setup(t);
  page.awaitingRestore = true;
  page.receivePaint(capture);
  assert.equal(page.paint, undefined);
  assert.deepEqual(sent, []);
  page.awaitingRestore = false;
  page.attachStartupPaint();
  assert.equal(page.pendingStartupPaint, undefined);
  assert.equal(page.paint.key, capture.paintKey);
});

test('the selected document is rechecked after waiting for the model', t => {
  const { page, sent } = setup(t);
  page.awaitingRestore = true;
  page.receivePaint(capture);
  page.activeId = 8;
  page.awaitingRestore = false;
  page.attachStartupPaint();
  assert.equal(page.pendingStartupPaint, undefined);
  assert.equal(page.paint, undefined);
  assert.deepEqual(sent, [['paintRelease', 'key']]);
});

test('handoff suppresses later progress from the same load but allows a restarted counter', t => {
  const { page, frames } = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  page.updateNavigation(loaded);
  frames.shift().onFrame();
  t.mock.timers.tick(200);
  page.updateNavigation(loaded);
  assert.equal(page.completedPaintTab, page.activeId);
  assert.equal(page.loading, true);
  assert.equal(page.loadProgress, 0.6);
  page.updateNavigation({...loaded, loadProgress:0.7});
  assert.equal(page.completedPaintTab, page.activeId);
  assert.equal(page.showWebProgress(), false);
  page.updateNavigation({...loaded, loadProgress:0.1});
  assert.equal(page.completedPaintTab, -1);
  assert.equal(page.showWebProgress(), true);
});

test('the first viewport is independent, adjacent tiles are clipped and bounded', t => {
  const {page, sent, xy} = setup(t);
  page.receivePaint(capture);
  const frame = page.paint;
  assert.equal(page.paintTiles.length, 1);
  assert.equal(page.paintTiles[0].top, 1.5);
  assert.equal(page.paintTiles[0].height, 2);
  assert.deepEqual(sent, []);
  page.paintDecoded(frame);
  page.updatePaintTiles(frame);
  assert.deepEqual(sent.pop(), ['paintTile', {key:'key', row:1}]);
  page.receivePaint({...capture, paintRow:1});
  assert.deepEqual(sent.pop(), ['paintTile', {key:'key', row:-1}]);
  page.receivePaint({...capture, paintRow:-1});
  assert.equal(page.paintTiles[2].top, 0);
  assert.equal(page.paintTiles[2].height, 1.5);
  assert.deepEqual(sent, []);
  xy.yOffset = 1600;
  page.updatePaintTiles(frame);
  assert.deepEqual(sent.pop(), ['paintTile', {key:'key', row:2}]);
  page.receivePaint({...capture, paintRow:2});
  assert.deepEqual(page.paintTiles.map(tile => tile.row), [0, 1, 2]);
  assert.equal(page.paintTiles[2].height, 0.5);
  assert.deepEqual(sent, []);
});

test('a fling drops stale tiles and requests the new visible row before its neighbours', t => {
  const {page, sent, xy} = setup(t);
  page.receivePaint({...capture, paintHeight:50000});
  const frame = page.paint;
  page.paintDecoded(frame);
  page.updatePaintTiles(frame);
  xy.yOffset = 32600;
  page.updatePaintTiles(frame);
  assert.equal(sent.length, 1);
  page.receivePaint({...capture, paintRow:1});
  assert.deepEqual(sent.at(-1), ['paintTile', {key:'key', row:40}]);
  page.receivePaint({...capture, paintRow:40});
  assert.deepEqual(page.paintTiles.map(tile => tile.row), [40]);
  page.clearPaint();
  page.receivePaint({...capture, paintRow:41});
  assert.equal(page.paint, undefined);
  assert.equal(page.paintTiles.length, 0);
});

test('short recordings never request an out-of-document neighbour', t => {
  const {page, sent, xy} = setup(t);
  xy.yOffset = 0;
  page.receivePaint({...capture, paintHeight:380, paintAnchor:0});
  page.paintDecoded(page.paint);
  page.updatePaintTiles(page.paint);
  assert.equal(page.paintTiles[0].height, 0.95);
  assert.deepEqual(sent, []);
});

test('an early bitmap waits for a measured window and rechecks the selected page', t => {
  const { page, sent } = setup(t);
  page.windowWidth = 0;
  page.receivePaint(capture);
  page.attachStartupPaint();
  assert.equal(page.pendingStartupPaint, capture);
  assert.equal(page.paint, undefined);
  assert.deepEqual(sent, []);
  page.windowWidth = 400;
  page.attachStartupPaint();
  assert.equal(page.paint.key, capture.paintKey);
  assert.equal(page.pendingStartupPaint, undefined);
});

test('zero layout and toolbar height changes keep the player and use the actual clip', t => {
  const { page, sent } = setup(t);
  page.receivePaint(capture);
  const frame = page.paint;
  page.layoutPaint(frame, 0, 0);
  page.layoutPaint(frame, 400, 856);
  page.paintDecoded(frame);
  page.updatePaintTiles(frame);
  page.receivePaint({...capture, paintRow:1});
  assert.equal(page.paintVisible, true);
  assert.deepEqual(sent.at(-1), ['paintTile', {key:'key', row:2}]);
  page.layoutPaint(frame, 720, 856);
  assert.equal(page.paint, undefined);
  assert.deepEqual(sent.at(-1), ['paintRelease', 'key']);
});

test('failed adjacent bitmap does not evict the first frame or loop on retries', t => {
  const { page, sent, xy } = setup(t);
  page.receivePaint(capture);
  const frame = page.paint;
  page.paintDecoded(frame);
  page.updatePaintTiles(frame);
  page.receivePaint({...capture, paintRow:1, paintJpeg:''});
  page.receivePaint({...capture, paintRow:-1});
  page.paintTileFailed(frame, -1);
  page.updatePaintTiles(frame);
  assert.equal(page.paintVisible, true);
  assert.deepEqual(page.paintTiles.map(tile => tile.row), [0]);
  assert.equal(sent.length, 2);
  xy.yOffset += 20;
  page.updatePaintTiles(frame);
  assert.deepEqual(sent.at(-1), ['paintRelease', 'key']);
});

test('only a decoded interactive preview asks to wait for meaningful paint', t => {
  const { page, shown, frames } = setup(t);
  page.receivePaint(capture);
  assert.deepEqual(shown, []);
  page.paintDecoded({...page.paint, key:'stale'});
  assert.deepEqual(shown, []);
  page.paintDecoded(page.paint);
  page.paintDecoded(page.paint);
  assert.deepEqual(shown, ['key']);
  page.updateNavigation(loaded);
  frames.shift().onFrame();
  assert.equal(page.paintVisible, false);
});

test('a live page winning the race never sends the player acknowledgement', t => {
  const { page, shown } = setup(t);
  page.receivePaint(capture);
  const frame = page.paint;
  page.updateNavigation(loaded);
  page.paintDecoded(frame);
  assert.deepEqual(shown, []);
});

test('only the matching pending preview suppresses initial progress until fallback', t => {
  const { page } = setup(t);
  assert.equal(page.showWebProgress(), true);
  const pending = {restorePreviewKey:'key', paintPending:true, loadProgress:0.1, loading:true};
  page.regularState = {...pending};
  page.updateNavigation(pending);
  assert.equal(page.showWebProgress(), false);
  page.receivePaint({paintUnavailable:'other'});
  assert.equal(page.showWebProgress(), false);
  page.receivePaint({paintUnavailable:'key'});
  assert.equal(page.showWebProgress(), true);
  assert.equal(page.regularState.paintPending, false);
  page.updateNavigation(pending);
  page.receivePaint({...capture, paintJpeg:''});
  assert.equal(page.showWebProgress(), true);
});

test('pending, decoding and visible preview keep the same progress bar hidden', t => {
  const {page} = setup(t);
  page.updateNavigation({restorePreviewKey:'key', paintPending:true, loadProgress:0.1, loading:true});
  page.receivePaint(capture);
  assert.equal(page.showWebProgress(), false);
  page.paintDecoded(page.paint);
  assert.equal(page.showWebProgress(), false);
  page.clearPaint();
  assert.equal(page.showWebProgress(), true);
});

test('the handoff never starts a toolbar bar and the next navigation still shows progress', t => {
  const {page, frames, animations} = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  page.updateNavigation(loaded);
  for (let i = 0; i < 50; i++) {
    assert.equal(page.showWebProgress(), false);
    t.mock.timers.tick(10);
  }
  assert.equal(animations.length, 1);
  frames.shift().onFrame();
  for (const progress of [0.7, 0.9, 1]) {
    page.updateNavigation({...loaded, loadProgress:progress});
    assert.equal(page.showWebProgress(), false);
  }
  page.updateNavigation({...loaded, loading:false, loadProgress:-1});
  assert.equal(page.showWebProgress(), false);
  page.updateNavigation({...loaded, loadProgress:0.1});
  assert.equal(page.showWebProgress(), true);
});

test('leaving mid-restore hands the displayed key back before releasing the player', t => {
  const {page} = setup(t);
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  const commands = [];
  page.send = (action, value) => commands.push([action, value]);
  page.onPaintStage(6);
  page.hideStartupPaint();
  page.clearPaint();
  assert.deepEqual(commands, [['paintCapture', 'key'], ['paintRelease', 'key']]);
  page.resumeStartupPaint();
  assert.deepEqual(commands.at(-1), ['paintForget', undefined]);
});

test('only an acknowledged matching foreground restoration can renew playback', t => {
  const {page} = setup(t);
  page.receivePaint(capture);
  const commands = [];
  page.send = (action, value) => commands.push([action, value]);
  page.hideStartupPaint();
  assert.deepEqual(commands.pop(), ['paintCapture', '']);
  page.paintDecoded(page.paint);
  assert.deepEqual(commands.pop(), ['paintShown', 'key']);
  for (const change of [{activeId:9}, {currentUrl:page.currentUrl + '/next'}, {restorePreviewKey:'next'},
    {paintReady:true}, {paintFading:true}, {restoringWebPage:false}, {showStartPage:true},
    {tabSheet:true}, {pageFullscreen:true}, {signinStage:'web'}, {pdfPreview:true}]) {
    Object.assign(new Browser(), page, change).hideStartupPaint();
    assert.deepEqual(commands.pop(), ['paintCapture', '']);
  }
  for (const change of [{privateMode:true}, {vaultRequest:'pending'}, {awaitingRestore:true}]) {
    Object.assign(new Browser(), page, change).hideStartupPaint();
    assert.equal(commands.pop(), undefined);
  }
});

test('an active system warning suppresses new work but preserves the interrupted player', t => {
  const {page, sent} = stagePage(t);
  t.mock.method(previewMemory, 'blocksCapture', () => true);
  page.onPaintStage(6);
  page.hideStartupPaint();
  assert.deepEqual(sent, ['paintForget']);
  page.restoringWebPage = true;
  page.loading = true;
  page.receivePaint(capture);
  page.paintDecoded(page.paint);
  page.hideStartupPaint();
  assert.equal(sent.at(-1), 'paintCapture');
});

test('recents pauses private startup without locking the live window', t => {
  const {page,sent} = stagePage(t);
  Object.assign(page, {privateMode:true, privateLock:true, privateIds:[], privateWidget:42,
    clearPrivateSelection() {}, getUIContext:() => ({getFocusController:() => ({clearFocus() {}})}),
    sendPrivate:action => sent.push(action), dropPrivateWindow:() => sent.push('drop')});
  page.armPrivateStartupTimer();
  t.mock.timers.tick(14990);
  page.onPaintStage(3);
  assert.ok(!page.privateLocked);
  page.onPaintStage(6);
  assert.equal(page.privateSuspended,true);
  assert.ok(!page.privateLocked);
  t.mock.timers.tick(30000);
  page.onPaintStage(5);
  assert.equal(page.privateSuspended,false);
  assert.ok(!page.privateLocked);
  t.mock.timers.tick(14999);
  assert.deepEqual(sent,[]);
  page.privateState = {tabs:[{id:1}]};
  t.mock.timers.tick(1);
  assert.deepEqual(sent,[]);
});

test('private startup timeout remains effective after resuming', t => {
  const {page,sent} = stagePage(t);
  Object.assign(page, {privateMode:true,privateLock:false,privateWidget:42,
    sendPrivate:action => sent.push(action), dropPrivateWindow:() => sent.push('drop')});
  page.onPaintStage(6);
  assert.equal(page.privateSuspended,true);
  assert.ok(!page.privateLocked);
  page.onPaintStage(5);
  t.mock.timers.tick(15000);
  assert.deepEqual(sent,['closePrivate','drop']);
});

test('recents leaves the protected window live without taking over navigation', t => {
  const {page,sent} = stagePage(t);
  Object.assign(page,{privateMode:true,privateLock:false,privacyProtected:true,
    needsWindowPrivacy:() => true,
    backgroundPhoneWindow() { assert.fail('must not interrupt the system gesture'); }});
  page.onPaintStage(6);
  page.onPaintStage(6);
  t.mock.timers.tick(5000);
  assert.equal(page.privateSuspended,true);
  assert.equal(page.pageVisible,true);
  assert.deepEqual(sent,[]);
  page.onPaintStage(5);
  assert.equal(page.privateSuspended,false);
});
