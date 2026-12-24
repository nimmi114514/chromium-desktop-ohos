import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const shared = source('PhoneClipboard').replace(/^import .*;$/gm, '').replace(/^export /gm, '');
function methods(file,names) {
  const content = source(file);
  return names.map(name => {
    const start = content.search(new RegExp('^  private (?:async )?' + name + '(?: = |\\()', 'm'));
    assert.ok(start >= 0,name);
    return content.slice(start, content.indexOf('\n  }',start) + 4);
  }).join('\n');
}
const script = stripTypeScriptTypes(shared + '\nclass Box {\n' + methods('PhoneOmnibox',
  ['refreshClipboard','clipboardEligible','useClipboard']) + '\n}\nclass Browser {\n' +
  methods('PhoneBrowser',['clipboardPageActive','clipboardBlocked','answerSiteDialog','enableClipboard','useClipboard']) +
  '\n}\n;({Box,Browser,canPaste,detectClipboard,readClipboard,classifyClipboard})');

const link = 'https://example.test/doc?q=123';
const read = 'ohos.permission.READ_PASTEBOARD';
const temporary = 'ohos.permission.SECURE_PASTE';

function scenario() {
  const selected = [], notices = [], actions = [], replies = [], grants = new Set();
  const manager = {
    requests:0, isFocused:()=>true,
    checkAccessTokenSync: (id,p) => grants.has(p) ? 0 : -1,
    async requestPermissionsFromUser(ctx,p) {
      assert.deepEqual([...p],[read]);
      this.requests++;
      return {authResults:[0]};
    }
  };
  const now = 500000;
  const board = {
    count:1, text:link, types:['text/plain'], reads:0, age:1, probes:0,
    getChangeCount() { return this.count; },
    async getMimeTypes() { this.probes++; return this.types; },
    async detectPatterns() { return this.text.includes('https:') ? [0] : []; },
    async getData() {
      this.reads++;
      return {
        getPrimaryText: () => this.text,
        getPrimaryUri: () => this.uri
      };
    },
    on(type,fn) { this.listener = fn; },
    off(type,fn) { assert.equal(fn,this.listener); this.listener = undefined; }
  };
  const api = runInNewContext(script, {
    $r:key=>key, domainSuffixes:' cn com net org uk ',
    abilityAccessCtrl:{createAtManager:()=>manager,GrantStatus:{PERMISSION_GRANTED:0}},
    url:{URL:{parseURL:s=>new URL(s)}},
    window:{getLastWindow:async()=>manager},
    systemDateTime:{getUptime:()=>now+board.age,TimeType:{STARTUP:0}},
    pasteboard:{getSystemPasteboard:()=>board,Pattern:{URL:0,HTTP_URL:3},MIMETYPE_TEXT_PLAIN:'text/plain',MIMETYPE_TEXT_URI:'text/uri'},
    clearTimeout(){}, setTimeout(fn,ms){ if (ms === 50) fn(); else board.expire = fn; return 1; }
  });
  const ctx = {applicationInfo:{accessTokenId:1}};
  const common = {getUIContext:()=>({getHostContext:()=>ctx})};
  const box = Object.assign(new api.Box(),common,{
    clipboardEpoch:0, clipboardTab:4, mounted:true, query:'', privateMode:false,
    selectClipboard:item=>selected.push(item),notice:text=>notices.push(text)
  });
  const browser = Object.assign(new api.Browser(),common,{
    editing:true, pageVisible:true, activeId:4, selectedEngineId:'search',sitePromptId:5,
    canSearchHome:()=>true,showNotice:text=>notices.push(text),
    action:(command,value)=>actions.push([command,value]),
    finishSiteDialog:(id,decision)=>replies.push([id,decision])
  });
  return {api,manager,board,box,selected,notices,browser,replies,actions,grants,ctx};
}

