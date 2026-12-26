import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = path => readFileSync(new URL('../../' + path, import.meta.url), 'utf8');
const desktop = 'chromium/src/main/';
const shared = read(desktop + 'ets/entryability/ContinuationAbility.ets');
const startup = read('web_engine/src/main/ets/utils/BrowserStartupRequest.ts');
const phonePage = read('phone/ets/PhoneBrowser.ets');
const incoming = {launchReason: 3};
const article = 'https://example.test/article?q=7#part2';
const method = name => {
  const start = phonePage.indexOf('  private ' + name + '(');
  assert.ok(start >= 0);
  return phonePage.slice(start, phonePage.indexOf('\n  }', start) + 4);
};

// Simulate only the OS and the Chromium window. Run each product's actual
// entry class in a separate context, as on two independent devices.
const events = {ACTIVE:2, INACTIVE:3, HIDDEN:4};
const settle = () => new Promise(resolve => setImmediate(resolve));
function stage() {
  const listeners = new Set();
  let focused = false;
  return {
    listeners,
    getMainWindowSync: () => ({isFocused:() => focused}),
    on(event, fn) { assert.equal(event,'windowStageEvent'); listeners.add(fn); },
    off(event, fn) { assert.equal(event,'windowStageEvent'); listeners.delete(fn); },
    emit(event) {
      focused = event === events.ACTIVE;
      for (const fn of listeners) fn(event);
    }
  };
}

function device(kind, id = 1) {
  const phone = kind === 'phone';
  const entry = read(phone ? 'phone/ets/EntryAbility.ets' : desktop + 'ets/entryability/EntryAbility.ets');
  const source = [phone ? '' : startup, shared, entry, 'class Page {', method('updateContinuation'), method('receiveContinuation'),
    method('send'), method('hubCommand'), '}']
    .join('\n').replace(/^import .*;$/gm, '').replace(/export (default )?/g, '');
  const storage = new Map(), states = [], opened = [], cacheVisibility = [], bindings = new Map();
  const timers = new Map();
  let nextTimer = 0;
  class WebAbility {
    context = {getApplicationContext: () => ({tempDir: "/tmp"}), setMissionContinueState: async state => states.push(state)};
    xcomponentId = 'browser' + id;
    nativeContext = {ExecuteCommand: (cmd, args) => {
      const messages = args.user_data === id + '/phoneCacheVisibility' ? cacheVisibility : opened;
      messages.push([cmd, args.url, args.user_data]);
    }};
    onCreate(want) { this.initial = want; }
    onWindowStageCreate(stage) { this.windowStage = stage; }
    onForeground() {}
    onBackground() {}
    onWindowStageDestroy() {}
    onNewWant(want, launch) { this.handleNewWant(want, launch); }
    handleNewWant() {}
    setWindowTitle() {}
    async onDestroy() {}
  }
  const {EntryAbility, Page, setContinuationUrl} = runInNewContext(
    stripTypeScriptTypes(source + '\n;({EntryAbility, Page, setContinuationUrl})', { mode:'transform' }), {
      previewMemory:{setForeground(){}, reset(){}},
      window:{WindowStageEventType:events},
      setTimeout: fn => { timers.set(++nextTimer,fn); return nextTimer; },
      clearTimeout: id => timers.delete(id),
      WebAbility, url:{URL:{parseURL: value => new URL(value)}},
      AbilityConstant:{LaunchReason:{CONTINUATION:3}, OnContinueResult:{AGREE:0,REJECT:1},
        ContinueState:{ACTIVE:0, INACTIVE:1}, LastExitReason:{CPP_CRASH:3, JS_ERROR:4, APP_FREEZE:5}},
      wantConstant:{Params:{SUPPORT_CONTINUE_PAGE_STACK_KEY:'stack', SUPPORT_CONTINUE_SOURCE_EXIT_KEY:'exit'}},
      JsBindingUtils:{bindFunction:(name, callback) => bindings.set(name, callback)}, ConfigData:{WINDOW_PREFIX:'browser'}, CommandType:{kOpenURL:6},
      expirePhoneFiles: async () => {}, consumeVaultRequest: () => '', AppStorage:{setOrCreate:(k,v)=>storage.set(k,v),get:k=>storage.get(k)}
    });
  const ability = new EntryAbility();
  const page = Object.assign(new Page(), {
    widget:id, pageVisible:true, regularWebDocument:true, activeId:8, currentUrl:article,
    regularState:{active:0,continuableDocument:true,tabs:[{id:8,url:article}]},
    continuationTarget:-1, continuationTimer:-1,
    nativeContext:{ExecuteCommand() {}}, expandTab() {},
    changeModel(isPrivate) { this.privateMode = isPrivate; },
    action(command, value) { opened.push([command,value,this.privateMode]); }
  });
  function receive() {
    if (!phone) return;
    page.continuationUrl = storage.get('phoneContinuationUrl');
    storage.delete('phoneContinuationUrl');
    page.receiveContinuation();
  }
  const main = stage();
  function start() {
    ability.onCreate({}, {});
    ability.onWindowStageCreate(main);
    ability.onForeground();
    main.emit(events.ACTIVE);
  }
  function show() {
    if (phone) page.updateContinuation();
    else setContinuationUrl(id,article);
  }
  function retry() {
    assert.equal(timers.size,1);
    const [id,fn] = timers.entries().next().value;
    timers.delete(id);
    fn();
  }
  return {ability, bindings, states, opened, cacheVisibility, page, receive, setContinuationUrl, main, start, show, timers, retry};
}

