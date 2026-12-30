import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';

const source = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const { PhoneBrowserControls } = await import('data:text/javascript,' +
  encodeURIComponent(stripTypeScriptTypes(source('PhoneBrowserControls'))));

function gesture(top = 56, bottom = 0) {
  const c = new PhoneBrowserControls();
  c.begin(top, bottom);
  return c;
}

// Examples follow BrowserControlsOffsetManagerSnapAnimationTest. Deliberately
// vary time independently of displacement, including multiple samples per tick.
test('slow gesture uses the full 30 vp threshold, fast gestures need less travel', () => {
  const c = gesture();
  assert.equal(c.update(200, 800, 15, 0, false), false);
  assert.equal(c.update(215, 800, 14, 160, false), false);
  assert.equal(c.update(229, 800, 1, 200, false), true);
  assert.equal(c.hidden, true);
  assert.equal(c.durationMs, 200);
  const f = gesture();
  assert.equal(f.update(200, 800, 5, 0, false), false);
  assert.equal(f.update(205, 800, 5, 4, false), true);
  assert.equal(f.durationMs, 89);
});

test('a fast reversal uses its own snap duration for top and bottom controls', () => {
  for (const [top, bottom] of [[56, 0], [0, 56], [56, 76]]) {
    const c = gesture(top, bottom);
    c.update(500, 2000, 60, 0, false);
    assert.ok(c.update(560, 2000, 60, 12, false));
    assert.equal(c.durationMs, 78);
    c.end(620, 2000);
    c.finish();
    c.begin(top, bottom);
    c.update(620, 2000, -28, 90, false);
    assert.ok(c.update(592, 2000, -28, 110, false));
    assert.equal(c.durationMs, 87);
    assert.equal(c.hidden, false);
  }
});

test('ArkWeb samples the settings spring within the snap interval and lands exactly', () => {
  const curve = source('PhoneMotion').match(/export const toolbarSpring = curves.customCurve\(([\s\S]*?\n})\);/);
  const sample = runInNewContext(stripTypeScriptTypes('(' + curve[1] + ')'));
  assert.equal(sample(0), 0);
  assert.equal(sample(1), 1);
  let v = 0, x = 0;
  for (let i = 0; i < 500000; ++i) {
    if (i % 5000 === 0) { assert.ok(Math.abs(sample(i / 500000) - x) < 0.00001); }
    v += (342 * (1 - x) - 37 * v) * 1e-6;
    x += v * 1e-6;
  }
});

test('coalesced ticks count once, expired velocity samples do not reset distance', () => {
  const c = gesture();
  c.update(300, 800, 20, 0, false);
  assert.equal(c.update(320, 800, 20, 0, false), false);
  assert.equal(c.update(340, 800, 2, 201, false), false);
  assert.equal(c.end(342, 800), true);
});

test('release and fling use the minimum gap, excluding both exact boundaries', () => {
  for (const [top, bottom, y, max, expected] of [[56,0,84,500,false], [56,0,85,500,true],
      [96,0,144,500,false], [0,56,416,500,false], [0,56,415,500,true],
      [56,48,84,155,false], [56,48,85,158,true], [0,104,84,240,false]]) {
    const c = gesture(top, bottom);
    c.update(y - 32, max, 16, 0, false);
    assert.equal(c.update(y - 16, max, 16, 190, false), false);
    assert.equal(c.end(y, max), expected);
  }
  const fling = gesture();
  fling.update(85, 800, 20, 0, false);
  assert.equal(fling.update(105, 800, 20, 190, true), true);
});

test('direction reversal resets velocity only, and a reversed release cancels hiding', () => {
  const c = gesture();
  c.update(20, 800, 50, 0, false);
  c.update(70, 800, 50, 25, false);
  c.update(120, 800, -2, 27, false);
  assert.equal(c.end(118, 800), false);
  assert.equal(c.hidden, false);
});

test('one hide per drag, repeat show, and a second hide permitted during fling', () => {
  const c = gesture();
  c.update(300, 900, 15, 0, false);
  assert.equal(c.update(315, 900, 15, 15, false), true);
  c.finish();
  c.update(274, 900, -15, 30, false);
  assert.equal(c.update(259, 900, -15, 45, false), false);
  assert.equal(c.update(244, 900, -30, 60, false), true);
  c.finish();
  c.update(270, 900, 30, 75, false);
  assert.equal(c.update(300, 900, 30, 90, false), false);
  assert.equal(c.update(330, 900, 10, 107, true), true);
});

