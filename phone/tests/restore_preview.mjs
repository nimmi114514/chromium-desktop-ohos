// Exercise the phone's navigation handlers without mounting a native window.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['updateNavigation', 'updateRestorePreview', 'restoreImage', 'cardPreview'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const code = stripTypeScriptTypes('export class Browser {\n' + methods.join('\n') + '\n}');
const { Browser } = await import('data:text/javascript,' + encodeURIComponent(code));

function browser() {
  const tab = {id: 8, url: 'https://example.test/path', previewKey: 'current'};
  return Object.assign(new Browser(), {
    activeId: tab.id, currentUrl: tab.url, regularTabs: [tab], isStart: () => false,
    previews: new Map(), savedPreviews: new Map([['current', {source: 'saved', aspect: 0.75}]]),
    restorePreviewKey: '', restoringWebPage: false, scheduleTabPreview() {}
  });
}

test('only matching restore requests show the tab image, until paint or completion', () => {
  const page = browser();
  page.updateNavigation({loading: true});
  assert.equal(page.restoringWebPage, false);
  page.updateNavigation({loading: true, restorePreviewKey: 'current'});
  assert.equal(page.restoringWebPage, true);
  assert.equal(page.restoreImage().source, 'saved');
  page.updateNavigation({loading: true, previewReady: true, startupContentReady: true});
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.restoreImage(), undefined);
});

test('a stale memory image, redirect, private tab or sign-in cannot expose an old preview', () => {
  const page = browser();
  page.previews.set(8, {key: 'previous', url: page.currentUrl, source: 'wrong'});
  const request = {loading: true, restorePreviewKey: 'current'};
  page.updateNavigation(request);
  assert.equal(page.restoreImage().source, 'saved');
  page.currentUrl += '/redirect';
  assert.equal(page.restoreImage(), undefined);
  page.updateNavigation({restorePreviewKey: ''});
  assert.equal(page.restoringWebPage, false);
  for (const state of [{privateMode: true}, {signinStage: 'web'}, {pageFullscreen: true}, {activeId: 2}]) {
    const other = Object.assign(browser(), state);
    other.updateNavigation(request);
    assert.equal(other.restoringWebPage, false);
  }
});

test('a late progress event cannot extend the preview or undo dismissal', t => {
  t.mock.timers.enable({apis: ['setTimeout']});
  const page = browser();
  const request = {restorePreviewKey: 'current', loading: true};
  page.updateNavigation(request);
  t.mock.timers.tick(3500);
  page.updateNavigation(request);
  t.mock.timers.tick(500);
  assert.equal(page.restoringWebPage, false);
  page.updateNavigation(request);
  assert.equal(page.restoringWebPage, false);
});

test('only abnormal exits request a dormant tab restore, before the native browser starts', async () => {
  const entry = readFileSync(new URL('../ets/EntryAbility.ets', import.meta.url), 'utf8');
  const method = entry.slice(entry.indexOf('  onCreate('), entry.indexOf('\n  }') + 4);
  const code = stripTypeScriptTypes(
      'export function launch(AbilityConstant, launchParam) {\n' +
      'const flags = new Map(); const AppStorage = {setOrCreate:(k,v) => flags.set(k,v)};\n' +
      'const consumeVaultRequest = () => ""; const expirePhoneFiles = async () => {};\n' +
      'let recovery;\n' +
      'class Parent {context = {getApplicationContext:()=>({})}; setWindowTitle() {} onCreate() {recovery = flags.get("phoneRecoverAfterCrash");}}\n' +
      'class Entry extends Parent {\n' + method + '\n}\n' +
      'new Entry().onCreate({}, launchParam); return recovery; }');
  const { launch } = await import('data:text/javascript,' + encodeURIComponent(code));
  const LastExitReason = {NORMAL: 0, CPP_CRASH: 3, JS_ERROR: 4, APP_FREEZE: 5, RESOURCE_CONTROL: 6};
  const LaunchReason = {CONTINUATION: 3};
  for (const [key, reason] of Object.entries(LastExitReason)) {
    assert.equal(launch({LastExitReason, LaunchReason}, {lastExitReason: reason}),
        ['CPP_CRASH', 'JS_ERROR', 'APP_FREEZE'].includes(key), key);
  }
  assert.equal(launch({LastExitReason, LaunchReason}, {}), false);
});
