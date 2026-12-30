// Exercise the actual ArkTS handlers with a deterministic picker and focus queue.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['systemFillResult', 'resumeSystemFill', 'requestSystemFill',
  'removeSiteDialog', 'dismissSiteDialogs', 'finishSiteDialog', 'privatePasswordContext',
  'answerPrivateMenu', 'closePrivatePasswordMenu', 'clearPrivateSelection'].map(name => {
  const begin = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', begin);
  assert.ok(begin >= 0 && end > begin, name);
  return source.slice(begin, end + 4);
});
const factory = new Function('url', 'autoFillManager', 'DeviceUserAuthAdapter', 'setTimeout', 'clearTimeout',
  stripTypeScriptTypes('const deviceInfo={sdkApiVersion:26}, ContextMenuInputFieldType={Password:2}, ' +
  'ContextMenuEditStateFlags={CAN_PASTE:4,CAN_SELECT_ALL:8}; class Page {\n' +
  methods.join('\n') + '\n}') + '\nreturn Page;');
const origin = 'https://site.example:8443';
const user = {id:1, autoFillType:2, value:'demo'};
const password = {id:2, autoFillType:1, value:'sample-only'};
const ok = {bundleName:'test.phone', pageUrl:origin, pageNodeInfos:[password, user]};

function setup() {
  const tasks = new Map();
  let id = 0;
  const sdk = {
    AutoFillType:{USER_NAME:2, PASSWORD:1}, AutoFillTriggerType:{AUTO_REQUEST:0, MANUAL_REQUEST:1},
    requestAutoFill(ui, request, callbacks) { Object.assign(sdk, {request, callbacks}); }
  };
  class Auth {
    checkBiometricAvailable(fn) { fn(true, 1); }
    startUserAuth(prompt, fn) { sdk.auth = fn; }
  }
  const Page = factory({URL}, sdk, Auth,
    (fn, delay) => { tasks.set(++id, {fn, delay}); return id; }, t => tasks.delete(t));
  const replies = [];
  const bounds = {left:0, top:1, width:240, height:40};
  const model = {id:32, tab:7, origin, kind:'credentialFill', hasUsername:true,
    usernameBounds:bounds, passwordBounds:bounds};
  const page = Object.assign(new Page(), {
    privateMode:false, pageVisible:true, activeId:7, sitePromptId:model.id, siteDialogQueue:[model], surfaceBounds:bounds,
    getUIContext:() => ({showAlertDialog:dialog=>{sdk.dialog=dialog;}, getHostContext:() => ({abilityInfo:{bundleName:'test.phone'}}), vp2px:v => v}),
    send(action, data) { replies.push(JSON.parse(data)); }, showNextSiteDialog(){},
    showNotice(text) { this.notice = text; }
  });
  return {page, replies, tasks, sdk, model};
}

test('vault survives the picker hiding the ability and fills once after window focus', () => {
  const {page, replies, tasks, sdk, model} = setup();
  page.requestSystemFill(model);
  assert.equal(sdk.request.triggerType,0);
  assert.deepEqual(sdk.request.viewData.pageNodeInfos.map(n=>[n.id,n.autoFillType,n.value]), [[1,2,''],[2,1,'']]);
  page.pageVisible=false;
  page.dismissSiteDialogs(true);
  sdk.callbacks.onSuccess({...ok, pageUrl:origin+'/sign-in'});
  assert.equal(replies.length,0);
  assert.equal(tasks.get(page.fillResume).delay,50);
  page.pageVisible=true;
  tasks.get(page.fillResume).fn();
  sdk.callbacks.onSuccess(ok);
  assert.equal(replies.length,1);
  assert.deepEqual(JSON.parse(replies[0].decision), {username:user.value,password:password.value});
  assert.equal(tasks.size,0);
});

test('system response rejects wrong origin, port, provider, conflicting IDs and duplicate fields', () => {
  const {page,model} = setup();
  for (const bad of [{pageUrl:'https://site.example'}, {pageUrl:origin+'.evil.example'},
    {pageUrl:'http://site.example:8443'}, {bundleName:'other.app'}, {pageNodeInfos:[password]},
    {pageNodeInfos:[password,password]}, {pageNodeInfos:[{...password,id:7}]}]) {
    assert.equal(page.systemFillResult(model, 'test.phone', {...ok,...bad}), '');
  }
  const value = page.systemFillResult({...model,passwordFocused:true},'test.phone',{...ok,pageNodeInfos:[password]});
  assert.deepEqual(JSON.parse(value),{username:'',password:password.value});
});

