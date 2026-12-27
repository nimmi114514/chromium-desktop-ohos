import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { runInNewContext } from 'node:vm';
import { test } from 'node:test';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const extract = (source, name) => {
  const start = source.indexOf('  private ' + name + '(');
  assert.ok(start >= 0, name);
  return source.slice(start, source.indexOf('\n  }', start) + 4);
};
const methods = ['useSelectedPages', 'selectedMembers', 'selectedWebMembers', 'finishMemberSelection', 'stripGroupAction', 'commitGroupName', 'newGroupMember', 'toolbarAction', 'toolbarGroupLabel', 'placeToolbarTab', 'dismissToolbarPopup', 'openToolbarMenu',
  'tabCanReturnToTop', 'groupModel', 'chooseGroup', 'nextGroupColor', 'addToGroup', 'mergeHubTabs', 'createdGroup',
  'promptGroup', 'confirmationKey', 'finishGroupAction', 'applyGroupAction', 'lastMemberAction',
  'privateGroupCommand', 'privateTabList', 'refreshPrivateTabs', 'preferenceEnabled', 'writePhoneSwitch',
  'memberDropTarget', 'dropMember', 'showSavedGroups', 'hubTabs', 'tileAction', 'hubCommand'].map(name => extract(browser, name)).join('\n');
const dialogs = read('PhoneGroupDialogs');
const helpers = dialogs.slice(dialogs.indexOf('const COLOR_NAMES'), dialogs.indexOf('@Component')).replaceAll('export ', '');
const code = stripTypeScriptTypes(helpers + '\nnew class {\n' + methods + '\n}');
function model(regularTabs = [], privateTabs = []) {
  const events = [];
  const obj = runInNewContext(code, { phoneHaptic:()=>{}, util:{generateRandomUUID:()=>'local'}, settingsPageSpring:{} });
  const page = Object.assign(obj, {
    regularTabs, tabSheet:true, privateMode:false, hubPrivate:!!privateTabs.length, groupHintCount:0, tabQuery:'',
    preferences:['skipGroupDelete','skipGroupTabRemove','skipGroupUngroup','skipGroupTabClose']
      .map(key => ({key, enabled:false, editable:true})),
    privatePages:new Map(privateTabs.map(t => [t.id, t])), privateIds:privateTabs.map(t => t.id),
    privateCommand(command, value) { this.privateGroupCommand(command,value); },
    getUIContext:() => ({animateTo(_cfg, apply) {apply();}}), lockCoversTabs:() => false,
    send(command, value) { events.push([command, JSON.parse(value)]); }
  });
  return {page,events};
}
const group = () => [{id:1,group:'x',groupName:'First',groupColor:4},{id:2,group:'x',groupName:'First',groupColor:4}];

test('the long press creation dialog opens only on a confirmed native group and keeps the dynamic title', () => {
  const {page,events} = model([{id:1}]);
  page.tileMenu = page.regularTabs[0];
  page.tileAction('group');
  assert.deepEqual(events,[['groupTabs',{ids:[1],color:0}]]);
  assert.equal(page.groupPrompt,undefined);
  page.regularTabs[0].group='created';
  page.createdGroup('created',false);
  assert.equal(page.groupPrompt.action,'create');
  assert.equal(page.groupPrompt.hint,true);
  page.finishGroupAction(true,'Work',5,false);
  assert.deepEqual(events[1],['nameGroup',{group:'created',title:'Work',color:5}]);
  page.groupHintCount=3;
  page.createdGroup('created',false);
  assert.equal(page.groupPrompt.hint,false);
  page.finishGroupAction(true,'',0,false);
  assert.equal(events.length,2);
});

test('existing groups offer the chooser while drag merges directly at the target and cannot join stale groups', () => {
  const tabs = [...group(), {id:3}, {id:4}];
  const {page,events} = model(tabs);
  page.chooseGroup([3],false);
  assert.deepEqual(page.groupPicker.ids,[3]);
  page.groupPicker=undefined;
  page.mergeHubTabs(tabs[2],tabs[0]);
  page.mergeHubTabs(tabs[2],tabs[3]);
  page.addToGroup([4],false,'missing');
  assert.deepEqual(events,[['groupTabs',{ids:[3],group:'x'}],['groupTabs',{ids:[4,3],target:4,color:0}]]);
});