test('desktop cold continuation dismisses only its own launch window on presentation', () => {
  const d = device('desktop', 2);
  let removals = 0;
  d.main.removeStartingWindow = async () => { ++removals; };
  d.ability.onCreate({parameters:{chromiumPageV1:article}}, incoming);
  d.ability.onWindowStageRestore(d.main);
  const present = d.bindings.get('AppWindow.FirstPresentation');
  present('browser1');
  assert.equal(removals, 0);
  present('browser2');
  present('browser2');
  assert.equal(removals, 1);
  const mobile = device('phone');
  mobile.start();
  assert.equal(mobile.bindings.has('AppWindow.FirstPresentation'), false);
});

const products = ['phone','desktop'];
for (const from of products) {
  for (const to of products) {
    test(from + ' to ' + to + ' sends one regular tab on cold and warm launches', () => {
      const source = device(from);
      source.start();
      source.show();
      const parameters = {};
      assert.equal(source.ability.onContinue(parameters), 0);
      assert.deepEqual(parameters,{stack:false,exit:true,chromiumPageV1:article});
      const dest = device(to, 2);
      const want = {uri:'file:///ignore',parameters};
      dest.ability.onCreate(want, incoming);
      dest.ability.onWindowStageRestore(dest.main);
      assert.equal(dest.ability.initial.uri, undefined);
      dest.receive();
      dest.page.privateMode = true;
      dest.ability.onNewWant(want, incoming);
      const second = stage();
      dest.ability.onWindowStageRestore(second);
      dest.receive();
      assert.equal(dest.ability.windowStage,dest.main);
      assert.equal(dest.main.listeners.size,0);
      assert.equal(second.listeners.size,1);
      const command = to === 'phone' ? ['new',article,false] : [6,article,'2'];
      assert.deepEqual(dest.opened, [command,command]);
      assert.deepEqual(source.opened,[]);
    });
  }
}

test('both manifests keep the same continuation type and declare only the other bundle', () => {
  for (const phone of [false,true]) {
    const manifest = read((phone ? 'phone/' : desktop) + 'module.json5');
    const entry = manifest.split('"name": "EntryAbility"')[1].split('"skills"')[0];
    assert.match(entry, /"continuable": true/);
    assert.match(entry, /"continueType": \["ChromiumBrowser"\]/);
    const other = read(phone ? 'AppScope/app.json5' : 'phone/app.json5').match(/"bundleName":\s*"([^"]+)"/)[1];
    assert.deepEqual(JSON.parse(entry.match(/"continueBundleName": (\[.*\])/)[1]), [other]);
  }
});