test('a tab change, navigation cancellation, failure or timeout never transfers the selection', () => {
  for (const cancel of [
    p => {p.page.activeId=8;}, p => {p.page.privateMode=true;}, p => p.page.dismissSiteDialogs(),
    p => p.sdk.callbacks.onFailure(), p => p.tasks.get(p.page.fillTimeout).fn()
  ]) {
    const state=setup();
    state.page.requestSystemFill(state.model);
    cancel(state);
    state.sdk.callbacks.onSuccess(ok);
    assert.deepEqual(state.replies,[{id:32,decision:'dismiss'}]);
  }
});

function incognito() {
  const {page,sdk,replies}=setup();
  const calls=[];
  const tab={url:origin,attached:true,controller:{ getUrl:()=>tab.url }};
  Object.assign(page,{privateMode:true,activePrivate:5,privatePages:new Map([[5,tab]])});
  const event={param:{isEditable:()=>true,getInputFieldType:()=>2,getEditStateFlags:()=>12},
    result:{requestPasswordAutoFill:()=>calls.push('fill'),closeContextMenu:()=>calls.push('close')}};
  return {page,sdk,replies,calls,tab,event};
}

test('private password menu requires explicit intent and calls only ArkWeb', () => {
  const {page,event,tab,calls,replies}=incognito();
  tab.url='http://site.example'; assert.equal(page.privatePasswordContext(5,event),false);
  tab.url=origin; assert.equal(page.privatePasswordContext(5,event),true);
  assert.deepEqual(calls,[]);
  page.answerPrivateMenu('vault');
  assert.deepEqual(calls,['fill','close']);
  assert.deepEqual(replies,[]);
});

test('private selection uses system authentication even with browser reauthentication enabled', () => {
  for (const change of ['success','navigate','lock','reselect','background']) {
    const {page,event,tab,sdk,calls}=incognito();
    page.passwordAuthEnabled=true;
    page.privatePasswordContext(5,event);
    if(change==='navigate') tab.url=origin+'/other';
    if(change==='lock') page.privateLocked=true;
    if(change==='reselect') page.clearPrivateSelection();
    if(change==='background') page.pageVisible=false;
    page.answerPrivateMenu('vault');
    assert.equal(sdk.auth,undefined);
    assert.deepEqual(calls,change==='success'?['fill','close']:['close']);
  }
});

test('partial replies preserve other fields and need confirmation for visible text', () => {
  for (const passwordFocused of [false,true]) {
    const {page,sdk,replies,model}=setup();
    model.passwordFocused=passwordFocused;
    page.requestSystemFill(model);
    sdk.callbacks.onSuccess({ ...ok, pageNodeInfos:passwordFocused ?
      [{...user,value:''},password] : [user,{...password,value:''}] });
    if (!passwordFocused) {
      assert.equal(replies.length,0);
      assert.ok(!sdk.dialog.message.includes(user.value));
      sdk.dialog.secondaryButton.action();
    }
    assert.deepEqual(JSON.parse(replies[0].decision), passwordFocused ?
      {username:'',password:password.value} : {username:user.value,password:''});
    assert.equal(page.systemFillResult(model,'test.phone',{...ok,pageNodeInfos:[passwordFocused?user:password]}),'');
  }
});

test('a lone value explicitly picked for the wrong field cannot be revealed without confirmation', () => {
  const {page,model,sdk,replies}=setup();
  page.requestSystemFill(model);
  sdk.callbacks.onSuccess({...ok,pageNodeInfos:[{...user,value:password.value}]});
  assert.equal(replies.length,0);
  sdk.dialog.cancel();
  assert.deepEqual(replies,[{id:model.id,decision:'dismiss'}]);
});


test('a native private picker is bound to the exact unlocked widget through a focus change', () => {
  for (const outcome of ['same', 'newSession', 'locked', 'regular']) {
    const {page, replies, tasks, sdk, model} = setup();
    const privateReplies = [];
    page.sendPrivate = (action, data) => privateReplies.push(JSON.parse(data));
    page.privateMode = true;
    page.privateWidget = model.privateWidget = 61;
    page.requestSystemFill(model);
    page.pageVisible = false;
    page.dismissSiteDialogs(true);
    sdk.callbacks.onSuccess(ok);
    assert.equal(privateReplies.length, 0);
    page.pageVisible = true;
    if (outcome === 'newSession') page.privateWidget++;
    if (outcome === 'locked') page.privateLocked = true;
    if (outcome === 'regular') page.privateMode = false;
    tasks.get(page.fillResume).fn();
    assert.deepEqual(replies, []);
    if (outcome === 'same') assert.deepEqual(JSON.parse(privateReplies[0].decision), {username:user.value,password:password.value});
    else if (outcome === 'newSession') assert.deepEqual(privateReplies, []);
    else assert.equal(privateReplies[0].decision, 'dismiss');
  }
});