test('empty focus detects a link without requesting permission or reading its contents', async () => {
  const {box,board,manager,selected,browser,actions} = scenario();
  await box.refreshClipboard();
  assert.equal(box.clipboard.link,true);
  assert.equal(box.clipboard.text,'');
  assert.equal(board.reads,0);
  assert.equal(manager.requests,0);
  await box.useClipboard(true);
  assert.equal(box.clipboard.text,link);
  assert.equal(manager.requests,1);
  assert.equal(selected.length,0);
  await box.useClipboard(true);
  assert.equal(box.clipboard.text,'');
  assert.equal(board.reads,1);
  await box.useClipboard(false);
  browser.useClipboard(selected[0]);
  assert.deepEqual(actions,[['open',link]]);
});

test('copied text is submitted to the selected engine only on tap', async () => {
  const {board,box,selected,browser,actions,grants,manager} = scenario();
  grants.add(read);
  board.text = ' 示例 查询 ';
  await box.refreshClipboard();
  assert.equal(box.clipboard.link,false);
  await box.useClipboard(false);
  assert.equal(manager.requests,0);
  browser.useClipboard(selected[0]);
  assert.equal(actions.length,1);
  assert.equal(actions[0][0],'homeVoice');
  assert.deepEqual(JSON.parse(actions[0][1]),{tab:4,provider:'search',query:'示例 查询'});
});

test('URLs in prose open only the first matching address without submitting the rest', async () => {
  const {board,box,selected,browser,actions} = scenario();
  board.text = 'see ' + link + '，或者 https://example.org';
  await box.refreshClipboard();
  assert.equal(board.reads, 0);
  await box.useClipboard(false);
  assert.equal(selected.length,1);
  assert.equal(selected[0].text,link);
  browser.useClipboard(selected[0]);
  assert.deepEqual(actions,[['open',link]]);
});

test('a bare URL missed by metadata needs a second tap, and stays unmodified on the clipboard', async () => {
  const {board,box,selected,browser,actions} = scenario();
  const mixed = 'qwer一二三四www.bing.com五六七八tyui';
  board.text = mixed;
  await box.refreshClipboard();
  assert.equal(box.clipboard.link,false);
  assert.equal(board.reads,0);
  await box.useClipboard(false);
  assert.equal(selected.length,0);
  assert.equal(box.clipboard.link,true);
  assert.equal(box.clipboard.text,'www.bing.com');
  await box.useClipboard(false);
  browser.useClipboard(selected[0]);
  assert.deepEqual(actions,[['open','https://www.bing.com']]);
  assert.equal(board.text,mixed);
});

test('URL metadata can be a false positive, preview the actual action before search', async () => {
  const {board,box,selected} = scenario();
  board.text = '普通文字';
  board.detectPatterns = async () => [3];
  await box.refreshClipboard();
  assert.equal(box.clipboard.link,true);
  await box.useClipboard(false);
  assert.equal(selected.length,0);
  assert.equal(box.clipboard.link,false);
  assert.equal(box.clipboard.text,board.text);
});

test('mixed link boundaries preserve paths, ports and queries, ignoring email and file names', () => {
  const {api} = scenario();
  for (const [input, want] of [
    ['打开（www.bing.com），接着 example.org','www.bing.com'],
    ['file.txt example.co.uk/a(b)?id=1#here','example.co.uk/a(b)?id=1#here'],
    ['链接：https://example.test:8443/路径？看看','https://example.test:8443/路径'],
    ['中文HTTP://127.0.0.1:8123/hello。','HTTP://127.0.0.1:8123/hello'],
    ['visit (https://example.com/p(a)).','https://example.com/p(a)'],
    ['mail@test.org or example.cn','example.cn'],
    ['https://[::1]:8000/','https://[::1]:8000/'],
    ['example.com','example.com'],
    ['https://例子.中国/路径','https://例子.中国/路径'],
    ['a'.repeat(8000)+' 中文www.bing.com结束','www.bing.com'],
  ]) {
    const item=api.classifyClipboard(input,1);
    assert.equal(item?.link,true,input);
    assert.equal(item.text,want);
    assert.equal(item.destination,/^https?:/i.test(want) ? want : 'https://' + want);
  }
  for (const text of ['hello@example.org','example.invalid','foo.txt','v1.2.3','my.example.com_abc','123.456',
    'http://example.com:99999', 'test.org:abc','foo-bar-.com','https://example.com@other.org/',
    'javascript:location="https://example.org"','转发 ftp://example.com/file','资料 https://user:pass@example.org/a']) {
    assert.ok(!api.classifyClipboard(text,1)?.link,text);
  }
});

