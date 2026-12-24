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
  const src = ['refreshHome', 'endHomePull', 'pullingHome', 'canShowDiscover',
    'requestDiscover', 'receiveDiscover', 'cancelDiscover'].map(key => method(browser, key)).join('\n');
  const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' + src + '\n})'), {
    nextDiscoverRequest: 0, setTimeout(fn, delay) { timers.set(delay, fn); return delay; },
    clearTimeout(timer) { timers.delete(timer); }
  });
  const page = Object.assign(new Browser(), {
    activeId: 3, pageVisible: true, showStartPage: true, homePullTab: -1, homePullRequest: 0,
    selectedEngineId: 'g', homeProvider: { google: true }, account: { status: 'ready' },
    discoverEnabled: false, discoverRequest: 0, discoverNext: 0, discoverCards: [],
    send(...args) { sent.push(args); }, refreshHomePreview() {}
  }, overrides);
  const tick = delay => { const fn = timers.get(delay); timers.delete(delay); fn(); };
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