test('ignore other windows, non-continuation requests, privileged and sensitive URLs', () => {
  const d = device('desktop');
  d.start();
  d.setContinuationUrl(2,article);
  assert.equal(d.ability.onContinue({}),1);
  d.ability.onNewWant({parameters:{chromiumPageV1:article}},{});
  for (const page of ['chrome://settings', 'file:///a', 'data:text/plain,hello', 'https://a:b@example.test',
    'https://localhost/', 'https://127.0.0.1/', 'https://example.test/login',
    'https://example.test/#access_token=test', 'https://example.test/?%63ode=test',
    'https://example.test/a\nb', 'https://example.test/' + 'a'.repeat(8192)]) {
    d.setContinuationUrl(1,page);
    assert.equal(d.ability.onContinue({}),1);
    d.ability.onNewWant({parameters:{chromiumPageV1:page}}, incoming);
  }
  assert.deepEqual(d.opened,[]);
});

test('phone withdraws stale, private and covered pages and waits for regular session restore', () => {
  const d = device('phone');
  d.start();
  for (const change of [{privateMode:true}, {hubPrivate:true}, {tabSheet:true,hubPrivate:true}, {signinStage:'web'},
    {library:'settings'}, {showStartPage:true}, {activeId:99}, {currentUrl:'https://other.test'},
    {pdfPreview:'a'}, {vaultRequest:true}, {regularWebDocument:false}, {awaitingRestore:true}, {pageVisible:false}]) {
    d.page.updateContinuation();
    assert.equal(d.ability.onContinue({}),0);
    const copy = Object.assign(Object.create(d.page),change);
    copy.updateContinuation();
    assert.equal(d.ability.onContinue({}),1);
  }
  d.page.awaitingRestore = true;
  d.page.continuationUrl = article;
  d.page.receiveContinuation();
  assert.deepEqual(d.opened,[]);
  d.page.awaitingRestore = false;
  d.page.receiveContinuation();
  d.page.receiveContinuation();
  assert.deepEqual(d.opened,[['new',article,false]]);
  assert.equal(d.states.at(-1),1);
});

for (const from of products) {
  for (const to of products) {
    for (const receiverFirst of [true,false]) {
      const order = receiverFirst ? 'receiver first' : 'source first';
      test(from + ' to ' + to + ' publishes on focus and receives only on continuation, ' + order, async () => {
        const a = device(to,2), b = device(from);
        if (receiverFirst) { a.start(); a.show(); await settle(); }
        b.start();
        b.show();
        await settle();
        assert.equal(b.states.at(-1),0);
        if (!receiverFirst) { a.start(); a.show(); await settle(); }
        assert.equal(a.states.at(-1),0);
        assert.deepEqual(a.opened,[]);
        const count = b.states.length;
        b.show();
        await settle();
        assert.equal(b.states.length,count);

        // Losing focus without going into the background, then returning
        // from the background with the same committed document.
        b.main.emit(events.INACTIVE);
        assert.equal(b.ability.onContinue({}),1);
        await settle();
        b.main.emit(events.ACTIVE);
        await settle();
        b.ability.onBackground();
        assert.equal(b.ability.onContinue({}),1);
        await settle();
        b.main.emit(events.ACTIVE);
        assert.equal(b.ability.onContinue({}),1);
        b.ability.onForeground();
        await settle();
        assert.equal(b.states.at(-1),0);
        assert.deepEqual(b.states.slice(count,count+3),[1,0,1]);
        assert.deepEqual(a.opened,[]);

        const parameters = {};
        assert.equal(b.ability.onContinue(parameters),0);
        a.ability.onNewWant({parameters},incoming);
        a.receive();
        await settle();
        assert.equal(a.opened.length,1);
        assert.equal(a.states.at(-1),1);
        assert.equal(a.ability.onContinue({}),1);
        a.show();
        await settle();
        assert.equal(a.states.at(-1),0);
        assert.equal(a.ability.onContinue({}),0);
        assert.equal(parameters.exit,true);
      });
    }
  }
}

