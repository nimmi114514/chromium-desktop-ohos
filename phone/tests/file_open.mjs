import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = path => readFileSync(new URL('../'+path, import.meta.url), 'utf8');
const source = path => stripTypeScriptTypes(read('ets/'+path+'.ets').replace(/^import .*;$/gm,'')
    .replace(/^export (default )?/gm,''), {mode:'transform'});
const bundle = JSON.parse(read('app.json5')).app.bundleName;
const action = 'ohos.want.action.viewData';
const directory = '/storage/Users/currentUser/Download/';
const base = 'file://docs' + directory;
const uuid = '1af1d000-c2ac-4389-9317-9f80140b49f9';
function receiver(io={}) {
  return new Function('fileIo','util','statfs',source('../../web_engine/src/main/ets/utils/FileOpen')+
    '\nreturn {openPhoneFile:openFile, fileExtension, expirePhoneFiles:expireFiles, formats};')(
      io,{generateRandomUUID:()=>uuid},{getFreeSize: async()=>1024**3});
}
test('FileOpen manifest and viewer formats match, with no general wildcard or email takeover', () => {
  const {fileExtension,formats}=receiver();
  const skills=JSON.parse(read('module.json5')).module.abilities[0].skills.filter(s=>s.actions.includes(action));
  const files=skills.flatMap(s=>s.uris).filter(u=>u.scheme==='file');
  assert.ok(files.every(u=>u.linkFeature==='FileOpen' && !u.type.includes('*')));
  const declared=files.map(f=>f.type);
  assert.deepEqual(declared.sort(), formats.flatMap(row=>row[1].split(' ')).sort());
  assert.equal(new Set(declared).size,declared.length);
  for (const t of ['general.html','general.web-archive','com.adobe.pdf','general.plain-text',
      'general.xhtml','image/jpeg','audio/mpeg','video/mp4']) assert.ok(declared.includes(t));
  for (const t of ['general.file','message/rfc822','application/octet-stream','text/csv']) assert.ok(!declared.includes(t));
  for (const [extensions,types] of formats) {
    for (const ext of extensions.split(' ')) {
      for (const type of types.split(' ')) assert.equal(fileExtension('a.B.'+ext.toUpperCase(),type),ext);
    }
  }
  assert.equal(fileExtension('a.MHT','message/rfc822'),'mht');
  assert.equal(fileExtension('a.mhtml',''),'mhtml');
  assert.equal(fileExtension('a.pdf','application/pdf; charset=binary'),'pdf');
  assert.equal(fileExtension('a.htm','application/pdf'),'');
  assert.equal(fileExtension('a.zip','text/html'),'');
});

test('document URI is verified read-only and decoded exactly once, no copy for public files',async()=>{
  const calls=[];
  const io={OpenMode:{READ_ONLY:0},open:async(uri,mode)=>{calls.push([uri,mode]);return {fd:10};},
    stat:async fd=>({isFile:()=>fd===10,size:1024**3}), close:async f=>calls.push(['close',f.fd])};
  const {openPhoneFile}=receiver(io);
  const name='测试 文件 #100% +%20.HTML';
  const uri=base+encodeURIComponent(name);
  assert.equal(await openPhoneFile(uri,'text/html',bundle,'/tmp'),directory+name);
  assert.deepEqual(calls,[[uri,0],['close',10]]);
  for (const bad of ['file:///data/storage/el2/base/test.html','file://'+bundle+'/data/storage/test.html',
      'file://docs/data/storage/test.html',base+'../a.html',base+'%2e%2e/a.html',base+'a%2fb.html',
      base+'%00.html',base+'%zz.html',base+'a.html?q',base+'a.html#x','file://docs@other/a.html',
      base+'file.hap',base+'a.pdf.exe']) assert.equal(await openPhoneFile(bad,'',bundle,'/tmp'),'');
  assert.equal(calls.length,2);
});

test('only copy a provider grant from its file descriptor, close and remove failed copies',async()=>{
  const calls=[];
  const io={OpenMode:{READ_ONLY:0}, open:async()=>({fd:7}), stat:async()=>({isFile:()=>true,size:2,mtime:1}),
    access:async()=>true,copyFile:async(fd,target)=>calls.push([fd,target]),
    unlink:async path=>calls.push(path),close:async f=>calls.push(f.fd)};
  const {openPhoneFile,expirePhoneFiles}=receiver(io);
  const uri='file://org.example.test/data/storage/el2/base/files/test.mht';
  const target='/tmp/phone-open/'+uuid+'.mht';
  const open=()=>openPhoneFile(uri,'general.web-archive',bundle,'/tmp');
  assert.equal(await open(),target);
  assert.deepEqual(calls,[[7,target],7]);
  io.copyFile=async()=>{throw new Error('grant revoked');};
  assert.equal(await open(),'');
  assert.deepEqual(calls.slice(-2),[target,7]);
  io.listFile=async()=>['unrelated.txt',uuid+'.mht'];
  await expirePhoneFiles('/tmp');
  assert.equal(calls.at(-1),target);
  io.stat=async()=>({isFile:()=>false});
  assert.equal(await open(),'');
  assert.equal(calls.at(-1),7);
});

