import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const motion = read('PhoneMotion');
function method(file, name) {
  const start = file.indexOf('  private ' + name + '(');
  assert.ok(start >= 0, name);
  return file.slice(start, file.indexOf('\n  }', start) + 4);
}

function home(overrides = {}) {
  const timers = new Map(), sent = [];
  let nextTimer = 0, now = Date.now();
  const src = ['refreshHome', 'endHomePull', 'pullingHome', 'canShowDiscover', 'canRequestDiscover', 'checkDiscoverContext',
    'requestDiscover', 'sendDiscover', 'receiveDiscover', 'cancelDiscover', 'clearDiscover',
    'requestProviderLogo', 'receiveDoodle', 'refreshHomeTheme', 'updateWebPull', 'updateNavigation']
    .map(key => method(browser, key)).join('\n');
  const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' + src + '\n})'), {
    nextDiscoverRequest: 0, nextDoodleRequest: 0, Date: { now: () => now },
    setTimeout(fn, delay) { timers.set(++nextTimer, {fn, delay}); return nextTimer; },
    clearTimeout(timer) { timers.delete(timer); }
  });
  const page = Object.assign(new Browser(), {
    activeId: 3, pageVisible: true, showStartPage: true, homePullTab: -1, homePullRequest: 0,
    selectedEngineId: 'g', homeProvider: { google: true }, account: { status: 'ready' },
    discoverEnabled: false, discoverRequest: 0, discoverTab: -1, discoverNext: 0, discoverCards: [], discoverStatus: '',
    doodle: {}, doodleRequest: 0, doodleTab: -1, logoProgress: { cancel() {}, finish() {} },
    homeTheme: {}, savedBackdrop: '{}', refreshRetryAfter: 0, regularTabs: [], updateRestorePreview() {},
    send(...args) { sent.push(args); }, refreshHomePreview() {}
  }, overrides);
  const tick = delay => {
    const timer = [...timers].find(([, task]) => task.delay === delay);
    assert.ok(timer, 'missing timer at ' + delay);
    now += delay;
    timers.delete(timer[0]);
    timer[1].fn();
  };
  return { page, sent, tick, timers };
}

test('home refresh works without Discover and respects provider and backoff', () => {
  for (const options of [{}, { discoverEnabled: true, homeProvider: { google: false } },
    { discoverEnabled: true, discoverStatus: 'throttled', discoverNext: Date.now() + 60000 }]) {
    const { page, sent, tick } = home(options);
    page.refreshHome();
    page.refreshHome();
    assert.equal(page.pullingHome(), true);
    assert.deepEqual(sent, [['topsites']]);
    tick(350);
    assert.equal(page.pullingHome(), false);
  }
});

test('manual refresh joins an in-flight feed, ignores stale responses and keeps cards on timeout', () => {
  const { page, sent, tick } = home({ discoverEnabled: true, discoverCards: [{title:'demo'}] });
  page.requestDiscover();
  assert.equal(page.pullingHome(), false);
  page.refreshHome();
  tick(350);
  page.receiveDiscover(2, []);
  assert.equal(page.pullingHome(), true);
  assert.deepEqual(sent, [['discover','1'], ['topsites']]);
  tick(23000);
  assert.equal(page.pullingHome(), false);
  assert.equal(page.discoverCards[0].title, 'demo');
  page.refreshHome();
  tick(350);
  page.receiveDiscover(2, [{title:'new'}]);
  assert.equal(page.pullingHome(), false);
  assert.equal(page.discoverCards[0].title, 'new');
});

test('no refresh from private or covered tabs and no old spinner on a new tab', () => {
  for (const options of [{activeId:-1}, {pageVisible:false}, {showStartPage:false}, {privateMode:true},
    {awaitingRestore:true}, {tabSheet:true}, {library:'settings'}, {editing:true}, {signinStage:'welcome'}]) {
    const { page, sent } = home(options);
    page.refreshHome();
    assert.deepEqual(sent, []);
  }
  const { page, timers } = home({discoverEnabled:true});
  page.refreshHome();
  page.activeId++;
  assert.equal(page.pullingHome(),false);
  page.cancelDiscover();
  page.endHomePull();
  assert.equal(timers.size,0);
});

