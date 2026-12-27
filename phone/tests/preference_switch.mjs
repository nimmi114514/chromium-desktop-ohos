import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhonePreference.ets', import.meta.url), 'utf8')
  .split('export struct PreferenceSwitch {')[1].split('@Component')[0];
const methods = source.slice(source.indexOf('  private press('), source.indexOf('  @Builder'));
const TouchType = { Down: 0, Move: 1, Up: 2, Cancel: 3 };
const Switch = runInNewContext(stripTypeScriptTypes('(class Switch {\n' + methods + '\n})'), { TouchType });

test('Material thumb follows the bound value, press, cancel and native rollback', () => {
  const view = Object.assign(new Switch(), { available: true, isOn: false });
  assert.equal(view.thumbSize(), 16);
  view.press(TouchType.Down);
  view.press(TouchType.Move);
  assert.equal(view.thumbSize(), 28);
  view.press(TouchType.Cancel);
  assert.equal(view.thumbSize(), 16);
  view.press(TouchType.Down);
  view.press(TouchType.Up);
  view.isOn = true;
  assert.equal(view.thumbSize(), 24);
  view.press(TouchType.Down);
  assert.equal(view.thumbSize(), 28);
  view.press(TouchType.Up);
  view.isOn = false;
  assert.equal(view.thumbSize(), 16);
  view.available = false;
  view.press(TouchType.Down);
  assert.equal(view.thumbSize(), 16);
});

test('the row remains the only accessible switch for all settings', () => {
  assert.doesNotMatch(source, /materialMotion|ToggleType/);
  assert.match(source, /this\.materialSwitch\(\)/);
  assert.equal(source.match(/\.onClick\(/g).length, 1);
  assert.ok(source.includes('.accessibilityRole(AccessibilityRoleType.SWITCH)'));
  assert.ok(source.includes('.accessibilityChecked(this.isOn)'));
  assert.ok(source.includes('.width(52).height(32)'));
  assert.ok(source.includes('translate({ x: this.isOn ? 10 : -10 })'));
  assert.equal(source.match(/curve: settingsPageSpring/g).length, 2);
});

const read = name => readFileSync(new URL('../ets/Phone'+name+'.ets',import.meta.url),'utf8');
test('settings and customization share the animated switch, including native acknowledgements', () => {
  for (const name of ['Preference','Browser','Customization','SiteSettings','InactiveTabs','Privacy']) {
    assert.doesNotMatch(read(name), /ToggleType\.Switch|materialMotion/,name);
    assert.match(read(name), /PreferenceSwitch/, name);
  }
  const browser = read('Browser');
  assert.match(browser,/this\.orderedSyncTypes\(\)\.map\(\(item: SyncTypeRow\) => item.key\)/);
  assert.match(browser,/this\.pageRules\.map\(\(rule: SiteSetting\) => rule.key\)/);
  assert.doesNotMatch(browser,/rule.key \+ rule.enabled|item.key \+ String\(item.on\)/);
  assert.match(read('Customization'), /\(\) => !this.pendingDaily/);
});

test('stable rows read current sync and site policy instead of captured list items', () => {
  const browser = read('Browser');
  const code = ['syncType','pageRule','setPageRule'].map(name=>{
    const start = browser.indexOf('  private '+name+'(');
    return browser.slice(start,browser.indexOf('\n  }', start)+4);
  }).join('\n');
  const page = runInNewContext(stripTypeScriptTypes('new class {\n'+code+'\n}'));
  const changes = [];
  page.send = (key,msg)=>changes.push([key,JSON.parse(msg)]);
  page.account = {types:[{key:'tabs',on:true,editable:true}]};
  assert.equal(page.syncType('tabs').on,true);
  page.account = {types:[{key:'tabs',on:false,editable:false}]};
  assert.equal(page.syncType('tabs').on,false);
  assert.equal(page.syncType('tabs').editable,false);
  page.siteOrigin='https://example.invalid';
  page.pageRules = [{key:'camera',editable:true,enabled:false,ask:true}];
  page.setPageRule('camera',true);
  page.pageRules = [{key:'camera',editable:false,enabled:true}];
  page.setPageRule('camera',false);
  page.pageRules = [];
  page.setPageRule('camera',true);
  assert.deepEqual(changes,[['pageSettings',{origin:page.siteOrigin,camera:0}]]);
});

test('pressed thumb grows around a fixed center and stays within its track', () => {
  assert.match(source,/Circle\(\)\.width\(28\)\.height\(28\)/);
  assert.match(source,/\.scale\(\{ x: this.thumbSize\(\) \/ 28, y: this.thumbSize\(\) \/ 28 \}\)/);
  for (const isOn of [true,false]) {
    const view = Object.assign(new Switch(), {available:true,isOn});
    for (const event of [TouchType.Down,TouchType.Up,TouchType.Cancel]) {
      view.press(event);
      const radius = view.thumbSize()/2;
      assert.ok(radius <= 16-2 && radius+10 <= 26-2);
    }
  }
});
