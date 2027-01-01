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

test('address input and site host rules are shared by the address bar icon and private submit paths', () => {
  assert.equal(layout.addressDestination('https://example.com/a?q=1'), 'https://example.com/a?q=1');
  assert.equal(layout.addressDestination('example.com/x'), 'https://example.com/x');
  assert.equal(layout.addressDestination('localhost:8080'), 'https://localhost:8080');
  assert.equal(layout.addressDestination('[::1]:8080'), 'https://[::1]:8080');
  assert.equal(layout.addressDestination('hello world'), '');
  assert.equal(layout.addressDestination('example'), '');
  assert.equal(layout.addressDestination('site:example.com'), '');
  assert.equal(layout.siteHost('https://www.Example.com:8443/x'), 'example.com:8443');
  assert.equal(layout.siteHost('http://user@www.example.org/'), 'example.org');
  assert.equal(layout.siteHost('example.com'), '');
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

test('bookmark navigation spans the tab and applies the gutter once inside each page', () => {
  const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
  const library = readFileSync(new URL('../ets/PhoneLibrary.ets', import.meta.url), 'utf8');
  const tab = browser.slice(browser.indexOf('  nativePage(tab:'), browser.indexOf('  paintPlayer('));
  const outer = tab.match(/\.padding\(([\s\S]*?)\)\s*\.backgroundColor/)[1];
  const inner = browser.match(/PhoneLibrary\(\{\s*sideInset: (.+),/)[1];
  const insets = new Function('scene', 'tabId', 'nativePageInset', `return [${outer}, ${inner}]`);
  assert.match(library, /PhoneLibraryPage\(\{[^}]*sideInset:\s*this.sideInset/);
  assert.match(library, /\.padding\(\{top:this.topInset, left:this.sideInset, right:this.sideInset\}\)/);
  for (const windowWidth of [360, 599, 600, 710, 1024]) {
    const sides = layout.nativePageInset(windowWidth, false);
    const measure = (scene, id) => insets.call({windowWidth}, scene, id, layout.nativePageInset);
    assert.deepEqual(measure('bookmarks', 7), [0, sides]);
    assert.deepEqual(measure('bookmarks', -1), [0, 0]);
    assert.deepEqual(measure('history', 7), [{left:sides, right:sides}, 0]);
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

test('overview uses the measured bottom toolbar boundary including gesture space exactly once', () => {
  const host = { x: 4, y: 39, width: 346, height: 743 };
  const page = layout.tabPageBounds(host, 698.25, 56, 28, true, true);
  assert.deepEqual(page, { x: 4, y: 39, width: 346, height: 659.25, bottomControls: 83.75 });
  assert.equal(page.y + page.height + page.bottomControls, host.y + host.height);
  assert.equal(layout.tabPageBounds(host, 39, 56, 28, true, true), undefined);
});

test('switching between home and web in the grid targets the selected toolbar edge', () => {
  const host = { x: 0, y: 0, width: 360, height: 800 };
  const home = layout.tabPageBounds(host, 0, 56, 24, false, false);
  const web = layout.tabPageBounds(host, 720, 56, 24, true, true);
  assert.deepEqual(home, { ...host, y: 56, height: 744, bottomControls: 0 });
  assert.deepEqual(web, { ...host, height: 720, bottomControls: 80 });
  assert.deepEqual(layout.tabPageBounds(host, 0, 56, 24, false, true), web);
  assert.deepEqual(layout.tabPageBounds(host, 720, 56, 24, true, false), home);
});

test('overview waits for the last row to scroll into the grid before shrinking', () => {
  const before = { x: 577, y: 2054, width: 441, height: 519 };
  const after = { ...before, y: 1776 };
  assert.equal(layout.tabTargetVisible(before.y, before.height, 470, 1974), false);
  assert.equal(layout.tabTargetVisible(after.y, after.height, 470, 1974), true);
  assert.equal(layout.sameTabBounds(before, after), false);
  assert.equal(layout.sameTabBounds(after, { ...after }), true);
  assert.equal(layout.sameTabBounds(after, { ...after, x: 62 }), false);
  assert.equal(layout.sameTabBounds(after, { ...after, width: 486 }), false);
  assert.equal(layout.sameTabBounds(undefined, undefined), false);
});

test('overview checks grid clipping in window coordinates, including short windows', () => {
  assert.equal(layout.tabTargetVisible(120, 210, 140, 700), false);
  assert.equal(layout.tabTargetVisible(140, 210, 140, 700), true);
  assert.equal(layout.tabTargetVisible(630.5, 210, 140, 700), true);
  assert.equal(layout.tabTargetVisible(720, 210, 140, 700), false);
  assert.equal(layout.tabTargetVisible(120, 320, 140, 230), true);
  assert.equal(layout.tabTargetVisible(140, 320, 140, 0), false);
  assert.equal(layout.tabTargetVisible(140, 0, 140, 230), false);
});

test('crowded strips scroll instead of shrinking selected tabs below their controls', () => {
  assert.equal(layout.stripTabWidth(600, 1), 237);
  assert.equal(layout.stripTabWidth(600, 4), 150);
  assert.equal(layout.stripTabWidth(600, 30), 80);
  assert.equal(layout.showTabClose(80, true), true);
  assert.equal(layout.showTabClose(127, false), false);
  assert.equal(layout.showTabClose(128, false), true);
});

test('strip reordering crosses the overlap threshold in both directions without chattering', () => {
  for (const pitch of [80, 103.5, 237]) {
    for (const direction of [-1, 1]) {
      const move = (current, distance) => layout.stripDropIndex(3, current, 7, pitch, direction * distance * pitch);
      assert.equal(move(3, .52), 3);
      assert.equal(move(3, .54), 3 + direction);
      assert.equal(move(3 + direction, .49), 3 + direction);
      assert.equal(move(3 + direction, .46), 3);
      assert.equal(move(3, 1.8), 3 + 2 * direction);
      assert.equal(move(3, 100), 3 + 3 * direction);
    }
  }
  assert.equal(layout.stripDropIndex(0, 0, 1, 80, 101), 0);
  assert.equal(layout.stripDropIndex(1, 1, 4, 0, -101), 1);
});

test('edge scrolling ramps symmetrically and stops away from the edges', () => {
  for (const width of [300, 600, 840]) {
    for (const [distance, speed] of [[-1, 1000], [18, 1000], [52.9, 500], [88, 0], [140, 0]]) {
      assert(Math.abs(layout.stripEdgeVelocity(distance, width) + speed) < 1e-8);
      assert(Math.abs(layout.stripEdgeVelocity(width - distance, width) - speed) < 1e-8);
    }
  }
  assert.equal(layout.stripEdgeVelocity(0, 0), 0);
});

test('NTP logo, search, actions, tiles, resume card and Discover share a centered column', () => {
  const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
  const start = browser.indexOf('  homeContent() {');
  const end = browser.indexOf("}.id('phoneNtpPrimary').width(this.ntpSearchWidth())", start);
  assert.ok(start >= 0 && end > start);
  const column = browser.slice(start, end);
  for (const module of ['phoneNtpLogo', 'this.homeSearchBox()', 'phoneNtpActions', 'this.shortcutRow()',
    'PhoneHomeCard()', 'PhoneDiscover(']) {
    assert.ok(column.includes(module), module);
  }
  const discover = readFileSync(new URL('../ets/PhoneDiscover.ets', import.meta.url), 'utf8');
  assert.match(discover, /\.id\('phoneDiscover'\)\.width\('100%'\)/);
  for (const [tablet, width, outer, modules] of [
    [false, 360, 328, 328],
    [true, 411, 379, 379],
    [true, 599, 567, 567],
    [true, 600, 456, 400],
    [true, 707, 563, 507],
    [true, 773, 629, 573],
    [true, 800, 656, 600],
    [true, 984, 840, 680],
    [true, 1000, 840, 680],
    [true, 1200, 840, 680],
    [true, 1280, 880, 680],
    [true, 1600, 1200, 680],
    [true, 1920, 1200, 680],
  ]) {
    const side = layout.homeSideInset(tablet, width, 0);
    assert.equal(width - 2 * side, outer);
    assert.equal(layout.homeSearchWidth(tablet, width, side), modules);
  }
  assert.equal(layout.twoColumnFeed(true, 699), false);
  assert.equal(layout.twoColumnFeed(true, 700), true);
  assert.equal(layout.twoColumnFeed(false, 900), false);
});

test('phone shortcuts keep the Android pitch, 48 dp disks and a hint of the next item', () => {
  for (const width of [280, 320, 321, 360, 393, 412, 480, 598]) {
    const column = width - 32;
    const tile = width <= 320 ? 64 : 80;
    const row = layout.homeTileLayout(false, false, width, 820, column, 8);
    const pitch = row.width + row.gap;
    assert.equal(row.edge + row.width / 2, 12 + tile / 2);
    assert.equal(row.width - 2 * row.inset, tile - 8);
    assert.equal(pitch, Math.max(tile - 4, (column - 12 - tile / 2) / 4));
    assert.ok(row.overflow);
    assert.ok(row.gap >= 0 && row.inset >= 2);
  }
  const flat = layout.homeTileLayout(false, true, 720, 320, 380, 6);
  assert.deepEqual([flat.width, flat.edge, flat.gap], [64, 16, 16]);
  const wide = layout.homeTileLayout(false, true, 780, 340, 520, 4);
  assert.deepEqual([wide.width, wide.edge, wide.gap, wide.overflow], [80, 16, 16, false]);
  for (const count of [1, 5, 6, 7, 12]) {
    const row = layout.homeTileLayout(true, false, 707, 773, 507, count);
    assert.equal(row.width, 64);
    assert.equal(row.gap, 16);
    assert.equal(row.overflow, count >= 7);
    assert.equal(row.edge, layout.homeTileEdge(507, count));
  }
});

test('Discover has an inset thumbnail on only the first story and rounded, inset large photos', () => {
  const feed = readFileSync(new URL('../ets/PhoneDiscover.ets', import.meta.url), 'utf8');
  assert.match(feed, /compact: index === 0 && lane === 0/);
  assert.match(feed, /width\(104\).height\(72\)/);
  assert.match(feed, /aspectRatio\(16 \/ 9\)/);
  assert.equal((feed.match(/\.borderRadius\(16\)/g) || []).length, 2);
  assert.match(feed, /padding\(\{ left: 16, right: 16, top: 16 \}\)/);
  assert.match(feed, /if \(this.separator\) \{\s*Divider/);
  assert.match(feed, /this.card.title \|\| this.card.displayUrl \|\| this.card.source/);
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

test('internal locations keep their scheme, page name and fragment on both toolbars', () => {
  for (const [url, display] of [
    ['chrome://version/', 'chrome://version'],
    ['chrome://flags/#enable-test', 'chrome://flags/#enable-test'],
    ['chrome://settings/appearance', 'chrome://settings/appearance'],
    ['chrome://history/', 'chrome://history'],
    ['about:blank', 'about:blank']
  ]) {
    assert.equal(layout.internalAddressLabel(url), display);
    assert.deepEqual(layout.tabletLocation(url), {origin: display, rest: ''});
  }
});

test('only native pages bypass the engine address classifier', () => {
  for (const [url, expected] of [
    ['about:settings/privacy', 'chrome://settings/privacy'],
    ['CHROME://History', 'chrome://history/'],
    ['chrome:bookmarks', 'chrome://bookmarks/'],
    ['chrome://downloads/', 'chrome://downloads/'],
    ['chrome://recent-tabs', 'chrome://recent-tabs/'],
    ['chrome://newtab', 'about:blank#newtab'],
    ['chrome-native://newtab/', 'about:blank#newtab'],
    ['chrome-native://settings/content', 'chrome://settings/content'],
    ['chrome-native://downloads/', 'chrome://downloads/'],
    ['chrome-native://bookmarks/', 'chrome://bookmarks/'],
    ['chrome-native://history/', 'chrome://history/'],
    ['chrome-native://recent-tabs/', 'chrome://recent-tabs/'],
    ['chrome://new-tab-page/?source=test', 'about:blank#newtab'],
    ['chrome://new-tab-page-third-party/', 'about:blank#newtab'],
    ['chrome://password-manager/', 'chrome://settings/passwords'],
    ['about:password-manager/passwords?search=example#id', 'chrome://settings/passwords'],
    ['chrome://help', 'chrome://settings/help']
  ]) {
    assert.equal(layout.nativeAddress(url), expected);
  }
  for (const url of ['chrome://flags/#enable-test', 'chrome://version', 'chrome://gpu', 'about:blank',
    'about:version', 'chrome://not-installed', 'chrome://history@example.org', 'chrome-untrusted://settings',
    'chrome://extensions/shortcuts', 'about:extensions', 'chrome://extensions/?id=test',
    'chrome-native://extensions/', 'chrome-native://flags/', 'chrome-native://settings:99/',
    'chrome-native://history@evil/', 'chrome-native://help', 'chrome-native:downloads',
    'chrome://password-manager-internals', 'chrome://password-manager:443', 'chrome://password-manager@evil',
    'https://example.org/?next=chrome://settings', 'chrome://settings.evil', 'chrome://settings:999']) {
    assert.equal(layout.nativeAddress(url), '');
  }
});

test('settings deep links use mobile panes and distinguish unknown paths from the root', () => {
  for (const [path, expected] of [['', ''], ['/', ''], ['/privacy/', '隐私与安全'],
    ['/languages?from=menu', '语言'], ['/siteTesting', 'unsupported'],
    ['/syncSetup/advanced', '账号'], ['/content/all#sites', '所有网站'],
    ['/content/requestDesktopSite', 'site/desktop'], ['/content/desktopSite', 'site/desktop'],
    ['/content/javaScriptOptimizer', 'site/optimizer'], ['/content/zoomlevels', '缩放'],
    ['/content/sitedata', 'site/siteData'], ['/content/storage', '已存储的数据'],
    ['/content/autoDarkWebContent', 'site/darkWeb'], ['/content/storageAccess', 'site/storageAccess'],
    ['/clearBrowserData', '删除浏览数据'], ['/help', '关于 Chromium']]) {
    assert.equal(layout.settingsAddressPage(layout.nativeAddress('chrome://settings' + path)), expected);
  }
});

test('the native menu clears the selected line and the popup keeps its original edge', () => {
  // Measured 125 px menu on the 3.125 px/vp phone. Its centre was at the
  // first line of the selection instead of above it.
  const scale = 3.125;
  const start = 1361 / scale;
  const end = 1536 / scale;
  const menu = layout.selectionMenuPlacement(start, end, 296 / scale, 760, 40);
  assert.equal(menu.below, false);
  assert.equal(menu.edge, start);
  assert.equal(Math.round((menu.center + 20) * scale), 1336);
  assert.equal(start - (menu.center + 20), 8);
});

test('the gap scales with display density without growing with text size', () => {
  for (const density of [1, 1.5, 2, 2.625, 3.125, 4]) {
    const viewport = 1600 / density;
    const start = 900 / density;
    const end = 340 / density;
    for (const height of [40, 47, 54, 68]) {
      const above = layout.selectionMenuPlacement(start, start + 40, 80, viewport, height);
      const below = layout.selectionMenuPlacement(48, end, 40, viewport, height);
      assert.equal(900 - Math.round((above.center + height / 2) * density), 8 * density);
      assert.equal(Math.round((below.center - height / 2) * density) - 340, 8 * density);
    }
  }
});

test('selection placement respects the toolbar, handles, font scaling and visible space', () => {
  // The bottom includes the handles, even for a multiline selection.
  assert.deepEqual(layout.selectionMenuPlacement(145, 219, 125, 640, 54),
    {below:true, edge:219, center:254});
  // Exact fit above the selection. A lower toolbar or keyboard limits space below.
  assert.deepEqual(layout.selectionMenuPlacement(88, 198, 40, 213, 40),
    {below:false, edge:88, center:60});
  // Both spaces are tight. Give up some margin before overlapping text.
  assert.deepEqual(layout.selectionMenuPlacement(85, 130, 40, 149, 40),
    {below:false, edge:85, center:60});
  assert.deepEqual(layout.selectionMenuPlacement(2, 70, 0, 114, 40),
    {below:true, edge:70, center:94});
});