test('an idle or restoring Google tab never shows a feed spinner without a request', () => {
  assert.match(browser, /PhoneDiscover\([\s\S]*?loading: this.discoverRequest > 0,/);
  for (const blocked of [{awaitingRestore:true}, {library:'settings'}, {tabSheet:true},
    {pageVisible:false}, {privateMode:true}, {activeId:-1}, {homeProvider:{google:false}}]) {
    const {page, sent, timers} = home({discoverEnabled:true, ...blocked});
    page.requestDiscover();
    assert.equal(page.canRequestDiscover(), false);
    assert.equal(page.discoverRequest, 0);
    assert.equal(timers.size, 0);
    assert.deepEqual(sent, []);
  }
  const {page, sent} = home({discoverEnabled:true, selectedEngineId:'', account:{status:'loading'}});
  page.refreshHome();
  assert.deepEqual(sent, [['topsites'], ['engines'], ['account']]);
  page.selectedEngineId = 'g';
  page.account.status = 'signedOut';
  page.requestDiscover();
  assert.equal(page.discoverRequest, 1);
});

test('missing local state is re-read once and a late account reply can still start Discover', () => {
  const {page, sent, tick, timers} = home({discoverEnabled:true, selectedEngineId:'', account:{status:'loading'}});
  page.requestDiscover();
  page.requestDiscover();
  assert.equal(timers.size, 1);
  assert.equal(page.discoverRequest, 0);
  page.selectedEngineId = 'g';
  page.requestDiscover();
  tick(1000);
  page.requestDiscover();
  assert.deepEqual(sent, [['account']]);
  assert.equal(page.discoverRequest, 0);
  assert.equal(timers.size, 0);
  page.account.status = 'active';
  page.requestDiscover();
  assert.deepEqual(sent, [['account'], ['discover','1']]);
  page.receiveDiscover(1, [], 'empty');
  assert.equal(page.discoverStatus, 'empty');
  assert.equal(timers.size, 0);
});

test('a slow initial navigation retries on its own, follows one pull and rejects stale replies', () => {
  const {page, sent, tick, timers} = home({discoverEnabled:true});
  page.refreshHome();
  page.receiveDiscover(1, [], 'pending');
  tick(350); // minimum pull duration
  assert.equal(page.pullingHome(), true);
  tick(350); // first retry
  page.receiveDiscover(2, [], 'pending');
  page.requestDiscover();
  tick(700);
  page.receiveDiscover(1, [{title:'stale'}]);
  assert.equal(page.pullingHome(), true);
  assert.equal(page.discoverCards.length, 0);
  page.receiveDiscover(3, [{title:'news'}]);
  assert.equal(page.pullingHome(), false);
  assert.equal(page.discoverCards[0].title, 'news');
  assert.equal(timers.size, 0);
  page.requestDiscover();
  assert.deepEqual(sent, [['topsites'],['discover','1'],['discover','2'],['discover','3']]);
});

test('Discover retries are finite and cancelled by tab switches, resets and overlays', () => {
  const {page, tick, timers} = home({discoverEnabled:true});
  page.requestDiscover();
  for (const delay of [350, 700, 1400]) {
    page.receiveDiscover(page.discoverRequest, [], 'pending');
    tick(delay);
  }
  page.receiveDiscover(page.discoverRequest, [], 'pending');
  assert.equal(page.discoverRequest, 0);
  assert.equal(timers.size, 0);
  page.requestDiscover(true);
  page.receiveDiscover(page.discoverRequest, [], 'pending');
  page.library = 'settings';
  tick(350);
  assert.equal(page.discoverRequest, 0);
  page.library = '';
  page.requestDiscover(true);
  page.receiveDiscover(page.discoverRequest, [], 'pending');
  page.activeId++;
  page.requestDiscover(true);
  const active = page.discoverRequest;
  assert.equal(timers.size, 1);
  page.clearDiscover();
  page.receiveDiscover(active, [{title:'stale'}]);
  assert.equal(timers.size, 0);
  assert.equal(page.discoverCards.length, 0);
});

test('a failed dispatch exits loading and a manual refresh recovers without waiting for cooldown', () => {
  const {page, timers} = home({discoverEnabled:true});
  const send = page.send;
  page.send = () => { throw new Error('no bridge'); };
  page.requestDiscover();
  assert.equal(page.discoverStatus, 'network');
  assert.equal(page.discoverRequest, 0);
  assert.equal(timers.size, 0);
  page.send = send;
  page.requestDiscover(true);
  page.receiveDiscover(page.discoverRequest, [], 'throttled');
  page.requestDiscover(true);
  assert.equal(page.discoverRequest, 0);
});

test('tablet wallpaper follows the strip, preserving full-window crop and phone edge-to-edge', () => {
  const layout = read('PhoneLayout');
  const start = layout.indexOf('export const STRIP_HEIGHT');
  const end = layout.indexOf('export interface TabletToolbar', start);
  assert.ok(start >= 0 && end > start);
  const host = layout.slice(start, end).replaceAll('export ', '') +
    '(class Host {\n' + ['stripHeight', 'toolbarTop', 'wallpaperTop'].map(key => method(browser, key)).join('\n') + '\n})';
  const Host = runInNewContext(stripTypeScriptTypes(host));
  const page = Object.assign(new Host(), {largeScreen:true, windowWidth:707, topInset:39});
  assert.equal(page.wallpaperTop(), 79);
  page.windowWidth = 411;
  assert.equal(page.wallpaperTop(), 39);
  page.windowWidth = 1024;
  page.topInset = 0;
  assert.equal(page.wallpaperTop(), 40);
  page.pageFullscreen = true;
  assert.equal(page.wallpaperTop(), 0);
  page.pageFullscreen = false;
  page.largeScreen = false;
  page.topInset = 28;
  assert.equal(page.wallpaperTop(), 0);
  const wallpaper = browser.slice(browser.indexOf('  homeWallpaper(source:'), browser.indexOf('  private ntpInset()'));
  assert.match(wallpaper, /phoneWallpaperImage.*width\('100%'\).height\('100%'\).objectFit\(ImageFit.Cover\)/);
  const home = browser.slice(browser.indexOf('  startPage() {'), browser.indexOf('  private providerLogo('));
  assert.match(home, /this.homeWallpaper\(source\)[\s\S]*?translate\(\{ y: this.wallpaperTop\(\) \}\)[\s\S]*?clip\(true\)/);
  assert.match(home, /phoneNtpSurface.*padding\(\{ top: this.toolbarTop\(\) \+ 56 \}\)/);
});

test('pull revalidates the current logo independently of Discover and only refreshes a due wallpaper', () => {
  const wallpapers = [];
  const {page, sent, tick, timers} = home({homeProvider:{google:true,hasLogo:true},
    doodleTab:3, doodle:{light:'original'}, doodleValidUntil:Date.now()+60000,
    homeTheme:{daily:true, collection:'art', refreshAfter:Date.now()+60000},
    themeRequest(...args) { wallpapers.push(args); }});
  page.requestProviderLogo();
  assert.deepEqual(sent, []);
  page.refreshHome();
  tick(350);
  assert.deepEqual(sent, [['topsites'], ['doodle','1']]);
  assert.equal(page.pullingHome(), true);
  assert.deepEqual(wallpapers, []);
  page.receiveDoodle({request:1, status:'cached', light:'old'});
  assert.equal(page.doodle.light, 'original');
  page.receiveDoodle({request:1, status:'fresh', light:'new'});
  assert.equal(page.doodle.light, 'new');
  assert.equal(page.pullingHome(), false);
  page.homeTheme.refreshAfter = 0;
  page.refreshHome();
  assert.deepEqual(wallpapers, [['themeRefresh','art']]);
  tick(350);
  tick(10000);
  assert.equal(page.pullingHome(), false);
  assert.equal(page.doodle.light, 'new');
  assert.equal(timers.size, 0);
});

test('web refresh uses the system spinner, honors a cancelled overscroll and stops after navigation', () => {
  const {page, tick, timers, sent} = home({showStartPage:false});
  const pull = browser.slice(browser.indexOf('if ((this.pullDistance >'), browser.indexOf('this.toolbarDragHint()'));
  assert.match(pull, /LoadingProgress\(\)/);
  assert.doesNotMatch(pull, /phone_refresh|\.rotate\(/);
  page.controls = {hidden:false};
  page.updateWebPull(86);
  page.updateWebPull(0, false);
  assert.equal(page.webRefreshing, false);
  assert.equal(timers.size, 0);
  page.updateWebPull(0, true);
  page.updateNavigation({loading:true});
  tick(350);
  assert.equal(page.webRefreshing, true);
  page.updateNavigation({loading:false});
  assert.equal(page.webRefreshing, false);
  assert.equal(timers.size, 0);
  page.updateWebPull(0, true);
  tick(350);
  assert.equal(page.webRefreshing, false);
  page.updateWebPull(0, true);
  page.updateNavigation({loading:true});
  tick(350);
  tick(9650);
  assert.equal(page.webRefreshing, false);
  assert.deepEqual(sent, []);
});

test('the home module stretches from the pulled edge and releases on the settings spring', () => {
  const card = motion.slice(motion.indexOf('export struct PhoneHomeCard'), motion.indexOf('export struct PhoneEdgeStretch'));
  const resistance = motion.slice(motion.indexOf('function edgeStretch'), motion.indexOf('@Component', motion.indexOf('function edgeStretch')));
  const curve = {};
  const Card = runInNewContext(stripTypeScriptTypes(resistance + '\n(class Card {\n' +
    method(card,'drag') + '\n' + method(card,'release') + '\n})'), {settingsPageSpring:curve});
  for (const widthVp of [0, 275, 314, 360, 600]) {
    const module = Object.assign(new Card(), {widthVp, stretch:0, getUIContext:()=>({
      animateTo(options, change) { assert.equal(options.curve, curve); change(); }
    })});
    module.drag(40);
    if (!widthVp) {
      assert.equal(module.stretch,0);
      continue;
    }
    const small = module.stretch;
    assert.ok(small>0 && !module.rightEdge);
    module.drag(-40);
    assert.equal(module.stretch,small);
    assert.equal(module.rightEdge,true);
    // Android EdgeEffect damps a 2/3-width pull to about 2.66% at the
    // opposite edge. The center travels only half that distance.
    module.drag(widthVp * 2 / 3);
    assert.ok(module.stretch > 0.026 && module.stretch < 0.027);
    assert.equal(module.rightEdge,false);
    module.drag(-widthVp);
    const maximum = module.stretch;
    assert.ok(maximum > small && maximum <= 0.032);
    module.drag(-3 * widthVp);
    assert.equal(module.stretch,maximum);
    module.release();
    assert.equal(module.stretch,0);
    assert.equal(module.rightEdge,true);
  }
  assert.match(card,/scale\(\{ x: 1 \+ this.stretch, y: 1, centerX: this.rightEdge \? '100%' : '0%'/);
  assert.doesNotMatch(card,/\.translate\(/);
  assert.match(card,/PanDirection\.Horizontal/);
  assert.match(card,/onActionCancel\(\(\) => this\.release\(\)/);
});

test('shortcuts scroll first, then stretch the rounded module only by the unconsumed pull', () => {
  const card = motion.slice(motion.indexOf('export struct PhoneHomeCard'), motion.indexOf('export struct PhoneEdgeStretch'));
  const resistance = motion.slice(motion.indexOf('function edgeStretch'), motion.indexOf('@Component', motion.indexOf('function edgeStretch')));
  const Card = runInNewContext(stripTypeScriptTypes(resistance + '\n(class Card {\n' +
    method(card,'drag') + '\n' + method(card,'release') + '\n})'), {settingsPageSpring:{}});
  let pos = 90;
  const tile = Object.assign(new Card(), {widthVp: 360, startOffset: 90, overflow: true,
    scroller: { offset: () => pos === undefined ? undefined : {xOffset:pos}, isAtEnd: () => pos === 240 },
    getUIContext: () => ({animateTo(_options, change) { change(); }}) });
  tile.drag(30);
  assert.equal(tile.stretch, 0);
  pos = 0;
  tile.drag(90);
  assert.equal(tile.stretch, 0);
  tile.drag(125);
  const stretch = tile.stretch;
  assert.ok(stretch > 0 && !tile.rightEdge);
  tile.drag(100);
  assert.ok(tile.stretch > 0 && tile.stretch < stretch);
  pos = 20;
  tile.drag(70);
  assert.equal(tile.stretch, 0);
  pos = 240;
  tile.drag(-185);
  assert.equal(tile.stretch, stretch);
  assert.equal(tile.rightEdge, true);
  pos = undefined;
  tile.drag(-190);
  assert.equal(tile.stretch, 0);
  tile.overflow = false;
  tile.drag(-35);
  assert.equal(tile.stretch, stretch);
  tile.release();
  assert.equal(tile.stretch, 0);
  const row = browser.slice(browser.indexOf('  shortcutRow() {'), browser.indexOf('  homeContent() {'));
  assert.match(row, /PhoneHomeCard\(.*\) \{\s*Scroll\(this.shortcutScroller\)/);
  assert.match(row, /edgeEffect\(EdgeEffect.None\)/);
  assert.doesNotMatch(row, /EdgeEffect.Spring/);
  assert.match(card, /parallelGesture/);
  assert.match(row, /ResponseType.LongPress/);
  assert.match(row, /width\(this.shortcutLayout\(\).width\)/);
  assert.match(browser, /visibleShortcuts && this.windowWidth > 0 && this.windowHeight > 0/);
});

test('help uses settings surfaces in either route and its shared heading and groups', () => {
  const help = read('PhoneHelp');
  assert.match(help,/PreferenceGroup\(\)/);
  assert.match(help,/PreferenceHeading\(/);
  assert.match(help,/backgroundColor\(this.colors.ntp\)/);
  assert.match(help,/backgroundColor\(this.colors.module\)/);
  assert.match(help,/maxWidth: WIDE_CONTENT_WIDTH/);
  const Scenes = runInNewContext(stripTypeScriptTypes('(class Scenes {\n' +
    method(browser,'secondarySurface') + '\n' + method(browser,'bottomSurface') + '\n})'));
  const scene = Object.assign(new Scenes(), {colors:{ntp:'surface'}, library:'帮助和反馈'});
  assert.equal(scene.secondarySurface(scene.library), 'surface');
  assert.equal(scene.bottomSurface(), 'surface');
});
