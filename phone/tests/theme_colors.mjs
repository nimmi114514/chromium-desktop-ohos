// Run with Node 22.13+ using node --test phone/tests/theme_colors.mjs
import { strict as assert } from 'node:assert';
import { readFileSync, readdirSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneThemeColors.ets', import.meta.url), 'utf8');
const theme = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(source)));
const roles = {onAccent:'#FFFFFF',container:'#FFDCCC',onContainer:'#351000',outline:'#8A7370',
  outlineVariant:'#DFC1BB',surface:'#FFF7F5',surfaceLow:'#FFF1ED',surfaceContainer:'#FFEBE6',
  surfaceHigh:'#FFE5E0',surfaceHighest:'#FBDAD6',disabled:'#907B78'};
const light = {...roles,toolbar:'#FFF8F8', field:'#F5E6EE', ink:'#211920', subtle:'#4F454A', accent:'#97461A'};
const dark = {...roles,toolbar:'#211920', field:'#3B3335', ink:'#F1E3E7', subtle:'#CEBFC4', accent:'#FFBDAA'};
const palette = {source:'day1', colors:{light, dark}};

test('restored wallpaper palette follows brightness and is not exposed in incognito', () => {
  const saved = theme.restorePalette(JSON.stringify(palette), 'day1');
  assert.deepEqual(theme.themeTints(saved, 'day1', false, false), light);
  assert.deepEqual(theme.themeTints(saved, 'day1', true, false), dark);
  assert.equal(theme.themeTints(saved, 'day1', true, true), undefined);
  assert.equal(theme.themeTints(saved, 'day2', true, false), undefined);
  assert.equal(theme.themeTints(saved, '', false, false), undefined);
});

test('reset, changed wallpaper and incomplete cache restore the default surfaces', () => {
  assert.equal(theme.restorePalette(JSON.stringify(palette), 'day2'), undefined);
  assert.equal(theme.restorePalette(JSON.stringify(palette), ''), undefined);
  for (const broken of ['bad', '{}', '{"source":"day1","colors":{}}',
      JSON.stringify({...palette, colors:{light, dark:{...dark, toolbar:'?'}}})]) {
    assert.equal(theme.restorePalette(broken, 'day1'), undefined);
  }
});

test('late daily wallpaper replies cannot overwrite a manual selection or a reset', () => {
  const requests = new theme.WallpaperRequest();
  const daily = requests.start('day2');
  assert.ok(daily > 0);
  assert.equal(requests.start('day2'), 0);
  const manual = requests.start('local');
  requests.finish(daily);
  assert.equal(requests.matches(daily, 'day2'), false);
  assert.equal(requests.matches(manual, 'local'), true);
  requests.clear();
  assert.equal(requests.matches(manual, 'local'), false);
  const retry = requests.start('local');
  assert.ok(retry > manual);
  assert.equal(requests.matches(manual, 'local'), false);
  requests.finish(retry);
  assert.ok(requests.start('local') > retry);
});

test('sample uses RGBA in either device byte order, omitting row padding', () => {
  const rgba = Uint8Array.of(7, 10, 60, 255, 200, 120, 80, 255);
  const bgra = Uint8Array.of(60, 10, 7, 255, 0, 0, 0, 0, 80, 120, 200, 255);
  assert.deepEqual(theme.packedWallpaper(rgba, 2, 1, 8, false), rgba);
  assert.deepEqual(theme.packedWallpaper(bgra, 1, 2, 8, true), rgba);
  assert.throws(() => theme.packedWallpaper(bgra, 2, 2, 8, false));
  assert.throws(() => theme.packedWallpaper(new Uint8Array(40400), 101, 100, 404, false));
});

test('incognito overview, normal overview and settings choose the correct theme independently of the active tab', () => {
  assert.equal(theme.privateTheme(true, true, false, false), false);
  assert.equal(theme.privateTheme(false, true, true, false), true);
  assert.equal(theme.privateTheme(true, false, false, true), false);
  assert.equal(theme.privateTheme(true, false, false, false), true);
  assert.equal(theme.privateTheme(false, false, true, false), false);
});

