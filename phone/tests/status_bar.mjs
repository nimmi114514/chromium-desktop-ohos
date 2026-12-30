import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = path => readFileSync(new URL('../../' + path, import.meta.url), 'utf8');
const bridge = read('web_engine/src/main/ets/components/StatusBarBackToTop.ets');
const source = read('phone/ets/PhoneBrowser.ets');
const scope = { ConfigData: { WINDOW_PREFIX: 'browser' }, CommandType: { kScrollToTop: 8 } };
const scroll = runInNewContext(stripTypeScriptTypes(
  '(' + bridge.slice(bridge.indexOf('function scrollWebToTop'), bridge.indexOf('\n}') + 2) + ')'), scope);
const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' +
  source.slice(source.indexOf('  private modalSitePrompt('), source.indexOf('  private controlsAllowed(')) +
  source.slice(source.indexOf('  private tabCanReturnToTop('), source.indexOf('  @Builder\n  tabSurfaces()')) +
  '})'), { scrollWebToTop: scroll });

function setup() {
  const commands = [];
  const page = Object.assign(new Browser(), {
    activeId: 7, windowId: 'browser2', pageVisible: true, stripMenuId: -1,
    reveals: 0, revealControls() { this.reveals++; },
    lockCoversTabs: () => false, nativeScene: () => '',
    nativeContext: { ExecuteCommand: (type, data) => commands.push([type, { ...data }]) }
  });
  return { page, commands };
}

test('desktop targets its own window, phone also identifies the visible tab', () => {
  const { page, commands } = setup();
  scroll(page.nativeContext, 'browser5');
  scroll(page.nativeContext, '');
  page.returnWebPageToTop();
  page.activeId = 9;
  page.returnWebPageToTop();
  assert.equal(page.reveals, 2);
  assert.deepEqual(commands, ['5', '2/7', '2/9'].map(user_data =>
    [8, { user_data, url: '', is_sync: false, is_webapp: false }]));
});

test('a floating selection keeps the status bar listener and one tap scrolls the selected tab', () => {
  const { page, commands } = setup();
  page.selectionMenu = { id: 4, tab: 7, kind: 'textSelection', selectedText: 'Sample' };
  page.sitePromptId = 4;
  assert.equal(page.regularPageCanReturnToTop(), true);
  assert.equal(page.reveals, 0);
  page.returnWebPageToTop();
  assert.equal(page.reveals, 1);
  assert.deepEqual(commands.map(([, data]) => data.user_data), ['2/7']);
});

test('a stale selection cannot enable status bar scrolling through another prompt or surface', () => {
  for (const state of [{ sitePromptId: 5 }, { activeId: 8 }, { menuOpen: true }, { tabSheet: true }]) {
    const { page, commands } = setup();
    page.selectionMenu = { id: 4, tab: 7, kind: 'textSelection' };
    page.sitePromptId = 4;
    Object.assign(page, state).returnWebPageToTop();
    assert.equal(page.reveals, 0);
    assert.equal(commands.length, 0);
  }
});

test('a late status bar event never scrolls Chromium underneath another surface', () => {
  for (const state of [
    { activeId: -1 }, { pageVisible: false }, { privateMode: true }, { lockCoversTabs: () => true },
    { nativeScene: () => 'history' }, { pdfPreview: 'document' }, { showStartPage: true },
    { awaitingRestore: true }, { restoringWebPage: true }, { pageFullscreen: true }, { tabSheet: true },
    { library: 'settings' }, { menuOpen: true }, { editing: true }, { openingTab: {} }, { hubFlying: true },
    { signinStage: 'web' }, { sitePromptId: 4 }, { siteSheet: true }, { imagePreviewOpen: true },
    { stripMenuId: 0 }, { toolbarSwipePreview: {} }
  ]) {
    const { page, commands } = setup();
    Object.assign(page, state).returnWebPageToTop();
    assert.equal(page.reveals, 0);
    assert.equal(commands.length, 0, Object.keys(state)[0]);
  }
});
