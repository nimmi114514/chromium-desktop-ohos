// Exercise the same policy, menu and dispatch methods as the phone app.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const menu = read('PhoneTileMenu');
const method = (src, name) => {
  const start = src.indexOf('  private ' + name + '(');
  const end = src.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return src.slice(start, end + 4);
};
const methods = ['archiveDuplicates', 'scanInactive', 'sendTabKeys', 'applyArchiveScan', 'inactiveSetting',
  'inactiveSceneChanged', 'inactiveAction', 'finishInactiveOpen', 'inactiveCount', 'sendTileCommand', 'tileAction'];
const code = stripTypeScriptTypes(read('PhoneInactivePolicy') + '\nconst $r = name => name;\n' +
  'export class Menu {\n' + method(menu, 'actions') + '\n}\nexport class Page {\n' +
  methods.map(name => method(browser, name)).join('\n') + '\n}');
const { Page, Menu } = await import('data:text/javascript,' + encodeURIComponent(code));
const now = Date.now();
const day = 86400000;
const tab = (id, extra = {}) => ({id, title: 'Test', url:'https://example.test/' + id,
  lastActive: now - day, lastNavigationCommitted: now - day, canArchive: true, previewKey:'k' + id, ...extra});
function overview(tabs) {
  const events = [];
  const page = Object.assign(new Page(), {
    inactiveDays:21, inactiveDuplicates:-1, inactiveAutoClose:false, lastInactiveScan:0,
    lockCoversTabs:() => false, regularState:{regularModelReady:true}, tabSheet:true, inactiveScene:'list', inactiveTabs:[],
    regularTabs:tabs, hubTabs:() => tabs, activeId:1, tabQuery:'', groupId:'',
    hubCommand(intent) { events.push(intent); },
    send(action, value) { events.push([action, value ? JSON.parse(value) : null]); }
  });
  return {page,events};
}

test('the eight ordinary actions are in Android order and use the pressed tab', () => {
  const tile = tab(2);
  const menu = Object.assign(new Menu(), {tab:tile,canSend:true});
  assert.deepEqual(menu.actions().map(item => item.action),
    ['group','bookmark','share','send','pin','mute','select','close']);
  const {page, events} = overview([tab(1),tile]);
  for (const action of ['bookmark','pin','mute','send']) {
    page.tileMenu = tile;
    page.tileAction(action);
  }
  assert.deepEqual(events, [['bookmark',{tab:1,tile:2}], ['tilePin',{id:2,key:'k2'}],
    ['tileMute',{id:2,key:'k2'}], ['tileDevices',{id:2,key:'k2'}]]);
  assert.equal(page.targetTab.id,2);
  menu.tab = tab(2,{muted:true,pinned:true});
  assert.deepEqual(menu.actions().filter(item => ['mute','pin'].includes(item.action)).map(item => item.label),
    ['取消固定标签页','将单个网站取消静音']);
  assert.ok(!menu.actions().some(item => item.action === 'group'));
});

test('private and changed targets cannot send device or site commands', () => {
  const {page, events} = overview([tab(1)]);
  page.tileMenu = tab(1,{url:'https://example.test/different'});
  page.tileAction('mute');
  page.hubPrivate = true;
  page.scanInactive(true);
  const menu = Object.assign(new Menu(), {tab:tab(1),incognito:true});
  for (const action of ['mute','pin','send']) {
    assert.ok(!menu.actions().some(item => item.action === action));
    page.tileMenu = menu.tab;
    page.tileAction(action);
  }
  assert.deepEqual(events,[]);
});

test('archive scan sends identity pairs, respects expiry opt-in and rescues on Never', () => {
  const scanRegular = [tab(1),tab(2,{lastActive:now-22*day})];
  const scanInactive = [tab(3,{archivedAt:now-91*day})];
  const {page, events} = overview(scanRegular);
  const reply = {scanRegular,scanInactive,scanActive:1};
  page.applyArchiveScan(reply);
  assert.deepEqual(events.splice(0),[['archivePhoneTabs',[{id:2,key:'k2'}]]]);
  page.inactiveSetting('autoClose',1);
  page.applyArchiveScan(reply);
  assert.deepEqual(events.splice(0),[['scanPhoneTabs',null],['archivePhoneTabs',[{id:2,key:'k2'}]],
    ['expirePhoneTabs',[{id:3,key:'k3'}]]]);
  page.inactiveSetting('days',0);
  page.applyArchiveScan(reply);
  assert.deepEqual(events,[['scanPhoneTabs',null],['rescuePhoneTabs',[{id:3,key:'k3'}]]]);
});

