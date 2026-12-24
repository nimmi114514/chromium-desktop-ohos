// Run with Node 22.13+. Test the actual ArkTS request/port and picker code,
// without a browser profile, network, device credentials, or a real website.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const channel = read('PhonePrivateFill').replace(/^import .*;$/gm, '');
const browser = read('PhoneBrowser');
const methods = ['canFillPrivate', 'schedulePrivateFill', 'stopPrivateFill', 'receivePrivatePasswords',
  'openPrivateSheet', 'choosePrivatePassword', 'acceptAccessory', 'commitPrivateFill',
  'updateKeyboardHeight', 'observeSheetViewport', 'updateSheetViewport', 'canOfferAccessory', 'systemFillResult', 'requestSystemFill']
  .map(name => {
    const start = browser.indexOf('  private ' + name + '(');
    const end = browser.indexOf('\n  }', start);
    assert.ok(start > 0 && end > start, name);
    return browser.slice(start, end + 4);
  });
const hide = browser.indexOf('  private onKeyboardDidHide =');
assert.ok(hide > 0);
methods.push(browser.slice(hide, browser.indexOf('\n  };',hide)+5));
const src = stripTypeScriptTypes(channel + '\nclass Browser {\n' + methods.join('\n') + '\n}');
const origin = 'https://login.test:8443';
const address = origin + '/sign-in?token=never-send-this';
const bounds = {left:4, top:6, width:120, height:44};
const form = {origin, passwordFocused:false, usernameBounds:bounds, passwordBounds:bounds};

function setup() {
  const timers = new Map(), requests = [], delivered = [], ports = [], sheets = [];
  const manager = {
    AutoFillType:{PASSWORD:1, USER_NAME:2}, AutoFillTriggerType:{AUTO_REQUEST:0},
    requestAutoFill(ui, req, callbacks) { this.request = req; this.callbacks = callbacks; }
  };
  let serial = 0;
  const sdk = {
    url: {URL}, webview: {SecurityLevel:{SECURE:1}}, privateFillSerial: 0,
    deviceInfo:{sdkApiVersion:26}, autoFillManager:manager,
    setTimeout(fn, ms) { timers.set(++serial, {fn,ms}); return serial; },
    clearTimeout(id) { timers.delete(id); },
    DialogAlignment:{Bottom:1,Center:2}, KeyboardAvoidMode:{NONE:'none',DEFAULT:'default'}, PhoneSiteDialog: props=>props,
    CustomDialogController:class {
      constructor({builder,keyboardAvoidMode}) {
        this.model=builder.model; this.answer=builder.answer;
        this.observeViewport=builder.observeViewport; this.avoid=keyboardAvoidMode;
      }
      open() { sheets.push(this); }
      close() { this.closed=true; }
    }
  };
  function advance(ms) {
    for (const [id,t] of [...timers]) if (t.ms === ms) { timers.delete(id); t.fn(); }
  }
  const Browser = Function(...Object.keys(sdk), src.replace(/export /g,'') + '\nreturn Browser;')(...Object.values(sdk));
  const controller = {
    current:address, security:1,
    getUrl(){return this.current;}, getSecurityLevel(){return this.security;},
    createWebMessagePorts(){
      const port={onMessageEvent(fn){this.receive=fn;},postMessageEvent(v){delivered.push(v);},close(){this.closed=true;}};
      ports.push(port);
      return [port,{}];
    },
    postMessage(name, transferred, dest){
      assert.equal(name,'chromium.private.login.v1');
      assert.equal(dest,origin);
      assert.equal(transferred.length,1);
    }
  };
  const page=Object.assign(new Browser(), {
    privateMode:true, pageVisible:true, activeId:4, activePrivate:4, keyboardHeight:0, widget:1,
    privatePages:new Map([[4,{controller,attached:true,url:address}]]),
    nativeScene(){return '';},themeMode(){return 1;},hideVisibleKeyboard(){this.keyboardHeight=0;},
    getUIContext(){return {vp2px:n=>n,getHostContext:()=>({abilityInfo:{bundleName:'test'}})};},
    showNotice(){},send(name,value){ assert.equal(name,'privatePasswords'); requests.push(JSON.parse(value)); }
  });
  function start(){
    page.updateKeyboardHeight(300);
    advance(60);
    return ports.at(-1);
  }
  function reply(kind,step,extra={}) {
    page.receivePrivatePasswords({kind, step, session:page.privateChannel?.session,...extra});
  }
  function offer(){
    const port=start();
    port.receive(JSON.stringify(form));
    reply('passwordBar',1,{accounts:['example']});
    return port;
  }
  return {page,controller,advance,start,reply,offer,manager,ports,sheets,requests,delivered,timers};
}