test('whole group close is undoable and distinct from confirmed delete or ungroup', () => {
  const {page,events} = model(group());
  const perform = action => {page.tileMenu=page.regularTabs[0];page.tileAction(action);};
  perform('close');
  assert.deepEqual(events.shift(),['stagePhoneClose',[1,2]]);
  perform('ungroup');
  assert.equal(page.groupPrompt.action,'ungroup');
  page.finishGroupAction(false,'',0,true);
  assert.deepEqual(events.shift(),['phonePreferences',{skipGroupUngroup:true}]);
  perform('ungroup');
  assert.deepEqual(events.shift(),['ungroupAll',{group:'x',ids:[1,2]}]);
  perform('delete');
  assert.equal(page.groupPrompt.action,'delete');
  page.regularTabs.push({id:3,group:'x'});
  page.finishGroupAction(true,'',0,false);
  assert.equal(events.length,0);
  perform('delete');
  page.finishGroupAction(true,'',0,false);
  assert.deepEqual(events.shift(),['deleteGroup',{group:'x',ids:[1,2,3]}]);
});

test('last member has separate close and remove permissions and neither bypasses a group confirmation', () => {
  const {page,events} = model(group().slice(0,1));
  page.hubCommand({command:'close',ids:[1]});
  assert.equal(page.groupPrompt.action,'close');
  page.finishGroupAction(true,'',0,true);
  assert.deepEqual(events.shift(),['phonePreferences',{skipGroupTabClose:true}]);
  assert.deepEqual(events.shift(),['deleteGroup',{group:'x',ids:[1]}]);
  page.hubCommand({command:'ungroup',ids:[1]});
  assert.equal(page.groupPrompt.action,'remove');
  page.finishGroupAction(false,'',0,false);
  assert.equal(events.length,0);
});

test('private drag, rename, recolor, join and ungroup keep the target order and send nothing to the profile', () => {
  const tabs = [{id:1},{id:2},{id:3},{id:4}];
  const {page,events} = model([],tabs);
  page.mergeHubTabs(tabs[0],tabs[2]);
  assert.deepEqual([...page.privateIds],[2,3,1,4]);
  assert.equal(page.groupPrompt.hint,false);
  page.finishGroupAction(true,'Local',6,false);
  page.mergeHubTabs(tabs[1],tabs[2]);
  assert.deepEqual([...page.privateIds],[3,1,2,4]);
  assert.equal(tabs[1].groupColor,6);
  assert.equal(tabs[1].groupName,'Local');
  page.promptGroup('ungroup',tabs[0],true);
  assert.ok(tabs.every(t=>!t.group));
  assert.deepEqual(events,[]);
});

test('the same group menu serves the card and long press, with a different toolbar and shared permissions', () => {
  const menu = runInNewContext(stripTypeScriptTypes('new class {\n'+extract(read('PhoneTileMenu'),'actions')+'\n}'),{$r:s=>s});
  Object.assign(menu,{grouped:true,tab:group()[0],canSaveGroups:true});
  const actions = () => Array.from(menu.actions(),item => item.action);
  assert.deepEqual(actions(),['close','rename','ungroup','delete']);
  menu.incognito=true;
  assert.deepEqual(actions(),['close','rename','ungroup']);
  menu.incognito=false;
  menu.groupToolbar=true;
  assert.deepEqual(actions(),['selectGroup','rename','color','close','delete']);
  menu.tab.groupShared=true;
  assert.deepEqual(actions(),['close']);
});

test('dragging out requires the same live member and a successful drop inside the removal bar', () => {
  const {page,events} = model(group());
  let fallback = 0;
  Object.assign(page,{ groupId:'x',tileMoved:true,draggedTileId:1,tileSceneMatches:()=>true,
    dragTiles:()=>page.regularTabs,cancelTileTouch:()=>{},dropTile:()=>fallback++,
    getUIContext:()=>({px2vp:n=>n/2,getComponentUtils:()=>({getRectangleById:()=>({
      windowOffset:{x:20,y:900},size:{width:600,height:112}
    })})}) });
  const inside = {x:100,y:470};
  page.dropMember({x:100,y:449},0,1,true);
  page.dropMember(inside,0,1,false);
  page.dropMember(inside,1,0,true);
  assert.equal(fallback,3);
  assert.deepEqual(events,[]);
  page.dropMember(inside,0,1,true);
  assert.deepEqual(events,[['ungroup',1]]);
});

