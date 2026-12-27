import {strict as assert} from 'node:assert';
import {readFileSync} from 'node:fs';
import {stripTypeScriptTypes} from 'node:module';
import {test} from 'node:test';
import {runInNewContext} from 'node:vm';

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const native = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8')
  .split('\n').filter(l => l.startsWith('+')).map(l => l.slice(1)).join('\n');
const body = browser.slice(browser.indexOf('  private groupListRows('), browser.indexOf('  @Builder\n  hubGroupList()'));
const factory = stripTypeScriptTypes('new class {\n'+body+'\n}');
function model() {
  const sent = [];
  const tabs = Array.from({length:6}, (_, i) => ({id:i,group:'local',groupName:'sample',url:'https://example.test/'+i}));
  const remote = {guid:'remote',title:'sample',urls:[''],color:2,revision:'29',updated:102,count:1};
  return Object.assign(runInNewContext(factory), {
    sent, savedGroups:[remote], hubTabs:()=>tabs, groupUpdates:[{group:'local',updated:100}],
    focusPane(priv){this.pane=priv}, showSavedGroups:()=>true, preferenceEnabled:()=>false, send:(...args)=>sent.push(args)
  });
}

test('open and saved groups are sorted by update time regardless of identical titles', () => {
  const page=model();
  const [saved,local]=page.groupListRows();
  assert.equal(saved.guid,'remote');
  assert.equal(saved.first,true);
  assert.equal(local.last,true);
  assert.equal(local.count,6);
  assert.equal(local.urls.length,4);
  page.openGroupRow(local);
  assert.equal(page.groupId,'local');
  assert.equal(page.pane,false);
  page.openGroupRow(saved);
  assert.deepEqual(page.sent,[['reopenSavedGroup','remote']]);
  page.groupUpdates[0].updated=103;
  assert.equal(page.groupListRows()[0].local.id,0);
  page.savedGroups=[];
  const [only]=page.groupListRows();
  assert.ok(only.first && only.last);
});

test('saved group delete needs confirmation and cannot act on a stale or locked row', () => {
  const page=model();
  const [row]=page.groupListRows();
  page.deleteGroupRow(row);
  assert.equal(page.groupPrompt.saved.guid,'remote');
  assert.equal(page.sent.length,0);
  page.savedGroups[0].revision='30';
  page.deleteSavedGroup(row);
  page.openGroupRow(row);
  const [fresh]=page.groupListRows();
  page.showSavedGroups=()=>false;
  page.deleteSavedGroup(fresh);
  page.openGroupRow(fresh);
  assert.equal(page.sent.length,0);
  page.showSavedGroups=()=>true;
  page.deleteSavedGroup(fresh);
  assert.deepEqual(page.sent,[['deleteSavedGroup','{"guid":"remote","revision":"30"}']]);
});

test('new history opt-in respects explicit group opt-out, registration and management', () => {
  const opt = native.slice(native.indexOf('action == "historySyncOptIn"'),native.indexOf('action == "phoneSignin"'));
  assert.match(opt,/MatchesAccount[\s\S]*revision_[\s\S]*CanChangeHistory/);
  assert.match(opt,/kSavedTabGroups[\s\S]*GetTypePrefStateForAccount\(groups\)[\s\S]*kEnabledOrDefault[\s\S]*Select\(\*service, syncer::GetUserSelectableTypeName\(groups\), true\)/);
  const select = native.slice(native.indexOf('static void Select(syncer::SyncService&'),native.indexOf('// Passwords and passkeys share'));
  assert.match(select,/Types\(service\)[\s\S]*IsTypeManagedByPolicy[\s\S]*IsTypeManagedByCustodian[\s\S]*SetSelectedType/);
});

test('native group menu excludes open, shared, pending restore or changed groups from deletion', () => {
  const menu=native.slice(native.indexOf('void SavedGroupAction('),native.indexOf('void CreatedGroup('));
  assert.match(menu,/IsOffTheRecord\(\)[\s\S]*ReadAllGroups\(\)[\s\S]*is_hidden\(\)[\s\S]*local_group_id\(\) && !PhoneGroupClosing/);
  assert.match(menu,/restoring_groups_[\s\S]*ContainsTabGroup\(item.first\)[\s\S]*!\(\*it\)->is_shared_tab_group\(\)/);
  assert.match(menu,/revision == base::NumberToString[\s\S]*CloseAllTabsInGroup[\s\S]*!current->local_group_id\(\)[\s\S]*!current->is_shared_tab_group\(\)[\s\S]*RemoveGroup\(guid\)/);
  assert.match(menu,/icons.size\(\) == 4[\s\S]*SchemeIsHTTPOrHTTPS[\s\S]*!url.has_username[\s\S]*!url.has_password[\s\S]*GetWithEmptyPath/);
});