test('returning to the always-shown region during a hide springs back on completion', () => {
  const c = gesture();
  c.update(220, 700, 24, 0, false);
  c.update(244, 700, 24, 16, false);
  assert.ok(c.hidden);
  c.update(268, 700, -240, 32, false);
  c.end(28, 700);
  assert.equal(c.finish(), true);
  assert.equal(c.hidden, false);
  assert.equal(c.finish(), false);
});

test('a cancelled touch or a new document cannot resume an old gesture', () => {
  const c = gesture();
  c.update(200, 800, 10, 0, false);
  c.cancel();
  assert.equal(c.update(210, 800, 40, 18, false), false);
  assert.equal(c.end(250, 800), false);
  c.begin(0, 56);
  c.update(0, 800, 50, 35, false);
  c.end(50, 800);
  assert.equal(c.hidden, true);
  c.reset();
  assert.equal(c.animating, false);
  assert.equal(c.hidden, false);
  assert.equal(c.finish(), false);
});

const browser = source('PhoneBrowser');
const methods = ['controlsMessageVisible','messageControlsChanged','topControlsHeight','bottomControlsHeight','bottomControlsTranslation',
  'visibleTop','visibleBottom','regularScroll','beginControls','modalSitePrompt','controlsAllowed','controlsLockChanged',
  'applyControlsFrame','syncToolbarInset','animateControls','resetControls','revealControls','cancelPrivateScroll',
  'privateScrolled','privateScrollTouch','waitForPrivateScrollEnd','activeControlsChanged','tabCanReturnToTop','showNextSiteDialog'];
const code = methods.map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  assert.ok(start >= 0, name);
  return browser.slice(start, browser.indexOf('\n  }', start) + 4);
}).join('\n');
const spring = {};
function scene(overrides = {}) {
  const sent = [], finishes = [], timers = [];
  const Page = runInNewContext(stripTypeScriptTypes('(class Page {\n' + code + '\n})'), {
    toolbarSpring:spring, TouchType:{Down:0,Move:1,Up:2,Cancel:3},
    clearTimeout: i => { if (i >= 0) timers[i] = null; },
    setTimeout: f => timers.push(f) - 1
  });
  const page = Object.assign(new Page(), {
    controls:new PhoneBrowserControls(), controlsRun:0, controlsUnlock:0, activeId:17,
    visibleBar:56, controlsTarget:56, widget:9, bottomInset:20, topInset:35, windowHeight:820,
    stripHeight:()=>0, groupBarHeight:()=>0, pageVisible:true, stripMenuId:-1, lockCoversTabs:()=>false,
    nativeScene:()=>'', toolbarAtBottom:()=>false, dismissToolbarPopup(){},
    send(action, value) { sent.push([action, value]); },
    getUIContext: () => ({animateTo: (options, change) => {
      assert.equal(options.curve, spring);
      assert.equal(options.duration, page.controls.durationMs);
      finishes.push(options.onFinish);
      change();
    }}), ...overrides
  });
  const scroll = (phase, ratio, tab=17) =>
    page.regularScroll({scrollPhase:phase, scrollTab:tab, scrollRatio:ratio});
  const hide = (tab=17) => {
    scroll('begin', undefined, tab);
    scroll('ratio', 0.5, tab);
    scroll('ratio', 0, tab);
    scroll('end', undefined, tab);
  };
  return {page,scroll,hide,sent,finishes,timers};
}

test('cc moves the toolbar, strip, group and gesture backing together without resizing during a drag', () => {
  for (const [strip, group, bottom] of [
    [0,0,false],[0,0,true],[40,0,false],[0,48,true],[0,48,false]]) {
    const {page,scroll,sent,finishes} = scene({stripHeight:()=>strip,groupBarHeight:()=>group,toolbarAtBottom:()=>bottom});
    const total = group + (bottom ? 56 : 0) + (bottom || group ? 20 : 0);
    const top = bottom ? 0 : 56 + strip;
    scroll('begin');
    scroll('ratio', 0.5);
    assert.equal(page.visibleTop(), top / 2);
    assert.equal(page.bottomControlsTranslation(), total / 2);
    assert.equal(page.visibleBottom(), total / 2);
    assert.equal(page.controls.animating, true);
    page.applyControlsFrame(0); // stale ArkWeb layout callback after switching mode
    assert.equal(page.visibleBar, 28);
    scroll('ratio', 0);
    assert.equal(page.visibleBottom(), 0);
    assert.equal(page.bottomControlsTranslation(), total);
    page.syncToolbarInset();
    assert.deepEqual(sent, []);
    scroll('end');
    const sizes = [top, total, 0];
    assert.deepEqual(sent, [['toolbarInset', [0,0,...sizes].join(',')]]);
    scroll('begin');
    scroll('ratio', 0.125);
    scroll('end');
    for (const ratio of [0.2,0.4,0.6,0.8,0.99]) {
      scroll('ratio', ratio);
      page.syncToolbarInset();
      assert.equal(page.visibleBar, ratio * 56);
    }
    assert.equal(sent.length,1);
    scroll('ratio', 1);
    assert.deepEqual(sent[1], ['toolbarInset',[top,total,...sizes].join(',')]);
    assert.equal(sent.length,2);
    assert.equal(finishes.length,0);
  }
});