test('only an unlocked regular group list can display saved groups', () => {
  const {page} = model();
  page.groupsPane = true;
  assert.equal(page.showSavedGroups(),true);
  for (const [field,value] of Object.entries({groupsPane:false,tabSheet:false,tabQuery:'abc',hubPrivate:true,lockCoversTabs:()=>true})) {
    const before = page[field];
    page[field] = value;
    assert.equal(page.showSavedGroups(),false);
    page[field] = before;
  }
});

test('automatic opening updates immediately, ignores repeat values and respects a managed preference', () => {
  const {page,events} = model();
  const key = 'autoOpenSyncedTabGroups';
  page.preferences.push({key,editable:true,enabled:false});
  page.writePhoneSwitch(key,true);
  assert.equal(page.preferenceEnabled(key),true);
  page.writePhoneSwitch(key,true);
  page.writePhoneSwitch(key,false);
  assert.equal(page.preferenceEnabled(key),false);
  page.preferences.find(p=>p.key===key).editable = false;
  page.writePhoneSwitch(key,true);
  assert.equal(page.preferenceEnabled(key),false);
  assert.deepEqual(events,[['phonePreferences',{[key]:true}],['phonePreferences',{[key]:false}]]);
});

function toolbarModel(regular, priv = []) {
  const {page,events} = model(regular, priv);
  Object.assign(page,{tabSheet:false, privateMode:!!priv.length, activeId:1, pageVisible:true,
    stripMenuId:-1, windowWidth:360, windowHeight:760, toolbarAtBottom:() => false});
  const tab = page.groupModel(page.privateMode).find(t => t.id === 1);
  const popup = page.toolbarPopup = {kind:'tabs', id:1, group:tab.group, priv:page.privateMode};
  return {page,events,popup};
}

test('toolbar long presses follow the actual button, viewport and current model lock', () => {
  const {page} = toolbarModel([{id:1}]);
  page.dismissToolbarPopup();
  page.privateLocked = true;
  page.getUIContext = () => ({px2vp:v=>v/2,getComponentUtils:()=>({getRectangleById:()=>({
    windowOffset:{x:600,y:100},size:{width:96,height:96}})})});
  page.openToolbarMenu('tabs','button');
  assert.equal(page.toolbarPopup.x,108);
  assert.equal(page.toolbarPopup.edge,86);
  page.dismissToolbarPopup();
  page.toolbarAtBottom=()=>true;
  page.windowWidth=202;
  page.openToolbarMenu('tabs','button');
  assert.equal(page.toolbarPopup.width,186);
  assert.equal(page.toolbarPopup.edge,698);
  page.dismissToolbarPopup();
  page.lockCoversTabs=()=>true;
  page.openToolbarMenu('tabs','button');
  assert.equal(page.toolbarPopup,undefined);
});

test('toolbar rejects stale selection, pinned tabs and shared groups', () => {
  for (const extra of [{pinned:true},{group:'x',groupShared:true}]) {
    const {page,popup,events} = toolbarModel([{id:1,...extra}]);
    assert.equal(page.toolbarGroupLabel(popup),'');
    page.toolbarAction(popup,'group');
    assert.equal(events.length,0);
  }
  const {page,popup,events} = toolbarModel([{id:1},{id:2,group:'x'}]);
  assert.equal(page.toolbarGroupLabel(popup),'向分组添加标签页');
  page.toolbarAction(popup,'group');
  page.activeId=2;
  page.placeToolbarTab(page.groupPicker,'x');
  assert.equal(events.length,0);
});

test('toolbar moves an active group member directly and rejects a disappearing destination', () => {
  const {page,popup,events} = toolbarModel([{id:1,group:'x'},{id:2,group:'x'},{id:3,group:'y'}]);
  assert.equal(page.toolbarGroupLabel(popup),'将标签页移至分组');
  page.toolbarAction(popup,'group');
  const request=page.groupPicker;
  assert.equal(request.sourceGroup,'x');
  page.placeToolbarTab(request,'x');
  page.placeToolbarTab(request,'z');
  assert.equal(events.length,0);
  page.placeToolbarTab(request,'y');
  assert.deepEqual(events,[['groupTabs',{ids:[1],sourceGroup:'x',sourceCount:2,group:'y'}]]);
});