test('list requires a saved identity, uses member activity and never deletes a collaboration', () => {
  const page = model();
  page.hubTabs()[1].lastActive = 200;
  assert.equal(page.groupListRows()[0].local.id, 0);
  page.groupUpdates = [];
  assert.deepEqual(Array.from(page.groupListRows(), x => x.guid), ['remote']);
  page.savedGroups[0].shared = true;
  const [row] = page.groupListRows();
  page.deleteGroupRow(row);
  page.deleteSavedGroup(row);
  assert.equal(page.groupPrompt, undefined);
  assert.deepEqual(page.sent, []);
  page.openGroupRow(row);
  assert.deepEqual(page.sent, [['reopenSavedGroup','remote']]);
});

function closureModel() {
  const start = browser.indexOf('  private resolveClosure(');
  const end = browser.indexOf('  private groupHubSelection(', start);
  const factory = stripTypeScriptTypes('new class {\n'+browser.slice(start,end)+'\n}');
  const sent = [];
  return Object.assign(runInNewContext(factory, { $r: (key,...args)=> [key,...args] }), {
    pageVisible:true, tabSheet:true, hubPrivate:false, nextSnackbar:0, snackbars:[],
    closureTabs:new Map(), sent, startSnackbarTimer(){},
    send:(action,json)=>sent.push([action,JSON.parse(json)])
  });
}

const hidden = (id, group, groupTitle='A') => ({id,group,groupTitle,saved:true,title:'member'});
test('group close uses the Android template including the unnamed and mixed-group cases', () => {
  const m=closureModel();
  assert.deepEqual(m.closureMessage([hidden(1,'g')]), ['app.string.phone_group_closed_saved','A']);
  assert.deepEqual(m.closureMessage([hidden(1,'g',''),hidden(2,'g','')]),
    ['app.string.phone_group_closed_saved','2 个标签页']);
  assert.deepEqual(m.closureMessage([{...hidden(1,'g'),saved:false}]),['app.string.phone_group_closed','A']);
  assert.deepEqual(m.closureMessage([{id:1,group:'g',title:'one'}]),['app.string.phone_tab_closed','one']);
  assert.deepEqual(m.closureMessage([hidden(1,'a'),hidden(2,'b'),{id:3}]),
    ['app.string.phone_groups_closed_saved','2 个标签页分组和 1 个标签页']);
});

test('revisit cancels only its original pending member IDs, even below a newer undo bar', () => {
  const m=closureModel();
  m.showClosure([hidden(1,'g'),hidden(2,'g'),hidden(3,'h')]);
  const old=m.snackbars[0];
  m.showClosure([{id:4,title:'single'}]);
  const newer=m.snackbars[0];
  m.removeClosureIds([1,2]);
  old.finish(false);
  assert.deepEqual(m.sent, []);
  assert.equal(m.snackbars[0],newer);
  m.dismissSnackbar(newer.id,true);
  m.dismissSnackbar(m.snackbars[0].id,false);
  assert.deepEqual(m.sent,[['undoPhoneClose',[4]],['commitPhoneClose',[3]]]);
  assert.equal(m.closureTabs.size,0);
});

test('undo window reopen followed by closing the same handles is safe against the old timer', () => {
  const m=closureModel();
  const group=[hidden(1,'g'),hidden(2,'g')];
  m.showClosure(group);
  const old=m.snackbars[0];
  m.removeClosureIds([1,2]);
  assert.equal(m.snackbars.length,0);
  m.showClosure(group);
  m.dismissSnackbar(old.id,false);
  old.finish(false);
  assert.deepEqual(m.sent,[]);
  m.dismissSnackbar(m.snackbars[0].id,true);
  assert.deepEqual(m.sent,[['undoPhoneClose',[1,2]]]);
});

test('closing remaining members first settles prior individual closures of that group only', () => {
  const m=closureModel();
  m.regularTabs=[{id:2,group:'g'},{id:4,group:'h'}];
  m.showClosure([{id:1,group:'g',title:'one'},{id:3,group:'h',title:'three'}]);
  m.commitMemberClosures([2]);
  assert.deepEqual(m.sent,[['commitPhoneClose',[1]]]);
  m.dismissSnackbar(m.snackbars[0].id,true);
  assert.deepEqual(m.sent,[['commitPhoneClose',[1]],['undoPhoneClose',[3]]]);
});

test('native closing groups cancel in place, detached groups reopen and empty hubs remain interactive', () => {
  const action = native.slice(native.indexOf('bool PhoneGroupClosing('),native.indexOf('void CreatedGroup('));
  assert.match(action,/pending->committing[\s\S]*pending->hiding_group != id[\s\S]*pending->saved_guid != saved.saved_guid/);
  assert.match(action,/action == "reopenSavedGroup"[\s\S]*SetAudioMuted[\s\S]*RemoveUserData[\s\S]*phoneResolvedClosures[\s\S]*reopened_group_ = local[\s\S]*else if [\s\S]*sync->OpenTabGroup/);
  assert.match(native,/state.Set\("emptyOverview", IsEmptyPhoneHubSlot\(active\)\)/);
  assert.match(native,/if \(from_empty\) FinishPhoneTabReopen/);
  assert.match(native,/changed.insert\(group\)[\s\S]*other->hiding_group != group[\s\S]*changed.contains\(\*pending->hiding_group\)/);
});
