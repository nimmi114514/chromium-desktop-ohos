// Run with Node 22.13+ using node --test phone/tests/layout.mjs
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneLayout.ets', import.meta.url), 'utf8');
const layout = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(source)));

test('new, closing and restored tabs keep their neighbours and animate only the width delta', () => {
  const slots = (ids, width) => ids.map(id => ({id, width}));
  const two = slots([1, 3], 237);
  const three = slots([1, 2, 3], 180);
  const inserted = layout.stripMotion(two, three);
  assert.deepEqual(inserted.start, [two[0], {id:2, width:0}, two[1]]);
  assert.deepEqual(inserted.end, three);
  const closed = layout.stripMotion(three, two);
  assert.deepEqual(closed.start, three);
  assert.deepEqual(closed.end, inserted.start);
  assert.deepEqual(layout.stripMotion(closed.end, three), inserted);
  const rapid = layout.stripMotion(closed.end, slots([3, 4], 237));
  assert.deepEqual(rapid.start, [...closed.end, {id:4, width:0}]);
  assert.deepEqual(rapid.end, [...slots([1, 2], 0), ...slots([3, 4], 237)]);
  assert.deepEqual(layout.stripMotion(rapid.end, three).end, [...three, {id:4, width:0}]);
});

test('strip reveals the selected tab with minimal scrolling after creation and removal', () => {
  assert.equal(layout.stripScrollTarget(0, 480, 80, 6, 9), 80);
  assert.equal(layout.stripScrollTarget(240, 480, 80, 1, 9), 80);
  assert.equal(layout.stripScrollTarget(120, 480, 80, 3, 9), 120);
  assert.equal(layout.stripScrollTarget(240, 480, 80, 6, 7), 80);
  assert.equal(layout.stripScrollTarget(240, 480, 160, 1, 3), 0);
});

test('tablet toolbar reserves the location bar and gives the account button priority over reload', () => {
  const buttons = (w, priv = false) => layout.tabletToolbar(w, true, true, priv, true);
  assert.deepEqual(buttons(448), {back:true, shortcut:true, account:true, reload:false,
    forward:false, home:false, bookmark:false});
  assert.equal(buttons(600).bookmark, false);
  assert.equal(buttons(640).bookmark, true);
  assert.equal(buttons(600, true).bookmark, true);
  assert.equal(buttons(1220, true).account, false);
  assert.equal(layout.tabletToolbar(600, true, false, false, true).bookmark, true);
  assert.equal(layout.tabletToolbar(600, true, false, false, false).account, true);
  for (let width = 304; width <= 1400; ++width) {
    const occupied = Object.values(buttons(width)).filter(Boolean).length * 48;
    assert.ok(width - 104 - occupied >= 200);
  }
});

test('tablet location text keeps the host and port separate from the deemphasized path', () => {
  for (const [url, origin, rest] of [
    ['https://www.example.org/', 'example.org', ''],
    ['https://login.example.org:8443/a?q=test#b', 'login.example.org:8443', '/a?q=test#b'],
    ['http://[::1]:8080/', '[::1]:8080', ''],
    ['https://www.example.org@actual.test/?@other.example', 'actual.test', '/?@other.example'],
    ['chrome://downloads/', 'chrome://downloads', ''],
    ['about:blank', 'about:blank', '']
  ]) {
    assert.deepEqual(layout.tabletLocation(url), {origin, rest});
  }
});

test('native pages keep Android list widths and remain usable in split screen', () => {
  for (const [width, list, recent] of [
    [320, 320, 320], [550, 550, 550], [599, 599, 550], [600, 568, 550],
    [620, 588, 550], [632, 600, 550], [849, 600, 550], [1440, 600, 550]
  ]) {
    assert.equal(width - 2 * layout.nativePageInset(width, false), list);
    assert.equal(width - 2 * layout.nativePageInset(width, true), recent);
  }
});

test('native tab allowlist keeps private history separate and excludes modal destinations', () => {
  for (const [url, normal, incognito] of [
    ['chrome://history/', 'history', 'privateHistory'],
    ['chrome://bookmarks/', 'bookmarks', 'bookmarks'],
    ['chrome://downloads/', 'downloads', 'downloads'],
    ['chrome://recent-tabs/', '最近打开的标签页', ''],
    ['chrome://settings/', '', ''], ['chrome://newtab/', '', ''],
    ['https://example.org/chrome://history/', '', ''], ['chrome://history.example.org/', '', '']
  ]) {
    assert.equal(layout.nativeTabScene(url, false), normal);
    assert.equal(layout.nativeTabScene(url, true), incognito);
  }
});

