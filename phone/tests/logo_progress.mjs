import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneDoodle.ets', import.meta.url), 'utf8');
const { LogoProgress } = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(source)));

// Drive the actual NTP request handlers without changing network settings on a device.
const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['requestProviderLogo', 'resetDoodle', 'receiveDoodle', 'hasLogoArea',
  'waitingForLogo', 'ntpLogoHeight'].map(name => {
  const begin = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', begin);
  assert.ok(begin >= 0 && end > begin, name);
  return browser.slice(begin, end + 4);
});
const layout = readFileSync(new URL('../ets/PhoneLayout.ets', import.meta.url), 'utf8');
const { WIDE_CONTENT_WIDTH } = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(layout)));
const Home = Function('WIDE_CONTENT_WIDTH', stripTypeScriptTypes('let nextDoodleRequest = 0; class Home {\n' +
  methods.join('\n') + '\n}') + '\nreturn Home;')(WIDE_CONTENT_WIDTH);

function home(t) {
  t.mock.timers.enable({ apis: ['setTimeout', 'Date'] });
  const page = Object.assign(new Home(), {
    activeId: 1, pageVisible: true, showStartPage: true, selectedEngineId: 'bing',
    homeProvider: { google: false, hasLogo: true }, showingLogoProgress: false,
    send() {}, refreshHomePreview() {}
  });
  page.logoProgress = new LogoProgress(visible => { page.showingLogoProgress = visible; });
  page.resetDoodle();
  page.requestProviderLogo();
  return page;
}

function heights(page) {
  return [false, true, true].map((largeScreen, i) => {
    page.largeScreen = largeScreen;
    page.windowWidth = [360, 500, 740][i];
    return page.ntpLogoHeight();
  });
}

test('Bing keeps the search box in place from request through spinner and logo', t => {
  const page = home(t);
  assert.equal(page.waitingForLogo(), true);
  assert.equal(page.showingLogoProgress, false);
  const before = heights(page);
  t.mock.timers.tick(500);
  assert.equal(page.hasLogoArea(), true);
  assert.equal(page.showingLogoProgress, true);
  assert.deepEqual(heights(page), before);
  page.receiveDoodle({ request: page.doodleRequest, status: 'fresh', light: 'bing-logo' });
  assert.equal(page.waitingForLogo(), true);
  t.mock.timers.tick(500);
  assert.equal(page.waitingForLogo(), false);
  assert.deepEqual(heights(page), before);
  assert.equal(page.doodle.light, 'bing-logo');
});

test('a terminal failure collapses the placeholder and a new tab can retry', t => {
  const page = home(t);
  t.mock.timers.tick(500);
  page.receiveDoodle({ request: page.doodleRequest, status: 'failed' });
  assert.equal(page.waitingForLogo(), false);
  assert.equal(page.hasLogoArea(), false);
  page.activeId++;
  page.requestProviderLogo();
  t.mock.timers.tick(500);
  assert.equal(page.showingLogoProgress, true);
});

test('switching to Google drops the pending Bing result and keeps the bundled logo', t => {
  const page = home(t);
  const old = page.doodleRequest;
  t.mock.timers.tick(500);
  page.resetDoodle();
  page.selectedEngineId = 'google';
  page.homeProvider.google = true;
  page.requestProviderLogo();
  page.receiveDoodle({ request: old, status: 'fresh', light: 'bing-logo' });
  t.mock.timers.tick(3000);
  assert.equal(page.hasLogoArea(), true);
  assert.equal(page.waitingForLogo(), false);
  assert.equal(page.doodle.light, undefined);
});

function fixture(t) {
  t.mock.timers.enable({ apis: ['setTimeout', 'Date'] });
  const events = [];
  const progress = new LogoProgress(visible => events.push([Date.now(), visible]));
  return { progress, events, tick: ms => t.mock.timers.tick(ms) };
}

test('manual logo revalidation joins pending work and accepts fresh expiry without replacing the image', t => {
  const page = home(t);
  page.homeProvider.google = true;
  page.receiveDoodle({request:page.doodleRequest, status:'fresh', light:'image', expires:1000});
  page.requestProviderLogo(true);
  const request = page.doodleRequest;
  assert.ok(request > 0);
  page.requestProviderLogo(true);
  assert.equal(page.doodleRequest, request);
  page.receiveDoodle({request, status:'unchanged', expires:9000000});
  assert.equal(page.doodleValidUntil, 3600000);
  assert.equal(page.doodle.light, 'image');
  assert.equal(page.doodleRequest, 0);
  page.requestProviderLogo(true);
  page.receiveDoodle({request:page.doodleRequest, status:'empty'});
  assert.equal(page.doodle.light, undefined);
  assert.equal(page.doodleValidUntil, 0);
  assert.equal(page.hasLogoArea(), true);
});

test('logo cache hit cancels the spinner even when a fresh reply comes later', t => {
  const { progress, events, tick } = fixture(t);
  progress.start();
  tick(499);
  progress.finish();
  tick(2000);
  progress.finish();
  assert.deepEqual(events, []);
});

test('slow logo shows after 500 ms and keeps spinning until the result arrives', t => {
  const { progress, events, tick } = fixture(t);
  progress.start();
  tick(499);
  assert.deepEqual(events, []);
  tick(1);
  tick(3000);
  assert.deepEqual(events, [[500, true]]);
  progress.finish();
  assert.deepEqual(events, [[500, true], [3500, false]]);
});

test('a late cached logo and revalidation share one minimum display interval', t => {
  const { progress, events, tick } = fixture(t);
  progress.start();
  tick(500);
  tick(15);
  progress.finish();
  tick(484);
  progress.finish();
  assert.deepEqual(events, [[500, true]]);
  tick(1);
  assert.deepEqual(events, [[500, true], [1000, false]]);
});

test('engine changes and failures cancel both show and hide timers', t => {
  const { progress, events, tick } = fixture(t);
  progress.start();
  tick(250);
  progress.start();
  tick(500);
  progress.finish();
  tick(10);
  progress.start();
  tick(500);
  progress.cancel();
  tick(2000);
  assert.deepEqual(events, [[750, true], [760, false], [1260, true], [1260, false]]);
});
