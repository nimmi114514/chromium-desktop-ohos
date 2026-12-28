// Exercise the phone's navigation handlers without mounting a native window.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const native = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8');

function phoneHunks(file) {
  const section = native.split('+++ b/' + file + '\n')[1]?.split('\n--- a/')[0];
  assert.ok(section, file);
  return section.split('\n').filter(line => !line.startsWith('-') && !line.startsWith('@@'))
    .map(line => line.slice(1)).join('\n');
}

test('the first bulk cookie batch yields to already queued site loads on the same sequence', () => {
  const store = phoneHunks('net/extras/sqlite/sqlite_persistent_cookie_store.cc');
  assert.match(store, /if \(InitializeDatabase\(\)\) \{\s+if \(!key\.has_value\(\)\) \{/);
  assert.match(store, /PostBackgroundTask\(\s*FROM_HERE, base::BindOnce\(&Backend::ChainLoadCookies, this,\s*std::move\(loaded_callback\)\)\);/);
  assert.doesNotMatch(store, /\bChainLoadCookies\(|PostDelayedTask/);
});

test('both HUKS operations reserve a turn and release it once the original lock is held', () => {
  const crypto = phoneHunks('components/os_crypt/sync/os_crypt_ohos.cc');
  const enter = /base::ReleasableAutoLock admission\(&HuksAdmissionLock\(\)\);\s*base::AutoLock auto_lock\(OSCryptImpl::GetLock\(\)\);\s*admission\.Release\(\);\s*CHECK\((\w+)\);/g;
  assert.deepEqual([...crypto.matchAll(enter)].map(m => m[1]), ['ciphertext', 'plaintext']);
});

const methods = ['updateNavigation', 'updateRestorePreview', 'restoreImage', 'cardPreview', 'scanInactive', 'finishInactiveOpen'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const code = stripTypeScriptTypes('export class Browser {\n' + methods.join('\n') + '\n}');
const { Browser } = await import('data:text/javascript,' + encodeURIComponent(code));

// Exercise both incremental navigation replies and full tab snapshots.
const navigation = source.indexOf('      if (state.navigationTab !== undefined) {');
const navigationEnd = source.indexOf('\n      }', navigation);
const begin = source.indexOf('      if (!state.tabs) { return; }');
const end = source.indexOf('\n    });', begin);
assert.ok(navigation >= 0 && navigationEnd > navigation && begin > navigationEnd && end > begin);
const replyCode = stripTypeScriptTypes(`
  const settingsPageSpring = {};
  export function reply(state, AppStorage, cableAvailable) {
    ${source.slice(navigation, navigationEnd + 8)}
    ${source.slice(begin, end)}
  }
`);
const { reply } = await import('data:text/javascript,' + encodeURIComponent(replyCode));

function session(recover = false) {
  const events = [];
  const page = {
    scanInactive: Browser.prototype.scanInactive, finishInactiveOpen: Browser.prototype.finishInactiveOpen,
    lastInactiveScan: 0, openingInactive: -1, inactiveTabs: [],
    awaitingRestore: true, regularTabs: [], previews: new Map(), homePreviews: [],
    dismissedTranslations: new Map(), earlyCommand: 'open', earlyNavigation: 'external',
    send(action, value) { events.push([action, value]); },
    action(action, value) { events.push([action, value]); },
    stopTimer() { this.stopped = true; },
    presentRegular() { events.push(['present']); },
    ensureThemeColors() {}, maybeOfferNotifications() {}, flushHomeAction() {},
    openDownloadNotification() {}, receiveContinuation() {}, receiveFiles() {},
    receive(state) {
      reply.call(this, state, { get: key => key === 'phoneRecoverAfterCrash' && recover }, () => false);
    }
  };
  return {page, events};
}

test('restore waits for widget registration, precedes startup queries and runs once', () => {
  for (const recover of [true, false]) {
    const {page, events} = session(recover);
    page.receive({});
    page.receive({tabs: [], privateProfile: true});
    assert.equal(page.stopped, undefined);
    assert.deepEqual(events, []);
    const tabs = [{id: 1, url: 'about:blank'}];
    page.receive({tabs});
    page.receive({tabs});
    assert.equal(page.stopped, true);
    assert.deepEqual(events[0], ['resumeRegular', recover ? 'recover' : '-1']);
    assert.equal(events.filter(([name]) => name === 'resumeRegular').length, 1);
    assert.ok(events.some(([name]) => name === 'siteSettings'));
    assert.equal(events.some(([name]) => name === 'open'), false);
    page.receive({tabs, regularModelReady: true});
    assert.deepEqual(events.filter(([name]) => name !== 'scanPhoneTabs').slice(-2), [['present'], ['open', 'external']]);
    page.receive({tabs, regularModelReady: true});
    assert.equal(events.filter(([name]) => name === 'open').length, 1);
    assert.equal(events.filter(([name]) => name === 'scanPhoneTabs').length, recover ? 0 : 1);
  }
});

test('closing the selected tab keeps the grid, strip and previews on one complete snapshot', () => {
  const {page} = session();
  const tabs = [1, 2, 3].map(id => ({id, url: 'about:blank#newtab', previewKey: String(id)}));
  const retained = [];
  page.previewCache = {retain(keys) { retained.push([...keys].sort()); }};
  page.presentRegular = function(state) {
    if (state.emptyOverview || state.tabs[state.active]) this.tabs = state.tabs;
  };
  page.receive({tabs, active: 2, regularModelReady: true});
  page.tabSheet = true;
  page.getUIContext = () => ({animateTo: (_, update) => update()});
  page.previews.set(3, 'third');
  // Muting a pending WebContents may publish before its successor is active.
  const pending = {tabs: tabs.slice(0, 2), active: -1, pendingPreviews: ['3'], regularModelReady: true};
  page.receive(pending);
  assert.equal(page.regularTabs, tabs);
  assert.equal(page.tabs, tabs);
  assert.equal(page.regularState.active, 2);
  assert.equal(page.previews.get(3), 'third');
  assert.equal(retained.length, 1);

  page.receive({...pending, active: 1});
  assert.equal(page.regularTabs, page.tabs);
  assert.equal(page.tabs, pending.tabs);
  assert.equal(page.previews.has(3), false);
  assert.deepEqual(retained.at(-1), ['1', '2', '3']);
  page.receive({...pending, tabs: [tabs[0]], pendingPreviews: ['2', '3'], active: 0});
  page.receive(pending); // A partial snapshot must not bring the second card back.
  assert.deepEqual(page.regularTabs, [tabs[0]]);
  assert.equal(page.regularTabs, page.tabs);

  page.receive({...pending, tabs: [], pendingPreviews: ['1', '2', '3']});
  assert.equal(page.tabs.length, 1);
  page.receive({...pending, tabs: [], pendingPreviews: ['1', '2', '3'], emptyOverview: true});
  assert.equal(page.regularTabs, page.tabs);
  assert.equal(page.tabs.length, 0);
  // Undo is a complete snapshot and must still be honored.
  page.receive({...pending, tabs: [tabs[0]], active: 0, pendingPreviews: ['2', '3']});
  assert.deepEqual(page.regularTabs, [tabs[0]]);
  assert.equal(page.regularTabs, page.tabs);
});

test('an existing model skips restore and only keeps previews for unchanged tab URLs', () => {
  const {page, events} = session();
  const tabs = [1, 2, 3].map(id => ({id, url: 'https://example.test/' + id}));
  page.receive({tabs, regularModelReady: true});
  for (const tab of tabs) {
    page.previews.set(tab.id, 'cached');
    page.homePreviews.push({id: tab.id});
    page.dismissedTranslations.set(tab.id, tab.url);
  }
  page.receive({tabs: [{...tabs[2], url: tabs[0].url}, tabs[0]], regularModelReady: true});
  assert.deepEqual([...page.previews.keys()], [1]);
  assert.deepEqual(page.homePreviews, [{id: 1}]);
  assert.deepEqual([...page.dismissedTranslations.keys()], [1]);
  page.receive({tabs: []});
  assert.equal(events.some(([name]) => name === 'resumeRegular'), false);
  assert.equal(page.previews.size, 0);
});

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

test('first content or a redirect releases the preview while resources are still loading', () => {
  const pending = {loading: true, loadProgress: 0.1, restorePreviewKey: 'current',
    startupContentReady: false, previewReady: false};
  // An HTTP error response with a body can paint like any other document.
  // A redirect invalidates the key before the destination has painted.
  for (const release of [{startupContentReady: true}, {restorePreviewKey: ''}]) {
    const page = browser();
    page.scheduleTabPreview = () => assert.fail('no new thumbnail until previewReady');
    page.updateNavigation(pending);
    assert.equal(page.restoreImage().source, 'saved');
    reply.call(page, {...pending, navigationTab: 8, loadProgress: 0.4, ...release});
    assert.equal(page.restoringWebPage, false);
    assert.equal(page.restoreImage(), undefined);
    assert.equal(page.loading, true);
    assert.equal(page.loadProgress, 0.4);
    reply.call(page, {...pending, navigationTab: 8, loadProgress: 0.7, ...release});
    assert.equal(page.restoringWebPage, false);
    assert.equal(page.loadProgress, 0.7);
  }
});

test('a late preview index and progress from a previous tab cannot cover the active document', () => {
  const page = browser();
  page.savedPreviews.clear();
  const pending = {loading: true, loadProgress: 0.1, restorePreviewKey: 'current'};
  page.updateNavigation(pending);
  assert.equal(page.restoringWebPage, true);
  assert.equal(page.restoreImage(), undefined);
  reply.call(page, {...pending, navigationTab: 8, startupContentReady: true, restorePreviewKey: ''});
  page.savedPreviews.set('current', {source: 'late', aspect: 0.75});
  assert.equal(page.restoreImage(), undefined);

  const next = {id: 9, url: page.currentUrl, previewKey: 'next'};
  page.regularTabs.push(next);
  page.activeId = next.id;
  page.regularState = {tabs: page.regularTabs, active: 1, restorePreviewKey: 'next'};
  page.savedPreviews.set('next', {source: 'other', aspect: 0.75});
  page.updateNavigation({...pending, restorePreviewKey: 'next'});
  reply.call(page, {...pending, navigationTab: 8, loadProgress: 0.8});
  assert.equal(page.regularState.restorePreviewKey, 'next');
  assert.equal(page.restoreImage().source, 'other');
  assert.equal(page.loadProgress, 0.1);
  reply.call(page, {navigationTab: 9, loading: false, startupContentReady: true, restorePreviewKey: ''});
  assert.equal(page.regularState.restorePreviewKey, '');
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.loadProgress, -1);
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

test('decoding a phone checkpoint does not allocate session IDs for temporary tabs', () => {
  const code = phoneHunks('chrome/browser/ui/ohos/execute_command_singleton.cc');
  const restore = code.slice(code.indexOf('struct PhoneRestoredTab {'), code.indexOf('const char kPhoneRegularModelReady'));
  // Constructing a tab_restore::Tab also updates the session ID in Local State.
  assert.doesNotMatch(restore, /sessions::tab_restore::Tab\b|SessionID::NewUnique\(/);
  const decoded = restore.indexOf('ReadFromPickle(&nav)');
  const tabStrip = restore.indexOf('window->GetTabStripModel()');
  assert.ok(decoded > 0 && decoded < tabStrip);
  assert.match(restore, /if \(entry\.navigations\.empty\(\)\)[\s\S]*?else \{\s*const int current = std::clamp\(entry\.current_navigation_index, 0,\s*static_cast<int>\(entry\.navigations\.size\(\)\) - 1\);\s*tab = AddRestoredTab\(window\.get\(\), entry\.navigations, index, current,/);
  assert.match(code, /RestorePhoneTabs\(window, bytes, preferred, recover\)[\s\S]*?if \(!window \|\| window->IsDeleteScheduled\(\)\) return;\s*window->GetProfile\(\)->SetUserData\(&kPhoneRegularModelReady/);
});

test('leaving a regular tab consumes the temporary preview, not its persistent thumbnail or discard state', () => {
  const code = phoneHunks('chrome/browser/ui/ohos/execute_command_singleton.cc');
  const session = code.slice(code.indexOf('class PhoneRegularSession :'));
  assert.match(session, /if \(selection\.old_contents && selection\.old_tab != selection\.new_tab\) \{\s+PhoneRestorePreviewKey\(selection\.old_contents, true\);\s+if \(auto\* old[^}]+old->last_used = [^;]+;\s+\}\s+if \(selection\.new_tab[\s\S]+?ScheduleSave\(\);/);
  assert.match(code, /if \(finished \|\| !tab [^{}]*\{\s+id->restore_key\.clear\(\);\s+\}/);
  assert.match(code, /id->restore_key = PhonePreviewKey\(tab\);\s+replacement->SetUserData/);
});

test('a queued selection skips tabs pending undo and the empty grid slot, then returns the current model', () => {
  const code = phoneHunks('chrome/browser/ui/ohos/execute_command_singleton.cc');
  const select = code.slice(code.indexOf('if (action == "select" || action == "close")'));
  const beforeActivation = select.slice(0, select.indexOf('tabs->ActivateTabAt('));
  assert.match(beforeActivation, /if \(tab->GetHandle\(\)\.raw_value\(\) == id\) \{[^}]*if \(action == "select" && \(PendingPhoneClose\(tab->GetContents\(\)\) \|\|\s*IsEmptyPhoneHubSlot\(tab->GetContents\(\)\)\)\)\s*return;/);
  assert.match(beforeActivation, /if \(!tabs->ContainsIndex\(index\)\)\s*return;/);
  const dispatch = code.slice(code.indexOf('if (action == "select" && !item->GetProfile()'));
  assert.match(dispatch, /AutoReset<int> defer\(&g_deferred_phone_widget, widget\);\s*RunPhoneAction\(item, action, param.url\);\s*\}/);
  assert.match(dispatch, /if \(window && !window->IsDeleteScheduled\(\) && PhoneWidget\(window.get\(\)\) == widget\)\s*PublishPhoneTabs\(window.get\(\)\);/);
});

test('only abnormal exits request a dormant tab restore, before the native browser starts', async () => {
  const entry = readFileSync(new URL('../ets/EntryAbility.ets', import.meta.url), 'utf8');
  const method = entry.slice(entry.indexOf('  onCreate('), entry.indexOf('\n  }') + 4);
  const code = stripTypeScriptTypes(
      'export function launch(AbilityConstant, launchParam, want = {}, vault = "") {\n' +
      'const flags = new Map(); const AppStorage = {setOrCreate:(k,v) => flags.set(k,v)};\n' +
      'const consumeVaultRequest = () => vault; const expirePhoneFiles = async () => {};\n' +
      'let recovery, early;\n' +
      'class Parent {context = {getApplicationContext:()=>({})}; setWindowTitle() {} onNewWant() {} onCreate() {early = this.allowEarlyPhoneRestore; recovery = flags.get("phoneRecoverAfterCrash");}}\n' +
      'class Entry extends Parent {\n' + method + '\n}\n' +
      'new Entry().onCreate(want, launchParam); return {recovery, early}; }');
  const { launch } = await import('data:text/javascript,' + encodeURIComponent(code));
  const LastExitReason = {NORMAL: 0, CPP_CRASH: 3, JS_ERROR: 4, APP_FREEZE: 5, RESOURCE_CONTROL: 6};
  const LaunchReason = {CONTINUATION: 3};
  const constants = {LastExitReason, LaunchReason};
  for (const [key, reason] of Object.entries(LastExitReason)) {
    const recovery = ['CPP_CRASH', 'JS_ERROR', 'APP_FREEZE'].includes(key);
    assert.deepEqual(launch(constants, {lastExitReason: reason}), {recovery, early: !recovery}, key);
  }
  assert.deepEqual(launch(constants, {}), {recovery:false, early:true});
  for (const want of [{uri:'file:///example.html'}, {uri:'https://example.test/'},
    {parameters:{phoneDownloads:true}}]) {
    assert.deepEqual(launch(constants, {}, want), {recovery:false, early:false});
  }
  assert.equal(launch(constants, {}, {}, 'pending').early, false);
  assert.equal(launch(constants, {launchReason:LaunchReason.CONTINUATION}).early, false);
});

test('a background reply cannot replay an obsolete loading bar when returning to a regular tab', () => {
  const page = browser();
  page.privateMode = true;
  page.regularState = {tabs:page.regularTabs, active:0, loading:true, loadProgress:0.1, restorePreviewKey:'current'};
  reply.call(page, {navigationTab:8, loading:false, loadProgress:-1, startupContentReady:true,
    restorePreviewKey:'', previewReady:true});
  page.privateMode = false;
  page.updateNavigation(page.regularState);
  assert.equal(page.restoringWebPage, false);
  assert.equal(page.loading, false);
  assert.equal(page.loadProgress, -1);
});

test('a failed regular document cannot be replayed after switching models', () => {
  const page = browser();
  page.privateMode = true;
  page.regularState = {tabs:page.regularTabs, active:0, webDocument:true, continuableDocument:true};
  let updates = 0;
  page.updateContinuation = () => { ++updates; };
  reply.call(page, {navigationTab:9, webDocument:false, continuableDocument:false});
  assert.equal(page.regularState.webDocument, true);
  reply.call(page, {navigationTab:8, loading:true, continuableDocument:true});
  assert.equal(page.regularState.webDocument, true);
  reply.call(page, {navigationTab:8, webDocument:false, continuableDocument:false});
  assert.equal(updates, 1);
  assert.equal(page.regularState.webDocument, false);
  // This update still carries no committed URL.
  reply.call(page, {navigationTab:8, webDocument:true, continuableDocument:true});
  assert.equal(page.regularState.continuableDocument, false);
  page.privateMode = false;
  page.updateNavigation(page.regularState);
  assert.equal(page.regularWebDocument, false);
});

test('phone paint recordings omit only an exact system face, never a name fallback', () => {
  const code = phoneHunks('components/paint_preview/common/serial_utils.cc');
  const ohos = code.split('#if BUILDFLAG(IS_OHOS)')[1]?.split('#elif BUILDFLAG(IS_ANDROID)')[0];
  assert.ok(ohos);
  assert.match(ohos, /skia::MakeTypefaceFromName\(family\.c_str\(\), typeface->fontStyle\(\)\)/);
  assert.match(ohos, /if \(system && system->uniqueID\(\) == typeface->uniqueID\(\)\) \{\s*return typeface->serialize\(SkTypeface::SerializeBehavior::kDontIncludeData\);\s*\}/);
  assert.equal(ohos.match(/^\s*return\b/gm)?.length, 1);
});

test('an interrupted player can return its original ticket without extending the capture lifetime', () => {
  const code = phoneHunks('chrome/browser/ui/ohos/execute_command_singleton.cc');
  const retain = code.slice(code.indexOf('static bool RetainOnHide('), code.indexOf('void Capture(tabs::TabInterface* tab)'));
  assert.match(retain, /key.empty\(\) \|\| !Playing\(page\)/);
  assert.match(retain, /player->key_ != key \|\| !player->Current\(\)/);
  assert.match(retain, /!page->IsLoading\(\) && page->CompletedFirstVisuallyNonEmptyPaint\(\)/);
  assert.match(retain, /ReplaceFile\(path.AddExtensionASCII\("playing"\), path, nullptr\)/);
  assert.match(retain, /RemoveUserData\(&kOwner\)/);
  assert.doesNotMatch(retain, /WriteFile|TouchFile|Forget\(/);
  assert.match(code, /ReplaceFile\(path, path.AddExtensionASCII\("playing"\), nullptr\)/);
  assert.match(code, /DeleteFile\(path.AddExtensionASCII\("playing"\)\)/);
  assert.match(code, /info.last_modified > base::Hours\(24\)/);
  assert.match(code, /PhonePaint::RetainOnHide[\s\S]*?return;\s+if \(auto\* paint = PhonePaint::Get/);
});

test('only the foreground phone startup capture opts out of the pressure early return', () => {
  const path = 'chrome/browser/paint_preview/services/paint_preview_tab_service';
  const header = phoneHunks(path + '.h');
  const service = phoneHunks(path + '.cc');
  const phone = phoneHunks('chrome/browser/ui/ohos/execute_command_singleton.cc');
  assert.match(header, /CapturePurpose purpose = CapturePurpose::kBestEffort/);
  assert.match(service, /if \(purpose != CapturePurpose::kPhoneStartup &&\s*memory_limit\(\) <= base::MemoryLimit::ModeratePressureThreshold\(\)\) \{\s*return;/);
  assert.match(phone, /service_->CaptureTab\(recording_id_,[^;]+Service::CapturePurpose::kPhoneStartup\);/);
  assert.equal(phone.match(/CapturePurpose::kPhoneStartup/g)?.length, 1);
  assert.doesNotMatch(native, /PXlife427/);
});

test('startup captures use the originating tab and keep the full identity check across restarts', () => {
  const code = phoneHunks('chrome/browser/ui/ohos/execute_command_singleton.cc');
  assert.match(code, /recording_id_ = tab->GetHandle\(\).raw_value\(\);\s+service_->CaptureTab\(recording_id_,/);
  assert.match(code, /Set\("key", key\)\s*\.Set\("tab", recording_id_\)/);
  assert.match(code, /\*data->FindString\("key"\) != key\)\s+return Recording\{\};\s+const int id = data->FindInt\("tab"\).value_or\(kLegacySlot\)/);
  assert.match(code, /void Play\(Recording recording\)[\s\S]*?recording_id_ = recording.id;[\s\S]*?CreateKey\(recording_id_\)/);
  assert.match(code, /static constexpr int kLegacySlot = 1;/);
  const service = phoneHunks('chrome/browser/paint_preview/services/paint_preview_tab_service.cc');
  assert.match(service, /kCaptureInProgress\);\s+return;\s+\}\s+if \(purpose == CapturePurpose::kPhoneStartup\)\s+latest_phone_capture_ = tab_id;/);
  assert.match(service, /active_tab_keys.clear\(\);\s+active_tab_keys.insert\(file_manager->CreateKey\(\*latest_phone_capture_\)\);/);
});

test('parking and restoring a tab retains its thumbnail until that specific tab is closed', () => {
  const { page } = session();
  const first = { id: 1, url: 'https://example.test/1', previewKey: 'one' };
  const second = { id: 2, url: 'https://example.test/2', previewKey: 'two' };
  let keys;
  page.previewCache = {retain(current) { keys = current; }};
  function update(tabs, inactiveTabs) {
    page.receive({tabs, inactiveTabs, regularModelReady: true});
  }
  update([first, second], []);
  page.previews.set(2, 'preview');
  update([first], [second]);
  assert.equal(page.previews.get(2), 'preview');
  assert.deepEqual([...keys], ['one', 'two']);
  update([first, second], []);
  assert.equal(page.previews.get(2), 'preview');
  update([first], [second]);
  update([first], []);
  assert.equal(page.previews.has(2), false);
  assert.deepEqual([...keys], ['one']);
});
