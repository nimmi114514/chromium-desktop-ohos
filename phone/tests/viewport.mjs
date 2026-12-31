import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const browser = read('PhoneBrowser');
const layout = read('PhoneLayout').split('export interface TabletToolbar')[0].replaceAll('export ', '');
const methods = ['applyViewportState', 'readLayout', 'readInsets', 'updateWindowMetrics', 'resizeWebSurface',
  'activeControlsChanged', 'resetControls', 'syncToolbarInset', 'topControlsHeight',
  'bottomControlsHeight', 'toolbarAtBottom', 'stripHeight', 'presentRegular', 'presentNativePrivate'];
const code = methods.map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  assert.ok(start >= 0, name);
  return browser.slice(start, browser.indexOf('\n  }', start) + 4);
}).join('\n');

function scene() {
  const insets = [], bounds = [];
  const rect = { width: 346, height: 783, left: 0, top: 0 };
  const win = {
    getWindowProperties: () => ({windowRect: rect}), getWindowStatus: () => 0,
    getWindowAvoidArea: () => ({topRect:{height:40}, bottomRect:{height:20}})
  };
  const page = runInNewContext(stripTypeScriptTypes(layout + '\nnew class {\n' + code + '\n}'), {
    deviceInfo: {deviceType:'phone'}, display: {getDefaultDisplaySync: () => ({...rect, densityPixels:1})},
    window: {findWindow:()=>win, RectChangeReason:{UNDEFINED:0}, AvoidAreaType:{}, WindowStatusType:{FLOATING:2}}
  });
  const send = (action, value) => { if (action === 'toolbarInset') insets.push(value); };
  Object.assign(page, {
    insetWindow:win, getUIContext:()=>({getWindowName:()=>'phone', px2vp:x=>x, vp2px:x=>x}),
    nativeContext:{OnWindowRectChange:(_, b)=>bounds.push([b.left,b.top,b.width,b.height])},
    widget:1, activeId:1, visibleBar:56, bottomInset:0, bottomToolbar:true, windowWidth:0,
    controlsRun:0, controls:{reset(){}}, cancelPrivateScroll(){}, groupBarHeight:()=>0,
    send, sendPrivate:send, syncBarColors(){this.syncToolbarInset();}, updateSheetViewport(){},
    dismissToolbarPopup(){}, dismissSiteDialogs(){}, updateWebPull(){}, endHomePull(){},
    trackExternalFile(){}, isStart:()=>false, updateNavigation(state){this.showStartPage=state.showStartPage;},
    updateContinuation(){}, nativeScene:()=>'', updateNativeTabs(){}, watchBookmark(){},
    requestDiscover(){}, advanceImageFlight(){}
  });
  return {page, rect, insets, bounds};
}

test('window and safe area changes publish only the final toolbar geometry', () => {
  const {page,rect,insets} = scene();
  page.readInsets();
  page.readInsets();
  assert.deepEqual(insets, ['0,76,0,76,0']);
  rect.width = 720;
  page.readInsets();
  rect.width = 346;
  page.readInsets();
  assert.deepEqual(insets, ['0,76,0,76,0','96,0,96,0,0','0,76,0,76,0']);
});

test('switching from home to a bottom-toolbar tab never sends the home toolbar first', () => {
  for (const privateMode of [false,true]) {
    const {page,insets} = scene();
    Object.assign(page, {privateMode,privateWidget:privateMode ? 2 : 0,showStartPage:true,bottomInset:20});
    // Model the synchronous ArkUI @Watch callbacks during one browser snapshot.
    for (const [key,watch] of [['activeId','activeControlsChanged'],['showStartPage','syncBarColors'],
      ['currentUrl','syncBarColors']]) {
      let value = page[key];
      Object.defineProperty(page,key,{get:()=>value,set(next){
        if (next !== value) { value = next; page[watch](); }
      }});
    }
    const state = {tabs:[{id:2,url:'https://example.test/'}],active:0,showStartPage:false};
    const present = () => privateMode ? page.presentNativePrivate(state) : page.presentRegular(state);
    present();
    present();
    assert.deepEqual(insets, ['0,76,0,76,0']);
  }
});

test('identical measured bounds do not replay a resize, but moves and size changes propagate', () => {
  const {page,bounds} = scene();
  const area = {width:346,height:743,globalPosition:{x:0,y:40}};
  page.updateWindowMetrics(area);
  page.updateWindowMetrics({...area});
  page.updateWindowMetrics({...area,globalPosition:{x:3,y:40}});
  page.updateWindowMetrics({...area,width:720});
  assert.deepEqual(bounds, [[0,40,346,743],[3,40,346,743],[0,40,720,743]]);
});
