import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const desktop = 'chromium/src/main/';
const web = 'web_engine/src/main/ets/';
const view = 'ohos.want.action.viewData';
const doc = 'file://docs/storage/Users/currentUser/Download/';
const provider = 'file://com.example.provider/grant/sample.MHT';
const uuid = '95c65290-7ec8-42fa-9c18-7d5da97d732a';
const code = stripTypeScriptTypes([
  read(web + 'utils/FileOpen.ets'),
  read(web + 'ability/WebAbility.ets'),
  read(desktop + 'ets/Application/AbilityStage.ets')
].join('\n').replace(/^import .*;$/gm, '').replace(/export (default )?/g, ''), { mode:'transform' });

test('the desktop file chooser has one receiver and matches phone UTD and MIME declarations', () => {
  const desktopManifest = JSON.parse(read(desktop + 'module.json5').replace(/,\s*([}\]])/g, '$1'));
  const phoneManifest = JSON.parse(read('phone/module.json5'));
  function filters(manifest) {
    return manifest.module.abilities.flatMap(a => (a.skills || []).filter(s => s.actions.includes(view))
      .flatMap(s => s.uris.filter(u => u.scheme === 'file').map(u => [a.name, u])));
  }
  const rows = filters(desktopManifest);
  assert.deepEqual(rows, filters(phoneManifest));
  assert.equal(rows.length, 88);
  assert.ok(rows.every(([name, u]) => name === 'EntryAbility' && u.linkFeature === 'FileOpen'));
});

function device(io = {}) {
  const notices = [], launches = [], logs = [], copied = [], closed = [], timers = new Map();
  let widget = 0, serial = 0;
  class WebBaseAbility {
    context = {abilityInfo:{bundleName:'com.example.ohos.chromium'},getApplicationContext:()=>({tempDir:'/app/temp'})};
    onCreate(want) { launches.push(want); }
    getWindow() { return {getUIContext:()=>({getPromptAction:()=>({showToast:args=>notices.push(args.message)})})}; }
    nativeContext = {
      hasBrowserMainStarted:()=>!!widget, GetLastActiveWidgetId:()=>widget,
      ExecuteCommand:(cmd, args)=>launches.push([cmd,args.user_data,args.url])
    };
  }
  class WebAbilityStage { onAcceptWant(want) { return want; } }
  const env = {
    WebBaseAbility, WebAbilityStage, AbilityManager:0, DisplayAdapter:1, PermissionManagerAdapter:2,
    DeviceInfoAdapter:3, AppLifecycleAdapter:4, kTitleBarHeightVP:{kDefault:0}, ConfigData:{WINDOW_PREFIX:'browser'},
    CommandType:{kOpenURL:1,kNewWindow:2}, AbilityConstant:{LaunchReason:{CONTINUATION:3}}, WebStatus:{kDestroy:4},
    kvManager:{init(){}}, Inject:{get:()=>({initPermissions(){},getWebStatus:()=>0})},
    LogUtil:{info:(...args)=>logs.push(...args)}, $r:id=>id,
    setTimeout:fn=>{timers.set(++serial,fn);return serial;}, clearTimeout:id=>timers.delete(id),
    fileIo:{
      OpenMode:{READ_ONLY:0}, access:async()=>true, listFile:async()=>[],
      open:async()=>({fd:42}), stat:async()=>({isFile:()=>true,size:12}),
      copyFile:async(fd, path)=>copied.push([fd,path]), close:async f=>closed.push(f.fd), ...io
    },
    util:{generateRandomUUID:()=>uuid}, statfs:{getFreeSize:async()=>1024**3}
  };
  const [WebAbility, Stage] = runInNewContext(code+'\n;[WebAbility, MyAbilityStage]',env);
  const ability = new WebAbility();
  ability.xcomponentId='browser17';
  ability.updateWebAppIcon=()=>{};
  return {ability, stage:new Stage(), launches, notices, logs, copied, closed,
    ready(id){widget=id; for (const fn of [...timers.values()]) fn();timers.clear();}};
}

test('desktop FileOpen strips startup arguments, defers to the receiving window and decodes once', async()=>{
  const {ability, stage, launches, notices, logs, copied, closed, ready} = device();
  const name='中文 # %20 +.HTML';
  const want={uri:doc+encodeURIComponent(name),action:view,type:'text/html',
    parameters:{instanceKey:'untrusted',openInNewWindow:true,cmdArgs:['--test']}};
  assert.deepEqual(Object.keys(stage.onAcceptWant(want)),[]);
  ability.onCreate(want,{});
  assert.deepEqual(Object.keys(launches.shift()),[]);
  ability.onNewWant({uri:provider,type:'general.web-archive',action:view},{});
  await ability.files;
  assert.deepEqual(launches,[]);
  ready(99);
  await ability.files;
  const target='/app/temp/desktop-open/'+uuid+'.mht';
  assert.deepEqual(launches,[[1,'17/openFile',doc.slice(11)+name],[1,'17/openFile',target]]);
  assert.deepEqual(copied,[[42,target]]);
  assert.deepEqual(closed,[42,42]);
  assert.deepEqual(notices,[]);
  assert.ok(!logs.join('').includes(name) && !logs.join('').includes(provider));
  const webWant={uri:'https://example.test/',parameters:{instanceKey:'browser17'}};
  assert.equal(stage.onAcceptWant(webWant),webWant);
  ability.onNewWant(webWant,{});
  assert.deepEqual(launches.at(-1),[2,undefined,webWant.uri]);
});

test('desktop rejects unsupported, mismatched and ungranted requests without breaking later opens',async()=>{
  const {ability, ready, launches, notices, closed}=device({
    open:async uri=>{if(uri===provider)throw Error('revoked');return {fd:42};}
  });
  ready(17);
  for (const uri of [doc+'data.zip', doc+'%2e%2e/private.pdf', 'file:///data/storage/private.pdf',
    'file://com.example.ohos.chromium/path/doc.pdf',provider]) ability.onNewWant({uri,action:view},{});
  ability.onNewWant({uri:doc+'doc.pdf',action:view,type:'text/html'},{});
  ability.onNewWant({uri:doc+'a.pdf'},{});
  ability.onNewWant({uri:doc+'a.pdf',action:view},{launchReason:3});
  ability.onNewWant({uri:doc+'valid.pdf',action:view},{});
  await ability.files;
  assert.deepEqual(launches,[[1,'17/openFile',doc.slice(11)+'valid.pdf']]);
  assert.equal(notices.length,6);
  assert.deepEqual(closed,[42]);
});

test('destroying a window suppresses a late copy callback and queued file requests',async()=>{
  const {resolve, promise}=Promise.withResolvers();
  const {ability,ready,launches,notices,closed}=device({copyFile:()=>promise});
  ready(17);
  ability.onNewWant({uri:provider,action:view},{});
  ability.onNewWant({uri:doc+'next.htm',action:view},{});
  await new Promise(done=>setImmediate(done));
  ability.cancelWaitingStart=()=>true;
  await ability.onDestroy();
  resolve();
  await ability.files;
  assert.deepEqual(closed,[42]);
  assert.deepEqual(launches,[]);
  assert.deepEqual(notices,[]);
});