test('opening a parked group restores all members before opening its dialog', () => {
  const {page, events} = overview([]);
  page.emptyRegularHub = true;
  page.inactiveTabs = [tab(2,{group:'g'}),tab(3,{group:'g'})];
  assert.equal(page.inactiveCount(),1);
  page.inactiveAction('open',[2,3]);
  page.finishInactiveOpen();
  assert.equal(page.groupId,'');
  assert.equal(page.keepHubOnUndo,true);
  page.regularTabs = page.inactiveTabs;
  page.inactiveTabs = [];
  page.finishInactiveOpen();
  assert.equal(page.groupId,'g');
  assert.equal(page.inactiveScene,'');
  assert.deepEqual(events,[['restorePhoneTabs',[{id:2,key:'k2',group:'g'},{id:3,key:'k3',group:'g'}]]]);
});

test('a changed inactive card invalidates the click even if the old group later returns', () => {
  const a = tab(2,{group:'g'}), b = tab(3,{group:'g'});
  for (const [parked, regular] of [
    [[a], []], [[a,b,tab(4,{group:'g'})], []], [[b], [a]],
    [[], [a,{...b,previewKey:'new'}]], [[], [{...a,group:'other'},b]],
    [[], [tab(2),tab(3)]], [[], [b,a]]
  ]) {
    const {page, events} = overview([]);
    page.inactiveTabs = [a,b];
    page.inactiveAction('open',[2,3]);
    page.inactiveTabs = parked;
    page.regularTabs = regular;
    page.finishInactiveOpen();
    page.inactiveTabs = [];
    page.regularTabs = [a,b];
    page.finishInactiveOpen();
    assert.equal(page.groupId,'');
    assert.equal(page.inactiveScene,'list');
    assert.equal(events.length,1);
  }
});

test('another action or leaving the inactive list cancels a pending click', () => {
  assert.match(browser, /@Watch\('inactiveSceneChanged'\) inactiveScene/);
  for (const cancel of [
    page => page.inactiveAction('restore',[2]),
    page => page.inactiveAction('close',[2]),
    page => page.inactiveSetting('days',0),
    page => { page.inactiveScene = ''; page.inactiveSceneChanged(); page.inactiveScene = 'list'; }
  ]) {
    const {page,events} = overview([]);
    page.inactiveTabs = [tab(2)];
    page.inactiveAction('open',[2]);
    page.finishInactiveOpen();
    cancel(page);
    const sent = events.length;
    page.inactiveTabs = [];
    page.regularTabs = [tab(2)];
    page.finishInactiveOpen();
    assert.equal(page.inactiveScene,'list');
    assert.equal(events.length,sent);
  }
});

test('only the latest complete click opens once across delayed full snapshots', () => {
  const {page,events} = overview([]);
  page.inactiveTabs = [tab(2),tab(3)];
  page.inactiveAction('open',[2]);
  page.inactiveAction('open',[3]);
  page.regularTabs = [tab(2)];
  page.inactiveTabs = [tab(3,{title:'refreshed'})];
  page.finishInactiveOpen();
  assert.equal(events.length,2);
  page.regularTabs = [tab(2),tab(3)];
  page.inactiveTabs = [];
  page.finishInactiveOpen();
  page.finishInactiveOpen();
  assert.deepEqual(events.slice(2),[{command:'select',ids:[3]}]);
  assert.equal(page.inactiveScene,'');
});

