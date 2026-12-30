import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const src = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['privateLinkActive', 'privateLinkTarget', 'privateLinkContext', 'openPrivateBackground',
  'chromiumPrivate', 'newPrivatePage', 'privateTabList', 'refreshPrivateTabs', 'clearPrivateSelection', 'privateLoaded'].map(name => {
  const start = src.indexOf('  private ' + name + '(');
  assert.notEqual(start, -1, name);
  return src.slice(start, src.indexOf('\n  }', start) + 4);
});
class PrivateTab {
  constructor(id) { this.id = id; }
  loadUrl(address) { this.loaded = address; }
}
class Dialog {
  constructor(options) { this.options = options; }
  open() {}
  close() {}
}
const Page = new Function('url', 'util', 'PhonePrivateTab', 'CustomDialogController',
  'PhoneSiteDialog', 'DialogAlignment', stripTypeScriptTypes('class Page {\n' + methods.join('\n') + '\n}') +
  '\nreturn Page;')({URL}, {generateRandomUUID: () => 'new-group'}, PrivateTab, Dialog, model => model, {Center:0});
const link = 'https://target.example/path#fragment';
const image = 'https://img.example/thumb.jpg';
function scene(options = {}) {
  const log = [];
  const first = {id:1, attached:true, url:'https://page.example/', controller:{getUrl:() => 'https://page.example/'}};
  const browser = Object.assign(new Page(), {
    privateMode:true, activeId:1, activePrivate:1, pageVisible:true, privatePages:new Map([[1,first]]),
    privateIds:[1], privateBackgroundIds:new Set(), nextPrivateId:2, arkWebInitialized:true,
    themeMode:() => '', nativeScene:() => '', closePrivatePasswordMenu() {}, host:value => new URL(value).hostname,
    copyAddressLink:value => log.push(['copy',value]), showSystemShare:value => log.push(['share',value]),
    showBackgroundTabToast:(grouped,priv) => log.push(['toast',grouped,priv])
  });
  const event = {param: {getLinkUrl:() => link, getSelectionText:() => '', isEditable:() => false,
    existsImageContents:() => false, getSourceUrl:() => image, ...options},
    result: {closeContextMenu:() => log.push('closed'), saveImage:() => log.push('save'), copyImage:() => log.push('image')}};
  const choose = action => {
    assert.equal(browser.privateLinkContext(1,event),true);
    browser.privateLinkAnswer(action);
  };
  return {browser, first, event, choose, log};
}

test('incognito background links create or reuse a group without selecting or touching the regular model', () => {
  const {browser, first, choose, log} = scene();
  choose('groupLink');
  assert.equal(first.group,'new-group');
  first.groupName = 'Name';
  choose('groupLink');
  choose('newLink');
  choose('groupLink');
  assert.equal(browser.activePrivate,1);
  assert.deepEqual(browser.privateIds,[1,2,3,5,4]);
  assert.equal(browser.privatePages.get(3).groupName,'Name');
  assert.deepEqual(browser.tabs.map(tab => tab.group),['new-group','new-group','new-group','new-group',undefined]);
  assert.equal(browser.privatePages.get(2).pending,link);
  browser.privateLoaded(2, 'about:blank');
  assert.equal(browser.privatePages.get(2).loaded,link);
  assert.equal(browser.privatePages.get(2).pending,'');
  assert.deepEqual(log.slice(0,2),[['toast',true,true],'closed']);
});

test('linked images open their href separately from the image and keep native image actions', () => {
  const {browser, choose, log} = scene({existsImageContents:() => true});
  choose('groupLink');
  choose('newImage');
  choose('copyLink');
  choose('shareLink');
  choose('copyImage');
  choose('saveImage');
  assert.equal(browser.privatePages.get(2).pending,link);
  assert.equal(browser.privatePages.get(3).pending,image);
  assert.equal(browser.privatePages.get(3).group,undefined);
  assert.deepEqual(log.slice(-6),[['copy',link],'closed',['share',link],'closed','image','save']);
});

test('unsupported or unfiltered URLs, editable targets and selections pass through to ArkWeb', () => {
  for (const value of ['',undefined,'data:,x','javascript:void(0)','file:///x','https://a:b@example.test/']) {
    const {browser,event} = scene({getLinkUrl:() => value, getUnfilteredLinkUrl:() => link});
    assert.equal(browser.privateLinkContext(1,event),false);
  }
  for (const options of [{isEditable:() => true}, {getSelectionText:() => 'selected'}]) {
    const {browser,event} = scene(options);
    assert.equal(browser.privateLinkContext(1,event),false);
  }
});

test('stale, hidden or canceled actions cannot launch links or share private content', () => {
  for (const invalidate of [b => b.privateLocked = true, b => b.pageVisible = false, b => b.activePrivate = 2,
    b => b.privateMode = false, b => b.privatePages.get(1).url = link, b => b.privatePages.clear(),
    b => b.privateLinkAnswer('hidden'), b => b.clearPrivateSelection()]) {
    const {browser,event,log} = scene();
    assert.ok(browser.privateLinkContext(1,event));
    const answer = browser.privateLinkAnswer;
    invalidate(browser);
    answer('groupLink');
    answer('shareLink');
    assert.equal(browser.privateLinkAnswer,undefined);
    assert.deepEqual(browser.privateIds,[1]);
    assert.ok(log.every(entry => entry === 'closed'));
  }
});