test('floating text actions preserve hidden controls while other dialogs and keyboard still pin them', () => {
  for (const bottom of [false, true]) {
    const {page, hide, scroll, sent} = scene({toolbarAtBottom:()=>bottom, privateMode:false});
    hide();
    assert.equal(page.visibleBar, 0);
    const initial = sent.length;
    let id = 0;
    Object.defineProperty(page, 'sitePromptId', {
      get() { return id; }, set(value) { id = value; page.controlsLockChanged(); }
    });
    page.siteDialogQueue = [{id:42, tab:17, kind:'textSelection'}];
    page.showNextSiteDialog();
    assert.equal(page.tabCanReturnToTop(), false);
    assert.equal(page.controlsAllowed(), true);
    assert.equal(page.visibleBar, 0);
    assert.equal(sent.length, initial);
    scroll('begin');
    scroll('ratio', .5);
    assert.equal(page.visibleBar, 28);
    scroll('ratio', 0);
    scroll('end');
    page.sitePromptId = 43;
    assert.equal(page.visibleBar, 56);
    assert.equal(page.controlsAllowed(), false);
    page.sitePromptId = 42;
    hide();
    page.keyboardHeight = 350;
    page.controlsLockChanged();
    assert.equal(page.visibleBar, 56);
    assert.equal(page.controlsAllowed(), false);
  }
});

test('covered tabs, internal pages, editing and large tablets reassert the native shown lock', () => {
  for (const flags of [{finding:true},{pageActionMessage:'download'},{desktopWindow:true},{keyboardHeight:400},{controlsPinned:true},{sitePromptId:11},
      {showStartPage:true},{nativeScene:()=>'history'},{tabCanReturnToTop:()=>false},
      {controlsUnlock:Date.now()+3000},{restoringWebPage:true},{webRefreshing:true},
      {pdfPreview:'document'},{stripHeight:()=>40,largeTablet:true}]) {
    const {page,hide,sent,finishes} = scene(flags);
    page.syncToolbarInset();
    hide();
    assert.equal(finishes.length, 0);
    assert.equal(page.visibleBar, 56);
    assert.equal(sent.length, 2);
    assert.deepEqual(sent[0],sent[1]);
  }
});

test('stale, invalid and interrupted cc frames cannot hide a locked or different tab', () => {
  const {page,hide,scroll,sent} = scene();
  hide(21);
  assert.equal(sent.length,0);
  scroll('begin');
  for (const ratio of [NaN, Infinity, -1, 1.1, undefined]) scroll('ratio',ratio);
  assert.equal(page.visibleBar,56);
  scroll('ratio',0.4);
  assert.equal(page.visibleBar,56*0.4);
  scroll('lock');
  scroll('ratio',0);
  assert.equal(page.visibleBar,56);
  assert.equal(page.controls.hidden,false);
  assert.equal(page.controls.animating,false);
  assert.deepEqual(sent,[['toolbarInset','56,0,56,0,0']]);
  scroll('begin');
  scroll('ratio',0.25);
  page.menuOpen=true;
  page.controlsLockChanged();
  page.menuOpen=false;
  scroll('ratio',0);
  assert.equal(page.visibleBar,56);
  assert.deepEqual(sent[1],sent[0]);
  page.activeControlsChanged();
  hide();
  assert.equal(page.visibleBar,56);
  assert.equal(sent.length,4);
});

