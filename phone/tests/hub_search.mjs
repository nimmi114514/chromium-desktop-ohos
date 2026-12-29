import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const src = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['readLayout', 'setHubSearch', 'navigateBack', 'focusPane', 'shownTabs', 'hubTabs'].map(name => {
  const start = src.indexOf('  private ' + name + '(');
  const end = src.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return src.slice(start, end + 4);
});
const code = stripTypeScriptTypes('new class {\n' + methods.join('\n') + '\n}');

function hub(width = 600) {
  const frames = [], events = [];
  const page = runInNewContext(code, {
    settingsPageSpring: {}, PhoneMotionFrame: class { constructor(fn) { this.run = fn; } },
    display: {getDefaultDisplaySync: () => ({width:800,height:900,densityPixels:1})},
    tabletDisplay: () => true
  });
  const focus = {clearFocus() { events.push('blur'); }, requestFocus(id) { events.push(id); }};
  const ui = {
    getFocusController: () => focus, animateTo: (_options, change) => change(),
    postFrameCallback: frame => frames.push(frame), px2vp: x => x
  };
  Object.assign(page, {
    windowWidth:width, largeScreen:true, tabSheet:true, hubSearchOpen:false, hubSearchFocused:false,
    hubSearchRun:0, hubPrivate:false, groupsPane:false, tabQuery:'', getUIContext:() => ui,
    lockCoversTabs:() => false, extraPage:() => false, resetControls() {}, syncBarColors() {}, clearSnackbars() {},
    hubActive:() => 1, expandTab:id => events.push(['expand',id]), resetTabMotion() {},
    hideVisibleKeyboard() { events.push('hide'); },
    regularTabs:[{id:1,title:'Public',url:'https://example.test/public'}],
    privateTabList:() => [{id:2,title:'Private',url:'https://example.test/private'}]
  });
  const resize = width => page.readLayout({getWindowProperties:() => ({windowRect:{width,height:900}})});
  const drain = () => frames.splice(0).forEach(frame => frame.run());
  return {page, events, drain, resize};
}

test('wide hub uses search, menu, close in order and Back leaves search before the hub', () => {
  const header = src.slice(src.indexOf('  tabGrid() {'),src.indexOf('  hubGroupList() {'));
  assert.match(header,/windowWidth >= 600[\s\S]*phoneHubSearchButton[\s\S]*phone_more[\s\S]*phoneHubCloseButton/);
  assert.match(header,/windowWidth < 600 \|\| this\.hubSearchOpen/);
  const {page, events, drain} = hub();
  page.setHubSearch(true);
  drain();
  assert.deepEqual(events, ['phoneHubSearchInput']);
  page.tabQuery = 'public';
  page.navigateBack();
  drain();
  assert.equal(page.tabSheet, true);
  assert.equal(page.hubSearchOpen, false);
  assert.equal(page.tabQuery, '');
  assert.deepEqual(events.slice(1), ['hide','blur','phoneHubSearchButton']);
  page.navigateBack();
  assert.equal(page.tabSheet, false);
  assert.deepEqual(events.at(-1),['expand',1]);
});

test('folding and split screen preserve text and do not focus a detached control', () => {
  const {page, events, drain, resize} = hub(599);
  page.setHubSearch(true);
  assert.equal(page.hubSearchOpen, false);
  resize(600);
  assert.equal(page.hubSearchOpen, false);
  page.setHubSearch(true);
  page.tabQuery = 'public';
  resize(599);
  drain();
  assert.deepEqual(events, []);
  assert.equal(page.hubSearchOpen, false);
  assert.equal(page.tabQuery, 'public');
  resize(800);
  assert.equal(page.hubSearchOpen, true);
  assert.equal(page.shownTabs()[0].id, 1);
  resize(412);
  page.tabQuery = '';
  page.hubSearchFocused = true;
  resize(600);
  assert.equal(page.hubSearchOpen, true);
});

test('switching panes clears the filter and cancels stale focus requests', () => {
  const {page, events, drain} = hub();
  page.setHubSearch(true);
  page.tabQuery = 'public';
  page.focusPane(true);
  drain();
  assert.deepEqual(events, ['blur']);
  assert.equal(page.hubSearchOpen, false);
  assert.equal(page.tabQuery, '');
  assert.equal(page.shownTabs()[0].id, 2);
  page.setHubSearch(true);
  page.tabQuery = 'private';
  page.focusPane(false, true);
  drain();
  assert.equal(page.tabQuery, '');
  assert.equal(page.hubSearchOpen, false);
  assert.equal(page.shownTabs()[0].id, 1);
  assert.deepEqual(events, ['blur','blur']);
});