test('serialize delayed responses and reassert the latest focus without leaking a withdrawn page', async () => {
  const d = device('desktop');
  const pending = [];
  d.ability.context.setMissionContinueState = state => new Promise(resolve => {
    d.states.push(state);
    pending.push(resolve);
  });
  d.start();
  d.show();
  assert.deepEqual(d.states,[1]);
  pending.shift()();
  await settle();
  d.main.emit(events.INACTIVE);
  d.main.emit(events.ACTIVE);
  assert.deepEqual(d.states,[1,0]);
  pending.shift()();
  await settle();
  assert.deepEqual(d.states,[1,0,0]);
  d.setContinuationUrl(1,'');
  assert.equal(d.ability.onContinue({}),1);
  pending.shift()();
  await settle();
  assert.deepEqual(d.states,[1,0,0,1]);
  await d.ability.onDestroy();
  pending.shift()();
  await settle();
  assert.equal(d.main.listeners.size,0);
  assert.equal(pending.length,0);
});

test('retry transient failures, cancel obsolete retries and stop at the retry limit', async () => {
  const d = device('phone');
  d.start();
  await settle();
  let failed = true;
  d.ability.context.setMissionContinueState = async state => {
    d.states.push(state);
    if (failed && state === 0) throw Error('window not ready');
  };
  d.show();
  await settle();
  failed = false;
  d.retry();
  await settle();
  assert.deepEqual(d.states.slice(-2),[0,0]);
  assert.equal(d.timers.size,0);
  failed = true;
  d.main.emit(events.ACTIVE);
  await settle();
  assert.equal(d.timers.size,1);
  d.page.privateMode = true;
  d.show();
  await settle();
  assert.equal(d.timers.size,0);
  assert.equal(d.states.at(-1),1);
  d.page.privateMode = false;
  d.show();
  await settle();
  d.retry();
  await settle();
  d.retry();
  await settle();
  assert.equal(d.timers.size,0);
  d.main.emit(events.ACTIVE);
  await settle();
  assert.equal(d.timers.size,1);
  d.ability.onWindowStageDestroy();
  await d.ability.onDestroy();
  assert.equal(d.main.listeners.size,0);
  assert.equal(d.timers.size,0);
});

const nextArticle = 'https://example.test/next';
async function openGrid(url = nextArticle) {
  const d = device('phone');
  d.start();
  d.page.regularState.tabs.push({id:9,url});
  d.show();
  await settle();
  assert.equal(d.states.at(-1),0);
  d.states.length = 0;
  d.page.tabSheet = true;
  d.show();
  await settle();
  assert.deepEqual(d.states,[]);
  return d;
}

function selectFromGrid(d,id) {
  d.page.hubCommand({command:'select',ids:[id]});
  assert.equal(d.page.tabSheet,false);
}

function activate(d,index,committed,loading) {
  const page = d.page;
  page.regularState = {...page.regularState,active:index,continuableDocument:committed,loading};
  const tab = page.regularState.tabs[index];
  page.activeId = tab.id;
  page.regularWebDocument = committed;
  page.loading = loading;
  d.show(); // ArkUI watches can run before the address has been assigned.
  page.currentUrl = tab.url;
  d.show();
}