test('screen class is density adjusted and independent of rotation', () => {
  for (const density of [1, 1.5, 2, 2.625, 3, 3.125, 4]) {
    for (const short of [320, 411, 599, 600, 707, 960]) {
      const x = Math.round(short * density);
      const y = Math.round(1280 * density);
      assert.equal(layout.tabletDisplay(x, y, density), short >= 600);
      assert.equal(layout.tabletDisplay(y, x, density), short >= 600);
    }
  }
  assert.equal(layout.tabletDisplay(1199, 2200, 2), true); // Chromium rounds dp.
});

test('window width controls strip, overview and settings independently', () => {
  for (const [tablet, width, strip, spans, split] of [
    [false, 360, false, 2, false],
    [false, 800, false, 3, false],
    [true, 411, false, 2, false],
    [true, 412, true, 2, false],
    [true, 599, true, 2, false],
    [true, 600, true, 3, false],
    [true, 799, true, 3, false],
    [true, 800, true, 4, false],
    [true, 839, true, 4, false],
    [true, 840, true, 4, true],
  ]) {
    assert.equal(layout.showStrip(tablet, width), strip);
    assert.equal(layout.tabColumns(tablet, width).split(' ').length, spans);
    assert.equal(layout.splitSettings(width), split);
  }
});

test('crowded strips scroll instead of shrinking selected tabs below their controls', () => {
  assert.equal(layout.stripTabWidth(600, 1), 237);
  assert.equal(layout.stripTabWidth(600, 4), 150);
  assert.equal(layout.stripTabWidth(600, 30), 80);
  assert.equal(layout.showTabClose(80, true), true);
  assert.equal(layout.showTabClose(127, false), false);
  assert.equal(layout.showTabClose(128, false), true);
});

test('NTP keeps the search and action row inside the centered feed', () => {
  for (const [tablet, width, feed, search] of [
    [false, 360, 328, 328],
    [true, 411, 379, 379],
    [true, 599, 567, 567],
    [true, 600, 456, 400],
    [true, 707, 563, 507],
    [true, 773, 629, 573],
    [true, 984, 840, 680],
    [true, 1200, 840, 680],
    [true, 1280, 880, 680],
    [true, 1600, 1200, 680],
    [true, 1920, 1200, 680],
  ]) {
    const side = layout.homeSideInset(tablet, width, 0);
    assert.equal(width - 2 * side, feed);
    assert.equal(layout.homeSearchWidth(tablet, width, side), search);
  }
  assert.equal(layout.twoColumnFeed(true, 699), false);
  assert.equal(layout.twoColumnFeed(true, 700), true);
  assert.equal(layout.twoColumnFeed(false, 900), false);
});

test('tiles center when they fit, then keep scrollable side padding', () => {
  for (const width of [320, 456, 563, 629, 840, 1200]) {
    for (let n = 1; n <= 20; ++n) {
      const edge = layout.homeTileEdge(width, n);
      const row = n * 64 + (n - 1) * 16;
      assert.equal(edge * 2 + row, Math.max(width, row + 40));
    }
  }
});

test('tablet NTP fades the search box before it scrolls into the toolbar', () => {
  const top = 56 + 64 + 72 + 20;
  const start = top - layout.STRIP_HEIGHT - 60;
  for (const [offset, alpha] of [[0, 1], [start, 1], [start + 12.8, 0.5], [start + 25.6, 0], [1000, 0]]) {
    assert(Math.abs(layout.homeHeaderAlpha(offset, top, layout.STRIP_HEIGHT) - alpha) < 1e-9);
  }
});

test('focused address bar is full width only on phones and narrow windows', () => {
  assert.deepEqual(layout.omniboxBounds(false, 780, 70, 500), { left: 0, width: 780 });
  assert.deepEqual(layout.omniboxBounds(true, 599, 60, 400), { left: 0, width: 599 });
  assert.deepEqual(layout.omniboxBounds(true, 707, 194, 365), { left: 124.5, width: 504 });
  assert.deepEqual(layout.omniboxBounds(true, 960, 190, 600), { left: 172, width: 616 });
  assert.deepEqual(layout.omniboxBounds(true, 600, 194, 300), { left: 92, width: 504 });
  for (let w = 320; w <= 1920; ++w) {
    for (const large of [false, true]) {
      const side = layout.homeSideInset(large, w, 0);
      const box = layout.homeSearchWidth(large, w, side);
      assert(box > 0 && box <= Math.min(680, w - 2 * side));
      const panel = layout.omniboxBounds(large, w, 194, w - 342);
      assert(panel.left >= 0 && panel.width + panel.left <= w);
    }
  }
});