test('presets, local photos and refreshed images cannot reuse one another’s palette', () => {
  assert.equal(theme.themeSource('', ''), '');
  assert.equal(theme.themeSource('', 'blue'), 'preset:blue');
  assert.equal(theme.themeSource('wallpaper', 'blue'), 'wallpaper');
  const cached = JSON.stringify({source:'preset:blue', colors:palette.colors});
  assert.ok(theme.restorePalette(cached, 'preset:blue'));
  assert.equal(theme.restorePalette(cached, 'preset:green'), undefined);
  const old = {toolbar:light.toolbar, field:light.field, ink:light.ink, subtle:light.subtle, accent:light.accent};
  assert.equal(theme.restorePalette(JSON.stringify({source:'day1',colors:{light:old,dark:old}}), 'day1'), undefined);
});

test('every resource role is themed, with matching tabs, menus, selections, fields and system controls', () => {
  const resources = JSON.parse(readFileSync(new URL('../resources/base/element/phone_colors.json', import.meta.url)));
  const defaults = resources.color.map(c => c.name.replace('phone_', '').replace(/_(.)/g, (_,ch) => ch.toUpperCase()));
  for (const tints of [light, dark]) {
    const c = new theme.PhoneColors(tints, tints === dark);
    for (const key of defaults) { assert.match(c[key], /^#[0-9A-F]{6}$/, key); }
    assert.equal(c.toolbar, c.module);
    assert.equal(c.tabStrip, tints.surfaceHighest);
    assert.equal(c.field, tints.field);
    assert.equal(c.menu, tints === dark ? tints.surfaceHighest : tints.surface);
    assert.equal(c.ntp, tints === dark ? tints.surface : tints.surfaceContainer);
    assert.notEqual(c.menuTool, c.menu);
    assert.notEqual(c.menuToolDisabled, c.menuTool);
    assert.equal(c.selected, c.accent);
    assert.equal(c.arkTheme.colors.fontPrimary, c.ink);
    assert.equal(c.arkTheme.colors.brand, c.accent);
    assert.equal(c.menuIcon, c.subtle);
    assert.notEqual(c.menuIcon, c.menu);
    assert.notEqual(c.folderInk, c.folderTile);
  }
});

test('system menus tint the native surface without recoloring unrelated controls', () => {
  globalThis.AnchoredColorMode = {FOLLOW_TARGET: 1};
  globalThis.HapticFeedbackMode = {ENABLED: 2};
  try {
    for (const tints of [light, dark]) {
      const colors = new theme.PhoneColors(tints, tints === dark);
      const tap = theme.menuBlurOptions(colors);
      const hold = theme.menuBlurOptions(colors, true);
      assert.equal(tap.colorMode, AnchoredColorMode.FOLLOW_TARGET);
      assert.equal(tap.backgroundEffect.color, (tints === dark ? '#E6' : '#F2') + colors.menu.slice(1));
      assert.equal(tap.hapticFeedbackMode, undefined);
      assert.deepEqual(hold, {...tap, hapticFeedbackMode: HapticFeedbackMode.ENABLED});
      for (const key of ['interactiveHover', 'interactiveClick', 'interactivePressed']) {
        assert.equal(colors.arkTheme.colors[key], undefined);
      }
      // The caller may add placement or callbacks to an individual menu.
      hold.offset = {x: -16, y: 0};
      assert.equal(theme.menuBlurOptions(colors, true).offset, undefined);
    }
  } finally {
    delete globalThis.HapticFeedbackMode;
    delete globalThis.AnchoredColorMode;
  }
});

test('default and private menus retain platform colors and optional haptics', () => {
  globalThis.$r = name => ({name});
  globalThis.HapticFeedbackMode = {ENABLED: 2};
  try {
    for (const tints of [undefined, theme.themeTints(palette, 'day1', true, true)]) {
      const colors = new theme.PhoneColors(tints);
      assert.deepEqual(theme.menuBlurOptions(colors), {});
      assert.deepEqual(theme.menuBlurOptions(colors, true), {hapticFeedbackMode: HapticFeedbackMode.ENABLED});
    }
  } finally {
    delete globalThis.HapticFeedbackMode;
    delete globalThis.$r;
  }
});

test('default and private surfaces retain resource references for all original day/night roles', () => {
  globalThis.$r = name => ({name});
  try {
    const resources = JSON.parse(readFileSync(new URL('../resources/base/element/phone_colors.json', import.meta.url)));
    const fallback = new theme.PhoneColors(theme.themeTints(palette, 'day1', true, true), true);
    for (const item of resources.color) {
      const role = item.name.replace('phone_', '').replace(/_(.)/g, (_,ch) => ch.toUpperCase());
      assert.equal(fallback[role].name, 'app.color.' + item.name);
    }
    assert.equal(fallback.arkTheme, undefined);
    assert.equal(fallback.tabStrip, fallback.field);
  } finally { delete globalThis.$r; }
});

test('phone components share semantic colors in both layouts', () => {
  const dir = new URL('../ets/', import.meta.url);
  for (const f of readdirSync(dir).filter(f => f.endsWith('.ets') && f !== 'PhoneThemeColors.ets')) {
    const file = readFileSync(new URL(f, dir), 'utf8');
    assert.doesNotMatch(file, /app\.color\.phone_/, f);
    for (const component of file.matchAll(/(?:@Component|@CustomDialog)\s+(?:export )?struct (\w+) \{([\s\S]*?)\n\}/g)) {
      if (component[2].includes('this.colors.')) {
        assert.match(component[2], /\bcolors: PhoneColors/, component[1]);
      }
    }
  }
});

test('wallpaper samples fit the native payload, including large photos and narrow images', () => {
  for (const [w,h] of [[2160,3840],[4032,3024],[1,2],[1,4000],[8192,8192]]) {
    const {width,height} = theme.wallpaperSampleSize(w,h);
    assert.ok(width >= 1 && height >= 1 && width <= w && height <= h);
    const rgba = Buffer.alloc(width*height*4).toString('base64');
    assert.ok(JSON.stringify({id:2147483647,rgba}).length < 54000);
  }
  assert.deepEqual(theme.wallpaperSampleSize(4032,3024), {width:96,height:72});
  assert.throws(() => theme.wallpaperSampleSize(0, 24));
});

test('only an unsigned Google collection image is eligible for the small rendition', () => {
  const url='https://lh3.googleusercontent.com/collection/item';
  for (const suffix of ['', '=s2556-k-no-nd', '=w3840-h2160-p-k-no-nd-mv']) {
    assert.equal(theme.wallpaperThumbnail(url+suffix), url+'=s96-k-no-nd');
  }
  for (const other of ['file:///app/photo', 'https://googleusercontent.com.invalid/img',
      'http://lh3.googleusercontent.com/p', url+'?token=abc', url+'#image']) {
    assert.equal(theme.wallpaperThumbnail(other), '');
  }
});

// Exercise the real theme handlers with no Image node and a delayed native reply.
const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = browser.slice(browser.indexOf('  private resetWallpaperColors('),
  browser.indexOf('  private async readWallpaper('));
const handlers = stripTypeScriptTypes('class Browser {\n'+methods+'\n}');
const Browser = new Function('validWallpaperColors','util','setTimeout','clearTimeout','console',
  handlers + '\nreturn Browser;');
function session() {
  let timer, tick = 0;
  const Stub = Browser(theme.validWallpaperColors, {
    Base64Helper: class { async encodeToString(bytes) { return Buffer.from(bytes).toString('base64'); } }
  }, callback => { timer=callback; return ++tick; }, () => { timer=undefined; }, {info(){}});
  return Object.assign(new Stub(), {
    pageVisible:true, homeTheme:{}, widget:1, regularTabs:[{}], current:'day1', paletteRetries:0,
    paletteRequest:new theme.WallpaperRequest(), sent:[], expire:() => timer(),
    activeThemeSource(){return this.current;}, homeWallpaperSource(){return this.current;},
    async readWallpaper(){return Uint8Array.of(1,2,3,255);},
    send(action, data){assert.equal(action,'themePalette');this.sent.push(JSON.parse(data).id);}
  });
}

test('a daily refresh and a local replacement work without a mounted home image', async () => {
  const ui=session();
  ui.wallpaperPalette=palette;
  await ui.ensureThemeColors();
  assert.deepEqual(ui.sent,[1]); // Legacy palette is refreshed once.
  ui.resetWallpaperColors(true);
  ui.current='day2';
  assert.equal(ui.wallpaperPalette,undefined);
  assert.equal(theme.themeTints(undefined,ui.current,false,false,ui.previousWallpaperColors),light);
  assert.equal(theme.themeTints(undefined,ui.current,true,false,ui.previousWallpaperColors),dark);
  assert.equal(theme.themeTints(undefined,ui.current,false,true,ui.previousWallpaperColors),undefined);
  await ui.ensureThemeColors();
  ui.receivePalette(2, {light:dark, dark:light});
  ui.receivePalette(1, palette.colors);
  assert.equal(ui.wallpaperPalette.source,'day2');
  assert.equal(ui.previousWallpaperColors,undefined);
  assert.equal(ui.wallpaperPalette.colors.light.toolbar,dark.toolbar);
  ui.resetWallpaperColors(true);
  ui.current='file:///app/photo';
  await ui.ensureThemeColors();
  ui.receivePalette(3, palette.colors);
  const next=session();
  next.current=ui.current;
  next.wallpaperPalette=theme.restorePalette(ui.savedPalette,next.current);
  await next.ensureThemeColors();
  assert.deepEqual(next.sent,[]);
  assert.deepEqual(next.wallpaperPalette.colors,palette.colors);
  next.resetWallpaperColors();
  assert.equal(next.savedPalette,'');
  assert.equal(next.wallpaperPalette,undefined);
});

test('empty and missing replies release the request and allow bounded retries', async () => {
  const ui=session();
  await ui.ensureThemeColors();
  ui.receivePalette(1, {});
  ui.expire();
  await new Promise(setImmediate);
  ui.expire(); // No reply to the second request.
  ui.expire();
  await new Promise(setImmediate);
  assert.deepEqual(ui.sent,[1,2,3]);
  ui.receivePalette(2,palette.colors);
  assert.equal(ui.wallpaperPalette,undefined);
  ui.receivePalette(3,palette.colors);
  assert.equal(ui.wallpaperPalette.source,'day1');
  ui.resetWallpaperColors();
  ui.privateMode=true;
  await ui.ensureThemeColors();
  assert.equal(ui.sent.length,3);
});

// Run the actual sampler with the platform boundaries stubbed, including
// the requested format, explicit stride and cleanup after a failed decode.
const sampler = readFileSync(new URL('../ets/PhoneWallpaper.ets', import.meta.url), 'utf8');
const makeSampler = new Function('fileIo', 'image', 'http', 'theme',
  'const {packedWallpaper, wallpaperSampleSize, wallpaperThumbnail} = theme;\n' +
  stripTypeScriptTypes(sampler.replace(/^import .*$/gm, '').replace(/^export /gm, '')) +
  '\nreturn {samplePhoto, sampleBackdrop};');

test('photo sampling reads the saved local file, converts BGRA, and closes the file last', async () => {
  const events = [];
  const file = {fd:5};
  const fs = { OpenMode:{READ_ONLY:0},
    async open(path, mode) { assert.equal(path,'/app/phone-ntp-123'); assert.equal(mode,0); return file; },
    async close(value) { assert.equal(value,file); events.push('file'); }
  };
  const map = {
    getImageInfoSync() { return {size:{width:2,height:1}}; },
    async readPixels(area) {
      assert.equal(area.stride,8);
      assert.deepEqual(area.region,{x:0,y:0,size:{width:2,height:1}});
      new Uint8Array(area.pixels).set([9,2,1,255,3,4,7,255]);
    },
    async release() { events.push('map'); }
  };
  const image = { DecodingDynamicRange:{SDR:1}, PixelMapFormat:{RGBA_8888:2},
    createImageSource(fd) {
      assert.equal(fd,file.fd);
      return {
        async getImageInfo() { return {size:{width:2,height:1}}; },
        async createPixelMap(options) {
          assert.deepEqual(options,{desiredSize:{width:2,height:1}, desiredDynamicRange:1, desiredPixelFormat:2});
          return map;
        },
        async release() { events.push('source'); }
      };
    }
  };
  const {samplePhoto} = makeSampler(fs,image,{createHttp:assert.fail},theme);
  assert.deepEqual(await samplePhoto('/app/phone-ntp-123'),Uint8Array.of(1,2,9,255,7,4,3,255));
  assert.deepEqual(events,['map','source','file']);
  map.readPixels = async () => { throw Error('decode failed'); };
  await assert.rejects(samplePhoto('/app/phone-ntp-123'), /decode failed/);
  assert.deepEqual(events.slice(3),events.slice(0,3));
});

test('an unreachable collection thumbnail is released and a local URL never goes to HTTP', async () => {
  const urls = [];
  let destroyed = 0;
  const http = {HttpDataType:{ARRAY_BUFFER:1},createHttp() {return {
    async request(url, opts) { urls.push(url); assert.ok(opts.maxLimit <= 512*1024); return {responseCode:503}; },
    destroy() { ++destroyed; }
  };}};
  const {sampleBackdrop} = makeSampler({}, {}, http, theme);
  await assert.rejects(sampleBackdrop('https://lh3.googleusercontent.com/photo=s2556-k-no-nd'));
  await assert.rejects(sampleBackdrop('file:///private/photo'));
  assert.deepEqual(urls,['https://lh3.googleusercontent.com/photo=s96-k-no-nd']);
  assert.equal(destroyed,1);
});
