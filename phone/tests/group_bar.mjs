import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneGroupBar.ets', import.meta.url), 'utf8');
const logic = source.slice(source.indexOf('function groupMembers'), source.indexOf('@Component'));
const methods = source.slice(source.indexOf('  aboutToAppear()'), source.indexOf('  @Builder'));
const code = stripTypeScriptTypes(`
  export ${logic}
  class PhoneMotionFrame { constructor(start) { this.start = start; } }
  const ScrollAlign = { CENTER: 'center' };
  export class Bar {
    ${methods}
  }
`);
const { groupMembers, Bar } = await import('data:text/javascript,' + encodeURIComponent(code));
const tabs = [
  {id: 1}, {id: 2, group:'first'}, {id: 3, group:'first'}, {id: 4, group:'first', archivedAt:1},
  {id: 5, group:'second'}, {id: 6}
];

test('the strip follows a single group, including a one-tab group, in model order', () => {
  for (const id of [-1, 1, 6]) assert.deepEqual(groupMembers(tabs,id), []);
  assert.deepEqual(groupMembers(tabs,3).map(tab => tab.id), [2,3]);
  assert.deepEqual(groupMembers(tabs,5).map(tab => tab.id), [5]);
});

test('selected site closes, other sites switch and old group buttons are ignored', () => {
  const actions = [];
  const bar = Object.assign(new Bar(), {tabs,activeId:3,onAction:(action,id) => actions.push([action,id])});
  for (const tab of tabs) bar.activate(tab);
  bar.activate({id:2,group:'old'});
  bar.activeId = 5;
  bar.activate(tabs[2]);
  assert.deepEqual(actions,[['select',2],['close',3]]);
});

test('the strip centers the final selection after layout, never snaps back for title changes', () => {
  const frames = [], scroll = [];
  const bar = Object.assign(new Bar(), {
    tabs, activeId:2, incognito:false,
    getUIContext:() => ({postFrameCallback(frame) { frames.push(frame); }}),
    scroller: {scrollToIndex(...args) { scroll.push(args); }}
  });
  bar.aboutToAppear();
  bar.activeId = 3;
  bar.centerActive();
  assert.equal(frames.length,1);
  frames.shift().start();
  bar.tabs = tabs.map(tab => ({...tab,title:'updated'}));
  bar.centerActive();
  frames.shift().start();
  bar.activeId = 5;
  bar.centerActive();
  frames.shift().start();
  bar.activeId = 2;
  bar.centerActive();
  bar.aboutToDisappear();
  frames.shift().start();
  assert.deepEqual(scroll,[[1,false,'center'],[0,false,'center']]);
});

test('the private strip never consults the regular favicon database', () => {
  assert.match(source,/if \(this\.incognito\) \{[^}]*phone_menu_incognito[^}]*\} else if \(this\.home\(tab\)\) \{[^}]*\} else \{\s+PhoneSiteIcon\(/);
  assert.match(source,/this\.onAction\('open', this\.activeId\)/);
  assert.match(source,/this\.onAction\('new', this\.activeId\)/);
});

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets',import.meta.url),'utf8');
const barLogic = browser.slice(browser.indexOf('  private pageGroup('), browser.indexOf('  private themeMode('));
const {Page} = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(
  'const PHONE_GROUP_BAR_HEIGHT = 48; export class Page {\n' + barLogic + '\n}')));

test('only grouped phone pages reserve bottom space and the strip yields to typing and fullscreen', () => {
  const p = Object.assign(new Page(), {tabs, activeId:1, stripHeight:() => 0});
  assert.equal(p.groupBarHeight(),0);
  p.activeId = 2;
  assert.equal(p.groupBarHeight(),48);
  for (const flag of ['editing','finding','pageFullscreen','toolbarSwipePreview','signinStage','keyboardHeight']) {
    p[flag] = true;
    assert.equal(p.groupBarHeight(),0);
    p[flag] = false;
  }
  p.stripHeight = () => 44;
  assert.equal(p.groupBarHeight(),0);
});

test('group shortcuts use the visible model, open the group and return to the page', () => {
  for (const priv of [false,true]) {
    const log = [];
    const p = Object.assign(new Page(), {tabs,activeId:2,privateMode:priv,stripHeight:() => 0,
      commitGroupName() {}, lockCoversTabs:() => false, action:(a,id)=>log.push([a,id]),
      pageCommand:(a,data)=>log.push([a,JSON.parse(data).group]), closeStripTab:id=>log.push(['close',id])});
    p.groupBarAction('select',5);
    p.groupBarAction('close',3);
    p.groupBarAction('select',3);
    p.groupBarAction('close',2);
    p.groupBarAction('new',2);
    p.groupBarAction('open',2);
    assert.equal(p.groupId,'first');
    assert.equal(p.hubPrivate,priv);
    assert.ok(p.tabSheet && p.groupFromPage);
    p.groupBarAction('new',2);
    p.groupId = '';
    p.groupChanged();
    assert.ok(!p.tabSheet && !p.groupFromPage);
    assert.deepEqual(log,[['select','3'],['close',2],['newInGroup','first']]);
  }
});

test('a delayed image preview stays below every link action', async () => {
  const src = readFileSync(new URL('../ets/PhoneSiteDialog.ets', import.meta.url),'utf8');
  const start = src.indexOf('  private pageActions(');
  const body = src.slice(start, src.indexOf('\n  }', start) + 4);
  const {Dialog} = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(
    "const PHONE_IMAGE_PREVIEW_COMMAND = 'preview'; const phoneImageContext = (url,source) => !!source; export class Dialog {\n" + body + '\n}')));
  const keys = ['newLink','groupLink','privateLink','copy','save','shareLink','newImage','saveImage'];
  const d = Object.assign(new Dialog(),{model:{actions:keys.map(key=>({key}))}});
  assert.deepEqual(d.pageActions().map(a=>a.key),keys);
  d.previewSource = 'pixels';
  assert.deepEqual(d.pageActions().map(a=>a.key),[...keys.slice(0,7),'preview','saveImage']);
  d.model.actions = [{key:'newImage'}];
  assert.deepEqual(d.pageActions().map(a=>a.key),['newImage','preview']);
});