test('the revealed link cannot be replaced by a second read under the same metadata', async () => {
  const {board,box,selected} = scenario();
  board.text = '测试https://example.com/';
  await box.refreshClipboard();
  await box.useClipboard(true);
  assert.equal(box.clipboard.text,'https://example.com/');
  board.text = 'https://example.org/';
  await box.useClipboard(false);
  assert.equal(selected.length,0);
  assert.equal(box.clipboard.text,board.text);
});

test('private, hidden, image and typed states never probe or accept late results', async () => {
  for (const update of [{privateMode:true},{mounted:false},{preview:'image'},{query:'x'},{clipboardTab:-1}]) {
    const {box,board,selected} = scenario();
    await box.refreshClipboard();
    const pending = box.useClipboard(false);
    Object.assign(box,update);
    await box.refreshClipboard();
    await pending;
    assert.equal(board.probes,1);
    assert.equal(board.reads,0);
    assert.equal(board.listener,undefined);
    assert.equal(box.clipboard,undefined);
    assert.deepEqual(selected,[]);
  }
});

test('changed or expired clipboard content is not submitted', async () => {
  for (const changed of [true,false]) {
    const {box,board,selected} = scenario();
    await box.refreshClipboard();
    if (changed) board.count++;
    else board.age = 180002;
    await box.useClipboard(false);
    assert.equal(board.reads,0);
    assert.equal(selected.length,0);
  }
});

test('ignore images, invalid URLs, privileged schemes and credentials', async () => {
  const {api,board,box} = scenario();
  board.types = ['pixelMap'];
  await box.refreshClipboard();
  assert.equal(box.clipboard,undefined);
  for (const input of [' ', 'file:///etc/test','chrome://settings','javascript:alert(1)','data:text/html,abc',
    'https://user:pass@example.test','https://','a'.repeat(8193),'abc\u202etest']) {
    assert.equal(api.classifyClipboard(input,1),undefined);
  }
});

test('a website and the OS must both grant permission, and the original tab must still be current', async () => {
  const model = {id:5,tab:4,kind:'permission',permission:'clipboard'};
  for (const choice of ['allow','once','deny','dismiss']) {
    const {browser,manager,replies} = scenario();
    browser.editing = false;
    await browser.answerSiteDialog(model,choice);
    assert.equal(manager.requests,['allow','once'].includes(choice) ? 1 : 0);
    assert.deepEqual(replies,[[5,choice]]);
  }
  for (const denied of [true,false]) {
    const {browser,manager,replies} = scenario();
    browser.editing = false;
    if (denied) manager.requestPermissionsFromUser = async () => ({authResults:[-1]});
    const pending = browser.answerSiteDialog(model,'allow');
    if (!denied) browser.activeId = 6;
    await pending;
    assert.deepEqual(replies,[[5,'dismiss']]);
  }
});

test('temporary secure paste still works but cannot authorize the omnibox', async () => {
  const {box,api,ctx,grants,board,selected,manager} = scenario();
  assert.equal(api.canPaste(ctx),false);
  grants.add(temporary);
  assert.equal(api.canPaste(ctx),true);
  manager.requestPermissionsFromUser = async () => ({authResults:[-1]});
  await box.refreshClipboard();
  await box.useClipboard(false);
  assert.equal(board.reads,0);
  assert.deepEqual(selected,[]);
  grants.clear();
  grants.add(read);
  assert.equal(api.canPaste(ctx),true);
});

