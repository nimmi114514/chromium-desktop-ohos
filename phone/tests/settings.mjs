// Run with Node 22.13+ using node --test phone/tests/*.mjs.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const model = await import('data:text/javascript,' +
  encodeURIComponent(stripTypeScriptTypes(read('../ets/PhoneSecurityModel.ets'))));

test('native values keep the deprecated HTTPS mode out of the choices', () => {
  assert.equal(model.httpsSummary(0), '关闭');
  assert.equal(model.httpsSummary(1), '');
  assert.match(model.httpsSummary(2), /所有网站/);
  assert.match(model.httpsSummary(3), /公共网站/);
  assert.equal(model.httpsSummary(undefined), '');
  assert.deepEqual(model.preloadNames, ['无预加载','标准预加载','扩展型预加载']);
  assert.deepEqual(model.protectionNames, ['不保护（不建议）','标准保护','增强型保护']);
});

test('DNS uses the effective mode even with saved templates', () => {
  const providers = [{name:'Sample', server:'https://example.test/dns-query'}];
  const info = {providers, dnsTemplate:providers[0].server};
  assert.equal(model.dnsSummary(info), '');
  assert.equal(model.dnsSummary({...info,dnsMode:0}), '关闭');
  assert.equal(model.dnsSummary({...info,dnsMode:1}), '自动');
  assert.equal(model.dnsSummary({...info,dnsMode:2}), 'Sample');
  assert.equal(model.dnsSummary({...info,dnsMode:2,dnsTemplate:'https://other.test/query'}), '自定义');
});

test('privacy guide adapts to account, protection, and policy state', () => {
  assert.deepEqual(model.guideSteps(false,false,-1,false), ['welcome','done']);
  assert.deepEqual(model.guideSteps(true,false,0,true), ['welcome','improve','cookies','done']);
  assert.deepEqual(model.guideSteps(true,true,2,true),
    ['welcome','improve','history','protection','cookies','done']);
  assert.deepEqual(model.guideSteps(false,false,1,false), ['welcome','protection','done']);
});

test('Back steps through the active privacy guide before popping the settings page', () => {
  const ui = read('../ets/PhoneBrowser.ets');
  const methods = ['currentSettingsPage', 'consumeSettingsBack'].map(name => {
    const begin = ui.indexOf('  private ' + name + '(');
    const end = ui.indexOf('\n  }', begin);
    assert.ok(begin >= 0 && end > begin, name);
    return ui.slice(begin, end + 4);
  });
  const Settings = Function('settingsPageSpring', stripTypeScriptTypes('class Settings {\n' +
    methods.join('\n') + '\n}') + '\nreturn Settings;')({});
  const stack = ['隐私与安全', '隐私指南', 'Google 服务'];
  const page = Object.assign(new Settings(), {
    settingsNav: { getAllPathName: () => stack }, guideStep: 1,
    getUIContext: () => ({ animateTo: (_, apply) => apply() }),
    isLanguagePicker: () => false
  });
  assert.equal(page.consumeSettingsBack(), false);
  stack.pop();
  assert.equal(page.consumeSettingsBack(), true);
  assert.equal(page.guideStep, 0);
  assert.equal(page.consumeSettingsBack(), false);
});

test('empty, busy or incomplete password checks never report a clean result', () => {
  const full = {hasPasswords:true,compromised:0,weak:0,reused:0};
  assert.match(model.passwordSummary({}), /无法获取/);
  assert.match(model.passwordSummary({hasPasswords:true}), /无法获取/);
  assert.match(model.passwordSummary({hasPasswords:false}), /没有已保存/);
  assert.match(model.passwordSummary({...full,busy:true}), /正在检查/);
  assert.match(model.passwordSummary(full), /未发现/);
  for (const key of ['compromised','weak','reused']) {
    const risk = {...full,[key]:2};
    assert.match(model.passwordSummary(risk), /^2 /);
    assert.equal(model.passwordRisk(risk), true);
    assert.equal(model.passwordRisk({...risk,busy:true}), false);
  }
  assert.match(model.passwordSummary({...full,compromised:3,weak:2,reused:1}), /3 个密码已泄露/);
});

test('site inventory filters, sorts and displays permission-only sites without modifying native data', () => {
  const data = [
    {host:'a.example',bytes:0,cookies:1,rules:[]},
    {host:'b.example',bytes:2048,cookies:0,rules:[]},
    {host:'c.example',bytes:0,cookies:0,rules:[{category:'camera'}]},
  ];
  assert.deepEqual(model.filterSites(data,' .EXAMPLE ',true).map(s => s.host),['b.example','a.example','c.example']);
  assert.deepEqual(model.filterSites(data,' a.E ',false),[data[0]]);
  assert.equal(model.siteUsage(data[1]),'2.0 KB');
  assert.match(model.siteUsage(data[2]),/例外/);
  assert.equal(model.siteSummary({enabled:true,ask:true,key:'camera'}), '先询问');
  assert.equal(model.siteSummary({enabled:false,key:'sound'}), '已屏蔽');
});

test('settings have destinations and the UI and native site permission lists agree', () => {
  const ui = read('../ets/PhoneBrowser.ets');
  const privacy = read('../ets/PhonePrivacy.ets');
  const patch = read('../native/phone-ui.patch');
  const native = [...patch.matchAll(/\{"(\w+)", ContentSettingsType::\w+, CONTENT_SETTING_(?:ASK|ALLOW)\}/g)]
    .map(match => match[1]);
  assert.deepEqual(new Set(native), new Set(model.siteLabels.keys()));
  const categories = ui.slice(ui.indexOf('  sitePreferences(category:'),ui.indexOf('  preferenceDetail(name:'));
  for (const key of native) { assert.ok(categories.includes("'" + key + "'"), key); }
  assert.equal(model.privacyPages.length, new Set(model.privacyPages).size);
  for (const page of model.privacyPages) {
    assert.ok((ui + privacy).includes("=== '" + page + "'"), page);
  }
  assert.doesNotMatch(ui, /if \(name === '[^']+'\) \{\s*\} else if/);
  for (const file of ['PhonePrivacy','PhoneSecurityModel']) {
    assert.ok(read('../build.py').includes('ets/' + file + '.ets'));
  }
  for (const name of new Set([...privacy.matchAll(/app\.media\.(phone_[a-z_]+)/g)].map(match => match[1]))) {
    assert.ok(read('../resources/base/media/' + name + '.svg').includes('<svg'));
    if (name.startsWith('phone_privacy_guide_')) {
      assert.ok(read('../resources/dark/media/' + name + '.svg').includes('<svg'));
    }
  }
});
