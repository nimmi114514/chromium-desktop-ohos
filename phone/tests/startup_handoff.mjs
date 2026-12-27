import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const page = read('../ets/PhoneBrowser.ets');
const methods = page.slice(page.indexOf('  private updateStartup('), page.indexOf('  @State desktopSite:'));
const frame = page.slice(page.indexOf('      this.launchFrameReady = true;'), page.indexOf('    }));', page.indexOf('      this.launchFrameReady = true;')));
function create() {
  let animations = 0;
  const type = stripTypeScriptTypes('new class { ' + methods + ' frame() { ' + frame + ' } }');
  return Object.assign(runInNewContext(type, { BrowserStartupState: { Ready:0 }, Curve: { EaseOut:0 } }), {
    launchVisible:true, launchFrameReady:false, launchResultReady:false,
    getUIContext:()=>({animateTo(_opts, fn) { ++animations; fn(); }}),
    animations:()=>animations
  });
}

test('phone hands off its splash only after the first frame and startup result, in either order', () => {
  for (const early of [true,false]) {
    for (const state of [0,1,2]) {
      const ui=create();
      const retry=()=>{};
      if (early) ui.updateStartup(state,retry);
      else ui.frame();
      assert.equal(ui.launchVisible,true);
      if (early) ui.frame();
      else ui.updateStartup(state,retry);
      assert.equal(ui.launchVisible,false);
      assert.equal(ui.startupState,state);
      assert.equal(ui.retryStartup,state === 0 ? undefined : retry);
      ui.updateStartup(0,retry);
      assert.equal(ui.animations(),1);
      assert.equal(ui.retryStartup,undefined);
    }
  }
});

test('generated phone project imports the current shared lock policy and both surface callbacks', () => {
  assert.match(read('../build.py'), /'utils\/BrowserStartupRequest.ts'/);
  assert.equal(page.match(/onPhoneStartup: .*this\.updateStartup\(/g).length,2);
  assert.equal(read('../native/phone-hap.patch').match(/this\.onPhoneStartup\?\.\(state/g).length,2);
});