test('a saved site grant with no OS access offers one recovery action tied to the original page', async () => {
  for (const switched of [true,false]) {
    const {browser,manager,notices} = scenario();
    const callbacks = [];
    Object.assign(browser,{
      editing:false, regularWebDocument:true, currentUrl:link, sitePromptId:0,
      postSnackbar:(source,msg,action,finish) => callbacks.push(finish)
    });
    browser.clipboardBlocked();
    browser.clipboardBlocked();
    assert.equal(manager.requests,0);
    assert.equal(callbacks.length,1);
    if (switched) browser.activeId = 10;
    callbacks[0](true);
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(manager.requests,switched ? 0 : 1);
    assert.equal(notices.length,switched ? 0 : 1);
  }
});

test('private, hidden and covered pages never offer a permission recovery action', () => {
  for (const blocked of [{privateMode:true},{pageVisible:false},{sitePromptId:1},{tabSheet:true},
    {editing:true},{library:'settings'},{currentUrl:'chrome://settings/'}]) {
    const {browser} = scenario();
    Object.assign(browser,{
      editing:false, regularWebDocument:true, currentUrl:link, sitePromptId:0,
      postSnackbar:() => assert.fail('unexpected clipboard prompt')
    },blocked);
    browser.clipboardBlocked();
  }
});

test('only the latest website prompt can accept a late OS response', async () => {
  const {browser,manager,replies} = scenario();
  browser.editing = false;
  const model = {id:5,tab:4,kind:'permission',permission:'clipboard'};
  const pending = browser.answerSiteDialog(model,'allow');
  const repeat = browser.answerSiteDialog(model,'allow');
  browser.sitePromptId = 6;
  await Promise.all([pending,repeat]);
  assert.equal(manager.requests,1);
  assert.deepEqual(replies,[]);
});

test('clipboard changes during the asynchronous read cannot open another value', async () => {
  const {box,board,selected} = scenario();
  await box.refreshClipboard();
  const original = board.getData.bind(board);
  board.getData = async () => {
    const data = await original();
    board.count++;
    board.text = 'https://example.test/changed';
    return data;
  };
  await box.useClipboard(false);
  assert.equal(board.reads,1);
  assert.deepEqual(selected,[]);
});

test('website permission waits for stable focus after the OS grant and fails closed on timeout', async () => {
  for (const regained of [true,false]) {
    const {browser,manager,replies} = scenario();
    browser.editing = false;
    const samples = [true, false, false, true, true];
    let checks = 0;
    manager.isFocused = () => {
      checks++;
      return regained && samples.shift();
    };
    await browser.answerSiteDialog({id:5,tab:4,kind:'permission',permission:'clipboard'},'allow');
    assert.deepEqual(replies,[[5,regained ? 'allow' : 'dismiss']]);
    assert.equal(checks,regained ? 5 : 25);
  }
});

test('clipboard permission waits for site dialog dismissal and rechecks the requesting tab', async () => {
  for (const switched of [false,true]) {
    const {browser,grants,replies} = scenario();
    const model = {id:5,tab:4,kind:'permission',permission:'clipboard'};
    grants.add(read);
    browser.editing = false;
    let closed = false;
    browser.siteController = {close() { closed = true; }};
    const answer = browser.answerSiteDialog(model,'allow');
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(closed,true);
    assert.deepEqual(replies,[]);
    if (switched) browser.activeId = 9;
    model.clipboardDialogClosed();
    await answer;
    assert.deepEqual(replies,[[5,switched ? 'dismiss' : 'allow']]);
    assert.equal(model.clipboardDialogClosed,undefined);
  }
});