test('inactive close uses archive identities and cannot fall back to ordinary per-tab closure', () => {
  const {page, events} = overview([]);
  page.inactiveTabs = [tab(2,{group:'g'}),tab(3,{group:'g'}),tab(4)];
  page.inactiveAction('close',[2,3,4]);
  assert.deepEqual(events.splice(0),[['closeInactivePhoneTabs',[
    {id:2,key:'k2',group:'g'},{id:3,key:'k3',group:'g'},{id:4,key:'k4'}]]]);
  page.inactiveTabs.pop();
  page.inactiveAction('close',[2,3,4]);
  assert.deepEqual(events,[]);
  page.hubPrivate = true;
  page.inactiveAction('close',[2,3]);
  assert.deepEqual(events,[]);
});

test('archived tabs survive ordinary close-all, undo and session restoration', () => {
  const native = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8');
  assert.match(native,/PhoneArchived\(tabs->GetTabAtIndex\(i\)\) != from_archive/);
  assert.match(native,/from_archive && group && !hiding\.contains\(\*group\)/);
  assert.match(native,/first_restored < 0 && !pending->was_archived && !PhoneArchived\(tabs->GetTabAtIndex\(i\)\)/);
  // An archived-only rollback must still be saved, both for explicit undo
  // and when the closing group's membership changed during the undo window.
  assert.match(native,/if \(rolled_back\) \{[^}]+if \(first_restored >= 0\)\s*\+\s*FinishPhoneTabReopen\([^;]+;[^}]+session->Save\(\);/);
  assert.match(native,/action == "commitPhoneClose" && !stale_archive/);
  assert.match(native,/if \(expire \|\| action == "closeInactivePhoneTabs"\)[^}]+UpdatePhoneTabClosure[^}]+from_archive=\*\/true/);
  assert.match(native,/WriteInt64\(PhonePreviewId::Get\(tab\)->archived_at\)/);
  assert.match(native,/id->archived_at = entry.archived_at/);
  assert.match(native,/replace_blank && archived_only/);
  assert.match(native,/PhonePreviewKey\(item\) == found->second/);
  assert.match(native,/node->HadFormInteraction\(\) \|\| node->HadUserEdits\(\)/);
});

test('remote groups use the native opt-in, deferred navigation and background grouping', () => {
  const native = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8')
    .split('\n').filter(line => !line.startsWith('-')).map(line => line.slice(1)).join('\n');
  assert.match(native, /"autoOpenSyncedTabGroups", tab_groups::prefs::kAutoOpenSyncedTabGroups/);
  assert.match(native, /RegisterBooleanPref\(prefs::kAutoOpenSyncedTabGroups, false\)/);
  const create = native.slice(native.indexOf('void TabGroupSyncDelegateDesktop::CreateLocalTabGroup('),
    native.indexOf('void TabGroupSyncDelegateDesktop::CloseLocalTabGroup('));
  assert.match(create, /IsOffTheRecord\(\).*local_group_id\(\)/);
  assert.match(create, /GetBoolean\(prefs::kAutoOpenSyncedTabGroups\)/);
  assert.match(create, /IsURLValidForSavedTabGroups[\s\S]*GetDefaultUrlAndTitle/);
  assert.match(create, /AddRestoredTab\([\s\S]*\/\*select=\*\/false[\s\S]*OpeningSource::kAutoOpenedFromSync/);
  assert.doesNotMatch(create, /ActivateTabAt|LoadIfNecessary|OpenTabInBrowser/);
  assert.match(native, /if \(!automatic && source != OpeningSource::kOpenedFromTabRestore\)/);
  assert.match(native, /\/\*is_collapsed=\*\/automatic/);
});

test('closing and restoring groups keep cloud membership separate from local presence', () => {
  const native = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8');
  assert.match(native, /counts\.at\(\*group\) == .*tab_count\(\)[\s\S]*CloseAllTabsInGroup\(\*group\)/);
  assert.match(native, /saved->saved_tabs\(\).size\(\) != range\.length\(\)/);
  assert.match(native, /contents->GetURL\(\) != saved->saved_tabs\(\)\[i\].url\(\)/);
  assert.match(native, /if \(matches\)\s*\+\s*sync->ConnectLocalTabGroup\(guid, local, tab_groups::OpeningSource::kConnectOnSessionRestore\)/);
});