test('phone grid keeps discovery and changes the payload only when B commits, before loading ends', async () => {
  const d = await openGrid();
  const first = {};
  assert.equal(d.ability.onContinue(first),0);
  assert.equal(first.chromiumPageV1,article);
  selectFromGrid(d,9);
  d.show(); // Last state of A sent by changeModel before the select reply.
  const during = {};
  assert.equal(d.ability.onContinue(during),1);
  assert.deepEqual(during,{});
  await settle();
  activate(d,1,false,true);
  assert.equal(d.ability.onContinue({}),1);
  await settle();
  activate(d,1,true,true);
  await settle();
  assert.equal(d.timers.size,0);
  assert.deepEqual(d.states,[]);
  const second = {};
  assert.equal(d.ability.onContinue(second),0);
  assert.deepEqual(second,{stack:false,exit:true,chromiumPageV1:nextArticle});
  const tablet = device('desktop',2);
  tablet.start();
  tablet.ability.onNewWant({parameters:second},incoming);
  assert.deepEqual(tablet.opened,[[6,nextArticle,'2']]);
});

test('rapid phone tab changes ignore an intermediate selection and cancel the old timeout', async () => {
  const d = await openGrid();
  const third = 'https://example.test/third';
  d.page.regularState.tabs.push({id:10,url:third});
  selectFromGrid(d,9);
  d.page.send('select','10');
  activate(d,1,true,false);
  assert.equal(d.ability.onContinue({}),1);
  assert.equal(d.timers.size,1);
  activate(d,2,true,false);
  const params = {};
  assert.equal(d.ability.onContinue(params),0);
  assert.equal(params.chromiumPageV1,third);
  await settle();
  assert.deepEqual(d.states,[]);
  assert.equal(d.timers.size,0);
});

test('a missing tab reply or a switch to private mode withdraws the offer', async () => {
  for (const timeout of [true,false]) {
    const d = await openGrid();
    selectFromGrid(d,9);
    if (timeout) {
      d.retry();
      d.show();
    } else {
      d.page.hubPrivate = true;
      d.show();
    }
    await settle();
    assert.equal(d.timers.size,0);
    assert.equal(d.ability.onContinue({}),1);
    assert.deepEqual(d.states,[1]);
  }
});

test('sensitive or internal grid targets immediately withdraw and cannot replay A', async () => {
  for (const url of ['chrome://newtab/', 'https://example.test/?access_token=redacted']) {
    const d = await openGrid(url);
    selectFromGrid(d,9);
    d.show();
    assert.equal(d.ability.onContinue({}),1);
    await settle();
    assert.deepEqual(d.states,[1]);
    activate(d,1,true,false);
    assert.equal(d.ability.onContinue({}),1);
    assert.equal(d.timers.size,0);
  }
});

test('uncommitted and failed documents are denied even after loading ends', async () => {
  const d = await openGrid();
  selectFromGrid(d,9);
  activate(d,1,false,false);
  d.page.regularWebDocument = true;
  d.show();
  await settle();
  assert.equal(d.ability.onContinue({}),1);
  assert.deepEqual(d.states,[1]);
});


test('switch between two loaded tabs without toggling discovery, including the same URL', async () => {
  for (const url of [article,nextArticle]) {
    const d = await openGrid(url);
    selectFromGrid(d,9);
    assert.equal(d.ability.onContinue({}),1);
    activate(d,1,true,false);
    await settle();
    const params = {};
    assert.equal(d.ability.onContinue(params),0);
    assert.equal(params.chromiumPageV1,url);
    assert.deepEqual(d.states,[]);
    assert.equal(d.timers.size,0);
  }
});

test('phone cache follows the ability lifecycle, independently of focus or continuation', () => {
  for (const kind of ['phone', 'desktop']) {
    const d = device(kind, 7);
    d.start();
    d.main.emit(events.INACTIVE);
    d.main.emit(events.ACTIVE);
    d.ability.onBackground();
    d.ability.onForeground();
    assert.deepEqual(d.cacheVisibility, kind === 'phone' ?
      ['foreground', 'background', 'foreground'].map(v => [6, v, '7/phoneCacheVisibility']) : []);
    assert.deepEqual(d.opened, []);
  }
});
