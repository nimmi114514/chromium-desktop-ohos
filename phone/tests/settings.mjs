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
  // Encrypted media uses the actual renderer preference on OHOS, not the
  // Android-only PROTECTED_MEDIA_IDENTIFIER permission.
  assert.match(patch, /Set\("key", "protectedMedia"\)/);
  assert.match(patch, /SetBoolean\(prefs::kEnableEncryptedMedia, \*on\)/);
  native.push('protectedMedia');
  assert.deepEqual(new Set(native), new Set(model.siteLabels.keys()));
  const categories = ui.slice(ui.indexOf('  sitePreferences(category:'),ui.indexOf('  preferenceDetail(name:'));
  for (const key of native) {
    if (key === 'darkWeb') {
      assert.ok(!categories.includes("'darkWeb'"));
      assert.match(ui, /\['主题', '工具栏中的快捷方式'\]/);
      const developer = ui.slice(ui.indexOf('} else if (name === DEVELOPER_OPTIONS && this.developerEnabled) {'),
        ui.indexOf("} else if (name === '工具栏中的快捷方式')"));
      assert.ok(developer.length > 0);
      assert.doesNotMatch(developer, /darkWeb/);
      const theme = ui.slice(ui.indexOf("} else if (name === '主题') {"),
        ui.indexOf("} else if (name === '无障碍') {"));
      assert.match(theme, /if \(this\.browserColorScheme === 'system'\) \{[\s\S]*?PreferenceGroup\(\{ card: true \}\) \{\s*PreferenceRadio\(\{ label: '系统默认设置'/);
      assert.match(theme, /if \(this\.siteSettings\.some\(\(item: SiteSetting\) => item\.key === 'darkWeb'\)\) \{\s*PreferenceCheckbox\(\{ label: DARK_WEB_SITES_LABEL,/);
      assert.match(theme, /checked: this\.darkWebEnabled\(\), available: this\.darkWebEditable\(\)/);
      assert.match(theme, /PreferenceCheckbox\([\s\S]*?PreferenceGroup\(\{ card: true \}\) \{\s*PreferenceRadio\(\{ label: '浅色'/);
      assert.match(ui, /private darkWebEnabled\(\): boolean \{\s*return !!this\.siteSettings\.find\(\(item: SiteSetting\) => item\.key === 'darkWeb'\)\?\.enabled;/);
      assert.match(theme, /choose: \(\) => this\.chooseTheme\('system'\)/);
      assert.match(theme, /choose: \(\) => this\.chooseTheme\('light'\)/);
      assert.match(theme, /choose: \(\) => this\.chooseTheme\('dark'\)/);
      const preferences = read('../ets/PhonePreference.ets');
      assert.match(preferences, /export struct PreferenceCheckbox \{[\s\S]*?Checkbox\(\)\.select\(this\.checked\)/);
      assert.match(preferences, /export struct PreferenceGroup \{[\s\S]*?\.backgroundColor\(this\.card \? this\.colors\.module : Color\.Transparent\)/);
    } else { assert.ok(categories.includes("'" + key + "'"), key); }
  }
  assert.equal(model.privacyPages.length, new Set(model.privacyPages).size);
  for (const page of model.privacyPages) {
    assert.ok((ui + privacy).includes("=== '" + page + "'"), page);
  }
  assert.doesNotMatch(ui, /if \(name === '[^']+'\) \{\s*\} else if/);
  for (const file of ['PhonePrivacy','PhoneSecurityModel','PhoneSiteSettings']) {
    assert.ok(read('../build.py').includes('ets/' + file + '.ets'));
  }
  for (const name of new Set([...privacy.matchAll(/app\.media\.(phone_[a-z_]+)/g)].map(match => match[1]))) {
    assert.ok(read('../resources/base/media/' + name + '.svg').includes('<svg'));
    if (name.startsWith('phone_privacy_guide_')) {
      assert.ok(read('../resources/dark/media/' + name + '.svg').includes('<svg'));
    }
  }
});

test('site categories cover Android 158 settings and have descriptions', () => {
  const android = ['location','camera','microphone','notifications','storageAccess','sensors',
    'nfc','usb','serial','hid','files','clipboard','bluetooth','scanning','vr','ar','hands',
    'motion','windows','autoPip','localNetwork','loopback','javascript','popups','sound','intrusive',
    'protectedMedia','identity','antiAbuse','siteData','desktop','darkWeb','backgroundSync',
    'automaticDownloads','optimizer'];
  for (const key of android) {
    assert.ok(model.siteLabels.get(key), key);
    assert.ok(model.siteDescriptions.get(key), key);
  }
  const browser = read('../ets/PhoneBrowser.ets');
  for (const title of ['第三方 Cookie','所有网站','缩放','已存储的数据']) {
    assert.ok(browser.includes("openPreference('" + title + "')"), title);
  }
});

test('desktop view respects host precedence, domain boundaries and window width', () => {
  const pref = {enabled:true,narrow:true,patterns:[
    {host:'a.example.test',domain:false,enabled:false},
    {host:'example.test',domain:true,enabled:true},
    {host:'127.0.0.1',domain:false,enabled:true}
  ]};
  assert.equal(model.desktopForHost(pref,'a.example.test',840),false);
  assert.equal(model.desktopForHost(pref,'B.EXAMPLE.TEST.',389),true);
  assert.equal(model.desktopForHost(pref,'notexample.test',599),false);
  assert.equal(model.desktopForHost(pref,'notexample.test',600),true);
  assert.equal(model.desktopForHost(pref,'127.0.0.1',340),true);
  assert.equal(model.desktopForHost(pref,'other.test',0),true);
  assert.equal(model.desktopForHost({...pref,enabled:false},'example.test',390),true);
  assert.equal(model.desktopForHost({...pref,narrow:false},'other.test',320),true);
  assert.equal(model.desktopForHost(undefined,'other.test',1280),false);
});

test('site rows reflect zoom, selected layout and precise permission rather than Boolean only', () => {
  assert.equal(model.siteUsage({host:'a',cookies:0,bytes:0,rules:[],zoom:130}), '缩放 130%');
  assert.equal(model.ruleValueLabel({category:'desktop',allowed:false}), '移动版视图');
  assert.equal(model.ruleValueLabel({category:'location',allowed:true,precise:false}), '允许 • 大致位置');
  assert.equal(model.ruleValueLabel({category:'camera',value:3}), '先询问');
  assert.equal(model.siteSummary({key:'desktop',enabled:true}), '请求获取桌面版视图');
});

test('site choice labels include both Android options and a separate storage confirmation', () => {
  for (const key of model.siteLabels.keys()) {
    const item = model.siteDescriptions.get(key);
    assert.ok(item?.allow, key);
    if (key !== 'antiAbuse') { assert.ok(item?.block, key); }
  }
  assert.equal(model.siteChoice('desktop',true), '请求获取桌面版视图');
  assert.equal(model.siteChoice('desktop',false), '请求使用移动视图');
  const category = read('../ets/PhoneSiteSettings.ets');
  assert.match(category, /this\.item\.key === 'siteData' && !on[\s\S]*?showAlertDialog/);
  assert.match(category, /this\.item\.key === 'desktop' && this\.item\.enabled/);
});

test('storage access decisions are grouped by embedded site and decision, grants by object', () => {
  const site = {category:'storageAccess',primary:'https://example.test',allowed:true};
  const device = {category:'usb',secondary:'grant:55',grant:'Test',allowed:true};
  const rows = [{...site,secondary:'https://a.test'},{...site,secondary:'https://b.test'},
    {...site,secondary:'https://c.test',allowed:false},{...device,primary:'https://a.test'},
    {...device,primary:'https://b.test'},{...device,secondary:'grant:56',primary:'https://b.test'},
    {category:'usb',primary:'https://d.test',secondary:'*',allowed:false}];
  const groups = model.accessGroups(rows);
  assert.deepEqual(groups.map(g => g.count),[2,1,2,1]);
  assert.notEqual(groups[0].key,groups[1].key);
  assert.equal(groups[2].name,'Test');
  assert.deepEqual(rows.filter(r => model.accessGroupKey(r) === groups[0].key),rows.slice(0,2));
  assert.equal(model.accessGroupKey(rows[6]),'');
});

test('menu receives committed desktop state on navigation, not only on tab switches', () => {
  const patch = read('../native/phone-ui.patch');
  const nav = patch.slice(patch.indexOf('void SetPhoneNavigationState('),patch.indexOf('class PhonePageColors :'));
  assert.match(nav, /state\.Set\("desktopSite", contents->/);
  assert.match(nav, /GetIsOverridingUserAgent\(\)/);
  const ui = read('../ets/PhoneBrowser.ets');
  assert.match(ui,/state\.navigationTab !== undefined[\s\S]*?regular\.desktopSite = state\.desktopSite/);
  assert.match(ui,/private updateNavigation\([\s\S]*?this\.desktopSite = state\.desktopSite/);
});

test('settings sections own the outside corners, including optional and mixed rows', () => {
  const components = read('../ets/PhonePreference.ets');
  const browser = read('../ets/PhoneBrowser.ets');
  const privacy = read('../ets/PhonePrivacy.ets');
  const sites = read('../ets/PhoneSiteSettings.ets');
  const group = components.split('export struct PreferenceGroup {')[1].split('@Component')[0];
  assert.match(group, /\.borderRadius\(16\)\.clip\(true\)/);
  assert.doesNotMatch(components, /@Prop (?:first|last):/);
  const groups = source => Array.from(source.matchAll(/^( *)PreferenceGroup\(\) \{\n([\s\S]*?)^\1\}/gm), m => m[2]);
  const together = (source, names) => {
    assert.ok(groups(source).some(rows => names.every(name => rows.includes(name))), names.join(', '));
  };
  together(browser, ['个性化 Google 服务', '管理您的 Google 账号', 'this.account.canSignout', '退出登录']);
  together(browser, ['第三方 Cookie', 'this.siteCategory(', "'缩放'", '已存储的数据', 'unusedPermissions']);
  together(browser, ['提示保存密码', '填充密码前验证身份', '管理 Google 账号中的密码']);
  together(browser, ['应用版本', '操作系统', '法律信息']);
  together(privacy, ['删除浏览数据', '预加载网页', '离开 Chromium 时锁定无痕式标签页']);
  together(privacy, ['安全浏览', '使用安全 DNS', '查询付款方式']);
  together(sites, ['this.item.narrow', 'this.exception()', 'accessGroups(']);
  together(sites, ['this.visible().slice(', 'this.editor(rule)']);
});