test('moving the last saved tab requires confirmation and rechecks its membership', () => {
  for (const result of ['cancel','changed','accept']) {
    const {page,popup,events} = toolbarModel([{id:1,group:'x'}]);
    assert.equal(page.toolbarGroupLabel(popup),'添加到新标签页组');
    page.toolbarAction(popup,'group');
    assert.equal(page.groupPrompt.action,'remove');
    if (result==='changed') page.regularTabs.push({id:2,group:'x'});
    page.finishGroupAction(result!=='cancel','',0,false);
    assert.equal(events.length,result==='accept'?1:0);
  }
});

test('splitting a private group keeps its remaining members contiguous and local', () => {
  const {page,popup,events} = toolbarModel([], [{id:2,group:'x'},{id:1,group:'x'},{id:3,group:'x'}]);
  page.toolbarAction(popup,'group');
  assert.deepEqual([...page.privateIds],[2,3,1]);
  assert.equal(page.groupPrompt.action,'create');
  assert.equal(events.length,0);
});

test('toolbar settings use existing navigation and dismiss before dispatch', () => {
  for (const kind of ['home','shortcut']) {
    const {page,popup} = toolbarModel([{id:1}]);
    popup.kind=kind;
    const route=[];
    page.action = (command, url) => {
      assert.equal(page.toolbarPopup,undefined);
      assert.equal(command,'open');
      assert.equal(url,'chrome://settings/');
      page.library='settings';
    };
    page.pushSetting = name => route.push(name);
    page.toolbarAction(popup,kind);
    assert.deepEqual(route,kind==='home'?['首页']:['外观','工具栏中的快捷方式']);
  }
});

test('close and new-tab actions stay bound to the menu owner and fire once', () => {
  for (const action of ['new','private','close']) {
    const {page,popup} = toolbarModel([{id:1},{id:2}]);
    const calls=[];
    page.switchMode = priv => calls.push(priv);
    page.closeStripTab = id => calls.push(id);
    page.activeId=2;
    page.toolbarAction(popup,action);
    assert.equal(calls.length,0);
    page.activeId=1;
    page.toolbarPopup=popup;
    page.toolbarAction(popup,action);
    page.toolbarAction(popup,action);
    assert.deepEqual(calls,[action==='close'?1:action==='private']);
  }
});

test('group panel does not intercept input and moves a background member, not the current page', () => {
  assert.doesNotMatch(browser,/\.overlay\(this\.memberDropBar/);
  assert.match(browser,/this\.memberDropBar\(\)\s*\}\.id\('phoneGroupPanel'\)/);
  const {page,events} = model([...group(),{id:3,group:'y'}]);
  Object.assign(page,{groupId:'x',activeId:1,tileMenu:page.regularTabs[1]});
  page.tileAction('select');
  assert.equal(page.selectingMembers,true);
  assert.deepEqual([...page.chosenTabs],[2]);
  page.selectingMembers=false;
  page.tileMenu=page.regularTabs[1];
  page.tileAction('group');
  assert.equal(page.groupPicker.fromGroupDialog,true);
  page.groupId='y';
  page.placeToolbarTab(page.groupPicker,'y');
  assert.equal(events.length,0);
  page.groupId='x';
  page.placeToolbarTab(page.groupPicker,'y');
  assert.deepEqual(events,[['groupTabs',{ids:[2],sourceGroup:'x',sourceCount:2,group:'y',fromGroupDialog:true}]]);
  assert.equal(page.groupId,'');
});

test('member menu matches the available destinations and selects the pressed member', () => {
  const menu = runInNewContext(stripTypeScriptTypes('new class {\n'+extract(read('PhoneTileMenu'),'actions')+'\n}'),{$r:s=>s});
  Object.assign(menu,{grouped:false,tab:{id:2,group:'x',url:'about:blank'}});
  assert.equal(menu.actions()[0].label,'添加到新标签页组');
  menu.hasGroups=true;
  assert.equal(menu.actions()[0].label,'将标签页移至分组');
  assert.deepEqual(Array.from(menu.actions(),item=>item.action),['group','select','close']);
});

