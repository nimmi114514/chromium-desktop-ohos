import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const motion = read('PhoneMotion');
const methods = ['dragTiles', 'tileSceneMatches', 'liftTile', 'cancelTileTouch', 'trackTileMovement', 'tileTouch',
  'startTileDrag', 'dropTile', 'moveTab', 'swipeTile'].map(method => {
  const start = browser.indexOf('  private ' + method + '(');
  assert.notEqual(start, -1);
  return browser.slice(start, browser.indexOf('\n  }', start) + 4);
});
const start = motion.indexOf('export struct PhoneSwipeDismiss');
const swipe = motion.slice(start, motion.indexOf('\n  build()', start))
  .replace('export struct', 'class').replace(/@(?:State|Prop|BuilderParam) /g, '');
const code = stripTypeScriptTypes('[class Browser {\n' + methods.join('\n') + '\n}, ' + swipe + '}]');

function scene(tabs = [{id: 1}, {id: 2}]) {
  let nextTimer = 0;
  const timers = new Map(), events = [], animations = [];
  const [Browser, Swipe] = runInNewContext(code, {
    EmptyContent() {}, settingsPageSpring: {}, phoneHaptic() {},
    TouchType: {Down: 'down', Move: 'move', Up: 'up', Cancel: 'cancel'},
    setTimeout(fn, ms) { timers.set(++nextTimer, {fn, ms}); return nextTimer; },
    clearTimeout(id) { timers.delete(id); }
  });
  const getUIContext = () => ({animateTo(options, apply) { animations.push(options); apply(); }});
  const scroller = {getItemRect: () => ({width: 160})};
  const page = Object.assign(new Browser(), {
    getUIContext, heldTileId: -1, groupId: '', tabSheet: true, hubPrivate: false,
    hubTabs: () => tabs, shownTabs: () => tabs, hubScroller: scroller, groupTabsScroller: scroller,
    privateIds: tabs.map(t => t.id), privateTabList: () => tabs, refreshPrivateTabs() {},
    send: (cmd, value) => events.push([cmd, JSON.parse(value)]),
    openTileMenu: tab => events.push(['menu', tab.id]),
    tileDragPreview: tab => tab.id,
    hubCommand: cmd => events.push([cmd.command, ...cmd.ids])
  });
  const view = Object.assign(new Swipe(), {getUIContext, widthVp: 176, dismiss: () => events.push('close')});
  view.aboutToAppear();
  function touch(type, x = 0, tab = tabs[0]) {
    page.tileTouch(tab, {type, touches: [{windowX: x, windowY: 0}]});
  }
  function fire(maxDelay) {
    const [id, job] = timers.entries().next().value;
    assert.ok(job.ms <= maxDelay);
    timers.delete(id);
    job.fn();
  }
  return {page, view, events, touch, animations, fire, timers};
}

test('a long press lifts the card and opens the menu only on release', () => {
  const {page, touch, fire, events} = scene();
  touch('down');
  fire(400);
  assert.equal(page.heldTileId, 1);
  assert.deepEqual(events, []);
  touch('move', 12);
  touch('up');
  assert.equal(page.heldTileId, -1);
  assert.equal(page.tileBlockClick, 1);
  assert.deepEqual(events, [['menu', 1]]);
  touch('down');
  touch('up');
  assert.equal(page.tileBlockClick, -1);
});

test('pan, cancel, or dragging away and back never opens the menu', () => {
  const {page, touch, fire, events, timers} = scene();
  touch('down');
  touch('move', 18);
  assert.equal(timers.size, 0);
  touch('up');
  touch('down');
  fire(400);
  touch('cancel');
  touch('down');
  fire(400);
  page.startTileDrag(0);
  page.trackTileMovement(0, 21);
  touch('move', 0);
  touch('up');
  page.dropTile(0, 0, true);
  assert.deepEqual(events, []);
});

test('drop moves the intended tab once and respects pinned and profile boundaries', () => {
  const {page, touch, events} = scene([{id: 1}, {id: 2}, {id: 3, pinned: true}]);
  for (const dest of [2, 1, 1]) {
    touch('down');
    page.startTileDrag(0);
    if (events.length) { page.hubPrivate = true; }
    page.dropTile(0, dest, true);
    page.dropTile(0, dest, true);
  }
  assert.deepEqual(events, [['movePhoneTab', {from: 1, target: 2, inside: false}]]);
});

test('private group drag keeps its children together, then allows local reordering inside', () => {
  const tabs = [{id: 1, group: 'g'}, {id: 2, group: 'g'}, {id: 3}];
  const {page, touch, events} = scene(tabs);
  page.hubPrivate = true;
  page.shownTabs = () => [tabs[0], tabs[2]];
  touch('down');
  page.startTileDrag(0);
  page.dropTile(0, 1, true);
  assert.deepEqual(page.privateIds, [3, 1, 2]);
  page.groupId = 'g';
  touch('down');
  page.startTileDrag(0);
  page.dropTile(0, 1, true);
  assert.deepEqual(page.privateIds, [3, 2, 1]);
  assert.deepEqual(events, []);
});

test('swiping a group closes all members only from the grouped tile', () => {
  const tabs = [{id: 1, group: 'g'}, {id: 2, group: 'g'}];
  const {page, events} = scene(tabs);
  page.swipeTile(tabs[0], true, true);
  page.swipeTile(tabs[0], false, false);
  page.swipeTile(tabs[0], false, true);
  tabs[1].pinned = true;
  page.swipeTile(tabs[0], false, true);
  assert.deepEqual(events, [['close', 1], ['close', 1, 2]]);
});

test('the next card can fill the gap before spring settlement, only once', () => {
  for (const [dx, speed, delay] of [[144, 0, 200], [-193, -800, 0], [60, 1200, 110]]) {
    const {view, animations, events, fire} = scene();
    view.release(dx, speed);
    fire(delay);
    assert.deepEqual(events, ['close']);
    animations[0].onFinish();
    assert.deepEqual(events, ['close']);
    fire(900); // a vetoed card returns to its original position
    assert.equal(view.dragOffset, 0);
    assert.equal(view.closing, false);
  }
});

test('no closure for a short reversed flick, a disabled card or an unmounted tile', () => {
  const {view, animations, events, timers} = scene();
  view.release(50, -1200);
  view.enabledSwipe = false;
  view.release(155, 0);
  assert.equal(timers.size, 0);
  view.enabledSwipe = true;
  view.release(155, 0);
  view.aboutToDisappear();
  animations.at(-1).onFinish();
  assert.equal(timers.size, 0);
  assert.deepEqual(events, []);
});

test('a grid detached just as drag begins cancels both hold and reorder', () => {
  const {page, touch, fire, events} = scene();
  touch('down');
  fire(400);
  page.hubScroller.getItemRect = () => { throw Error('detached'); };
  page.startTileDrag(0);
  touch('up');
  page.dropTile(0, 1, true);
  assert.equal(page.heldTileId, -1);
  assert.deepEqual(events, []);
});

test('a stationary drag shows the context menu while held, and moving away dismisses it', () => {
  const {page,touch,fire}=scene();
  touch('down');
  fire(400);
  page.openTileMenu=tab=>{page.tileMenu=tab;};
  page.startTileDrag(0);
  fire(500);
  assert.equal(page.tileMenu.id,1);
  page.trackTileMovement(21,0);
  assert.equal(page.tileMenu,undefined);
  assert.equal(page.draggedTileId,1);
});