test('private IME sends only the canonical origin after a valid form and never auto-fills',()=>{
  const p=setup(), port=p.start();
  assert.deepEqual(p.requests,[]);
  port.receive(JSON.stringify(form));
  assert.deepEqual(p.requests,[{action:'start',session:1,origin}]);
  p.reply('passwordBar',1,{accounts:['example']});
  assert.deepEqual(p.delivered,[]);
  assert.equal(p.page.privateBar.privateLogin,true);
  assert.equal(p.page.fillingBar,undefined);
  p.page.acceptAccessory(p.page.privateBar,'0');
  assert.deepEqual(p.requests.at(-1),{action:'choose',session:1,step:1,choice:'0'});
  p.reply('picked',2,{username:'example',password:'fictional'});
  assert.deepEqual(p.delivered,['check']);
  port.receive('ready');
  assert.deepEqual(JSON.parse(p.delivered[1]),{origin,username:'example',password:'fictional'});
  port.receive('filled');
  assert.ok(port.closed);
  assert.equal(p.page.privateChannel,undefined);
  assert.equal(p.timers.size,0);
  assert.ok(!JSON.stringify(p.requests).includes('fictional'));
});

test('no query from an inactive tab, a certificate error, a non-login or mismatched origin',()=>{
  for(const change of [p=>p.page.privateLocked=true,p=>p.page.tabSheet=true,p=>p.page.activeId=8,
    p=>p.page.pageVisible=false,p=>p.controller.security=2,p=>p.controller.current=origin+'/other']) {
    const p=setup();change(p);
    assert.equal(p.start(),undefined);
    assert.ok(!p.requests.some(r=>r.action==='start'));
  }
  for(const message of ['unavailable',JSON.stringify({...form,origin:'https://login.test'}),
    JSON.stringify({...form,passwordBounds:{...bounds,width:0}})]) {
    const p=setup(), port=p.start();port.receive(message);
    assert.ok(port.closed);
    assert.ok(!p.requests.some(r=>r.action==='start'));
  }
});

test('close, reopen and change focus reject a stale button or a late native reply',()=>{
  const p=setup(), first=p.offer(), old=p.page.privateBar;
  p.page.acceptAccessory(old,'dismiss');
  assert.ok(first.closed);
  p.page.updateKeyboardHeight(0);
  const second=p.offer();
  p.page.acceptAccessory(old,'0');
  p.reply('picked',2,{username:'example',password:'fictional',session:1});
  assert.equal(p.page.privateStage,'bar');
  assert.equal(p.page.privateBar.id,-2);
  second.receive('expired');
  assert.equal(p.page.privateBar,undefined);
  assert.ok(!p.requests.some(r=>r.action==='choose'));
});