test('cold and warm wants wait for regular tab restore and never open a path as a launch argument',async()=>{
  const store=new Map(), launched=[], opened=[];
  const page=read('ets/PhoneBrowser.ets');
  const start=page.indexOf('  private receiveFiles()');
  const method=stripTypeScriptTypes('class Page {\n'+page.slice(start,page.indexOf('\n  }',start)+4)+'\n}',{mode:'transform'});
  class Parent {
    context={cacheDir:'/cache',abilityInfo:{bundleName:bundle},getApplicationContext:()=>({tempDir:'/tmp'})};
    setWindowTitle(){}
    onCreate(want){launched.push(want);}
    onNewWant(want,p){this.handleNewWant(want,p);}
  }
  const [ability,browser]=new Function('ContinuationAbility','AppStorage','consumeVaultRequest',
    'expirePhoneFiles','openPhoneFile','AbilityConstant',source('EntryAbility')+'\n'+method+
    '\nreturn [new EntryAbility(),new Page()];')(Parent,{get:k=>store.get(k),setOrCreate:(k,v)=>store.set(k,v)},
      ()=>'',async()=>{},async uri=>{if(uri.endsWith('denied'))throw Error();return uri.slice(11);},
      {LaunchReason:{CONTINUATION:3},LastExitReason:{}});
  const first={uri:base+'a.htm',action,parameters:{cmdArgs:['--test']}};
  ability.onCreate(first,{});
  ability.onNewWant({uri:base+'b.pdf',action},{});
  ability.onNewWant({uri:base+'denied',action},{});
  ability.onNewWant({uri:base+'no-action.htm'},{});
  await ability.files;
  assert.deepEqual(launched,[{}]);
  Object.assign(browser,{openFiles:store.get('phoneOpenFiles'),awaitingRestore:true,pageVisible:true,privateMode:true,
    changeModel(m){this.privateMode=m;},action(cmd,path){opened.push([cmd,path,this.privateMode]);},
    showNotice(){opened.push('notice');}});
  browser.receiveFiles();
  assert.equal(opened.length,0);
  browser.awaitingRestore=false;
  browser.receiveFiles(); browser.receiveFiles();
  assert.deepEqual(opened,[['openFile',directory+'a.htm',false],['openFile',directory+'b.pdf',false],'notice']);
});

test('only Back at the root of the freshly opened file returns to the caller',()=>{
  const text=read('ets/PhoneBrowser.ets');
  const method=name=>{
    const start=text.indexOf('  private '+name+'(');
    assert.notEqual(start,-1);
    return text.slice(start,text.indexOf('\n  }',start)+4);
  };
  const script=stripTypeScriptTypes('class Browser {\n'+method('trackExternalFile')+'\n'+
    method('navigateBack')+'\n}',{mode:'transform'});
  const browser=new Function(script+'\nreturn new Browser();')();
  const calls=[];
  const path=directory+'文 档.htm';
  const uri='file://'+encodeURI(path);
  Object.assign(browser,{activeId:2,fileSourceTab:1,pendingFilePath:path,currentUrl:uri,tabs:[{},{}],
    nativeScene:()=>'',extraPage:()=>'',clearSnackbars(){},backgroundPhoneWindow(){calls.push('exit');},
    pageCommand(cmd){calls.push(cmd);}});
  browser.trackExternalFile(1,uri);
  assert.equal(browser.externalFileTab,-1);
  browser.trackExternalFile(2,'about:blank');
  browser.trackExternalFile(2,uri);
  assert.equal(browser.externalFileTab,2);
  for (const overrides of [{back:true},{privateMode:true},{tabs:[{}]},{currentUrl:'https://example.test/'}]) {
    const page=Object.assign(Object.create(browser),overrides);
    page.navigateBack();
    assert.deepEqual(calls.splice(0),['systemBack']);
  }
  browser.navigateBack();
  assert.deepEqual(calls.splice(0),['exit','systemBack']);
  browser.trackExternalFile(3,uri);
  assert.equal(browser.externalFileTab,-1);
});