test('a new lock during a snap restores the controls even before the endpoint', () => {
  const {page,scroll,sent} = scene();
  scroll('begin');
  scroll('ratio',0.75);
  scroll('cancel');
  assert.deepEqual(sent,[]);
  page.finding=true;
  scroll('ratio',0.25);
  assert.equal(page.visibleBar,56);
  assert.deepEqual(sent,[['toolbarInset','56,0,56,0,0']]);
});

test('ArkWeb requires a moving touch in the active tab and keeps all offsets private', () => {
  const scrolls = [];
  const controller = {getPageOffset:()=>({y:-200}),getPageHeight:()=>1800, scrollBy:(_x,y)=>scrolls.push(y)};
  const {page, timers, finishes, sent} = scene({privateMode:true,activePrivate:17,privatePages:new Map([[17,{controller,controlsLocked:false}]])});
  const touch = (type,n=1) => page.privateScrollTouch(17,{type,touches:Array(n)});
  page.privateScrolled(17, 240);
  touch(0);
  touch(1,2);
  page.privateScrolled(17, 300);
  assert.equal(finishes.length,0);
  touch(0);
  touch(1);
  page.privateScrolled(19, 1800);
  page.privateScrolled(17, 260);
  touch(2,0);
  timers.at(-1)();
  assert.equal(page.controlsTarget,0);
  page.applyControlsFrame(26);
  finishes.shift()();
  assert.deepEqual(scrolls,[-30,-26]);
  assert.deepEqual(sent,[]);
});

test('a visible endpoint accepts reverse motion before scroll end without a redundant resize', () => {
  const {page,scroll,sent,finishes} = scene();
  page.syncToolbarInset();
  scroll('begin');
  scroll('ratio',0);
  assert.equal(page.controls.animating,false);
  scroll('ratio',0.5);
  assert.equal(page.visibleBar,28);
  scroll('ratio',1);
  scroll('cancel');
  assert.equal(page.visibleBar,56);
  assert.deepEqual(sent, [['toolbarInset','56,0,56,0,0']]);
  assert.equal(finishes.length,0);
});

test('ArkWeb still accepts a reverse gesture before the old spring finish callback', () => {
  const {page,finishes} = scene({privateMode:true,activePrivate:17,
    privatePages:new Map([[17,{controlsLocked:false}]])});
  page.beginControls();
  page.controls.update(200,800,30,0,false);
  assert.ok(page.controls.update(230,800,30,16,false));
  page.animateControls();
  page.applyControlsFrame(0);
  assert.equal(page.controls.animating,false);
  page.beginControls();
  page.controls.update(300,800,-16,32,false);
  assert.ok(page.controls.update(284,800,-16,48,false));
  page.animateControls();
  assert.equal(page.controlsTarget,56);
  page.applyControlsFrame(30);
  finishes.shift()();
  assert.equal(page.visibleBar,30);
  finishes.shift()();
  assert.equal(page.visibleBar,56);
});

test('ArkWeb status bar scroll reveals controls without reading from another private tab', () => {
  const {page,finishes} = scene({privateMode:true,activePrivate:17,
    privatePages:new Map([[17,{controlsLocked:false}]])});
  page.controls.hidden=true;
  page.controlsTarget=page.visibleBar=0;
  page.privateScrolled(9,0);
  page.privateScrolled(17,20);
  assert.equal(finishes.length,0);
  page.privateScrolled(17,0);
  finishes.shift()();
  assert.equal(page.visibleBar,56);
});

test('a second drag beginning during a hide keeps the Android scroll baseline', () => {
  const c = gesture();
  c.update(300,1000,40,0,false);
  c.end(340,1000);
  c.begin(56,0);
  c.finish();
  c.update(284,1000,-10,100,false);
  assert.equal(c.update(274,1000,-10,115,false), false);
  assert.equal(c.update(264,1000,-60,129,false), true);
});

test('a 28 vp gesture inset leaves no strip under a collapsed group or bottom toolbar', () => {
  for (const [bottom,group] of [[false,48],[true,0],[true,48]]) {
    const {page,hide,sent,finishes} = scene({bottomInset:28,toolbarAtBottom:()=>bottom,groupBarHeight:()=>group});
    const full = (bottom ? 56 : 0) + group + 28;
    assert.equal(page.visibleBottom(),full);
    hide();
    assert.equal(page.visibleBottom(),0);
    assert.equal(sent.at(-1)[1], [0,0,bottom?0:56,full,0].join(','));
    page.revealControls();
    assert.equal(finishes.length,0);
    assert.equal(page.visibleBottom(),full);
    assert.equal(page.bottomControlsTranslation(),0);
  }
});