test('all passwords and cross-site confirmation are separate one-use steps; cancel never fills',()=>{
  const p=setup();p.offer();
  p.page.acceptAccessory(p.page.privateBar,'choose');
  assert.equal(p.sheets[0].model.kind,'passwordSources');
  assert.equal(p.sheets[0].avoid,'default');
  p.sheets[0].answer('all');
  p.reply('allPasswords',2,{rows:[{title:'https://other.test',subtitle:'example'}]});
  assert.equal(p.sheets[1].avoid,'none');
  Object.assign(p.page,{windowHeight:780,topInset:40,bottomInset:20,keyboardHeight:600,
    getUIContext:()=>({px2vp:n=>n/2})});
  const sizes=[];
  const detach=p.sheets[1].observeViewport((...args)=>sizes.push(args));
  p.page.onKeyboardDidHide();
  assert.deepEqual(sizes,[[740,300,20],[740,0,20]]);
  detach();
  p.sheets[0].answer('0');
  assert.equal(p.requests.at(-1).choice,'all');
  p.sheets[1].answer('0');
  p.reply('confirmation',3,{body:'example'});
  assert.equal(p.sheets[2].avoid,'default');
  p.sheets[2].answer('deny');
  assert.equal(p.requests.at(-1).action,'cancel');
  assert.ok(p.sheets.every(s=>s.closed));
  assert.deepEqual(p.delivered,['cancel']);
});

test('a changed address, lock, tab switch or certificate change during commit invalidates the port',()=>{
  for(const change of [p=>p.controller.current=origin+'/other',p=>p.controller.security=2,
    p=>p.page.activePrivate=5,p=>p.page.privateLocked=true,p=>p.page.privateMode=false]) {
    const p=setup(),port=p.offer();
    p.page.acceptAccessory(p.page.privateBar,'0');
    p.reply('picked',2,{username:'example',password:'fictional'});
    change(p);port.receive('ready');
    assert.deepEqual(p.delivered,['check','cancel']);
    assert.ok(port.closed);
  }
});

test('vault result uses its own tab and provider, without a second native authentication or regular reply',()=>{
  for (const cancel of [false,true]) {
    const p=setup(),port=p.offer();
    p.page.acceptAccessory(p.page.privateBar,'choose');
    p.sheets[0].answer('vault');
    const request=p.manager.request.viewData;
    assert.equal(request.pageUrl,origin);
    assert.deepEqual(request.pageNodeInfos.map(n=>n.value),['','']);
    if(cancel)p.page.stopPrivateFill();
    p.manager.callbacks.onSuccess({...request,pageNodeInfos:request.pageNodeInfos.map(n=>({...n,value:n.id===1?'example':'fictional'}))});
    port.receive('ready');
    if(cancel) assert.deepEqual(p.delivered,['cancel']);
    else {
      assert.equal(JSON.parse(p.delivered[1]).password,'fictional');
      port.receive('filled');
    }
    assert.deepEqual(p.requests.map(r=>r.action),['start','cancel']);
  }
});

test('the IME dismisses a live suggestion, not an open picker; expiry cancels the picker',()=>{
  const p=setup(),first=p.offer();
  p.page.onKeyboardDidHide();
  assert.ok(first.closed);
  assert.equal(p.page.privateBar,undefined);
  const second=p.offer();
  p.page.acceptAccessory(p.page.privateBar,'choose');
  p.page.onKeyboardDidHide();
  assert.equal(p.page.privateStage,'passwordSources');
  p.advance(120000);
  assert.ok(second.closed);
  assert.ok(p.sheets[0].closed);
  p.sheets[0].answer('0');
  assert.ok(!p.requests.some(r=>r.action==='choose'));
});

test('the picker remains usable without matches and forwards a confirmed selection only once',()=>{
  const p=setup(),port=p.start();
  port.receive(JSON.stringify(form));
  p.reply('passwordBar',1,{accounts:[]});
  assert.ok(p.page.privateBar.hasLoginForm);
  p.page.acceptAccessory(p.page.privateBar,'choose');
  p.sheets[0].answer('all');
  p.reply('allPasswords',2,{rows:[{title:'https://other.test',subtitle:'example'}]});
  p.sheets[1].answer('0');
  p.reply('confirmation',3);
  p.sheets[2].answer('allow');
  p.sheets[2].answer('allow');
  assert.deepEqual(p.requests.slice(1).map(r=>[r.choice,r.step]),[['all',1],['0',2],['allow',3]]);
  p.reply('picked',4,{username:'example',password:'fictional'});
  port.receive('ready');
  port.receive('filled');
  assert.equal(p.delivered.filter(d=>d.includes('fictional')).length,1);
  assert.ok(port.closed);
});