test('group plus preserves the original group even after the panel closes and saves edits first', () => {
  const {page,events} = model(group());
  Object.assign(page,{groupId:'x',groupFromPage:true,editingGroup:{group:'x',title:' Updated '},
    editingGroupPrivate:false,hideVisibleKeyboard(){},resetTabMotion(){},changeModel(){}});
  page.newGroupMember();
  assert.equal(page.tabSheet,false);
  assert.deepEqual(events,[['nameGroup',{group:'x',title:'Updated'}],['newInGroup',{group:'x'}]]);
  page.newGroupMember();
  assert.equal(events.length,2);
});

test('strip group menu actions stay on the pressed group and cancel stale operations', () => {
  const {page,events} = model([...group(),{id:3,group:'y'}]);
  Object.assign(page,{tabSheet:false,stripMenuPrivate:false,stripMenuId:1,stripMenuGroup:'x',
    pageCommand(command,value){this.send(command,value);}});
  page.stripGroupAction(page.regularTabs[2],'new');
  assert.equal(events.length,0);
  page.stripGroupAction(page.regularTabs[0],'edit','Edited');
  page.stripGroupAction(page.regularTabs[0],'new');
  page.stripGroupAction(page.regularTabs[0],'close');
  assert.deepEqual(events,[['nameGroup',{group:'x',title:'Edited'}],['newInGroup',{group:'x'}]]);
  page.stripMenuId=1;
  page.stripGroupAction(page.regularTabs[0],'close');
  assert.deepEqual(events.at(-1),['stagePhoneClose',[1,2]]);
});

test('member selection menu operates only on selected members of this group, in model order', () => {
  const tabs = [
    {id:2,group:'x',url:'https://example.org/2',previewKey:'k2'},
    {id:3,group:'x',url:'about:blank'},
    {id:1,group:'x',url:'https://example.org/1',previewKey:'k1'},
    {id:4,group:'y',url:'https://example.org/4'}
  ];
  const {page,events} = model(tabs);
  Object.assign(page,{groupId:'x',activeId:4,selectingMembers:true,chosenTabs:[1,4],shareSelection:value=>events.push(value)});
  page.selectedMembers('toggleAll');
  assert.deepEqual([...page.chosenTabs],[2,3,1]);
  page.selectedMembers('toggleAll');
  assert.equal(page.chosenTabs.length,0);
  page.chosenTabs=[4,1,2,3];
  page.selectedMembers('share');
  assert.equal(events.shift(),'1. https://example.org/2\n2. https://example.org/1');
  assert.equal(page.selectingMembers,true);
  page.selectedMembers('bookmark');
  const [command,params]=events.shift();
  assert.equal(command,'bookmark');
  assert.deepEqual(params.selected,[{tile:2,key:'k2'},{tile:1,key:'k1'}]);
  assert.match(params.title,/^新建文件夹 - /);
  assert.equal(page.selectingMembers,false);
});

test('selection toolbar disables commands without a usable selection', () => {
  const src=read('PhoneTileMenu');
  const menu=runInNewContext(stripTypeScriptTypes('new class {\n'+extract(src,'actions')+'\n'+extract(src,'available')+'\n}'),{$r:s=>s});
  Object.assign(menu,{groupToolbar:true,selecting:true,selected:0,webSelected:false});
  assert.deepEqual(Array.from(menu.actions(),item=>item.action),['toggleAll','close','ungroup','bookmark','share']);
  assert.deepEqual(Array.from(menu.actions(),item=>menu.available(item.action)),[true,false,false,false,false]);
  menu.selected=2;
  menu.allSelected=true;
  assert.equal(menu.actions()[0].label,'取消全选');
  assert.deepEqual(Array.from(menu.actions(),item=>menu.available(item.action)),[true,true,true,false,false]);
});

test('the group removal target follows the bottom of the actual grid, even during entrance', () => {
  assert.match(browser,/@State private draggedTileId/);
  const {page} = model(group());
  Object.assign(page,{groupId:'x',tileMoved:true,draggedTileId:2,tileSceneMatches:()=>true,
    getUIContext:()=>({px2vp:n=>n/2,getComponentUtils:()=>({getRectangleById:key=>{
      assert.equal(key,'phoneGroupGrid');
      return {windowOffset:{x:20,y:120},size:{width:600,height:1200}};
    }})})});
  assert.equal(page.memberDropTarget({x:80,y:603}),false);
  assert.equal(page.memberDropTarget({x:80,y:604}),true);
  assert.equal(page.memberDropTarget({x:80,y:661}),false);
  assert.equal(page.memberDropTarget({x:311,y:650}),false);
});
