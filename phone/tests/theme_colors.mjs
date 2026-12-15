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
