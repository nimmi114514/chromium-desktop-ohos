import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const moduleURL = source => 'data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(source));
const securityURL = moduleURL(read('../ets/PhoneSecurityModel.ets'));
const security = await import(securityURL);
const { searchSettings, rememberSetting, advancedSettings, basicSettings } = await import(moduleURL(
  read('../ets/PhoneSettingsSearch.ets').replaceAll("'./PhoneSecurityModel'", JSON.stringify(securityURL))));
const ui = read('../ets/PhoneBrowser.ets');
const setting = key => ({ key, enabled: true, editable: true });
const state = {
  largeScreen: false, showHome: true, signedIn: true, canSignout: true, canEncrypt: true,
  syncAll: true, syncTypes: ['书签', '历史记录'], languageEditable: true, hasTranslateTarget: true,
  passkeyCustom: true, googleVerification: 'both', protectionLevel: 1,
  biometrics: true, systemPasskeyDetail: '保存到鸿蒙系统，使用设备身份验证登录',
  googlePasskeyDetail: '通过 Google 账号在设备间同步',
  privacy: { httpsMode: 2, balanced: true, dnsMode: 1, preload: 1, blockThirdParty: false,
    cookiesEditable: true, relatedSites: false },
  preferences: ['caret', 'forceZoom', 'translate', 'leaks', 'optOut', 'addresses', 'autoSignIn',
    'passwords', 'canMakePayment', 'payments', 'unusedPermissions'].map(setting),
  sites: [...security.siteLabels.keys()].map(setting),
  summary: page => page === '主题' ? '深色' : ''
};
const matches = (query, overrides = {}) =>
  searchSettings(query, { ...state, ...overrides }).flatMap(group => group.items);

test('settings starts empty, handles missing results, and ranks exact, partial and summary matches', () => {
  for (const query of ['', '   ', '不存在的设置']) { assert.deepEqual(matches(query), []); }
  assert.equal(matches('  dNs  ')[0].title, '使用安全 DNS');
  assert.equal(matches('góogle 服务')[0].title, 'Google 服务');
  assert.equal(matches(' 深色 ')[0].title, '深色');
  assert.ok(matches('深色').findIndex(row => row.title === '主题') > 0);
  assert.equal(matches('缩放')[0].title, '缩放');
  assert.equal(matches('自动翻译')[0].title, '自动翻译以下语言');
  assert.deepEqual(matches('通知').filter(row => row.title === '通知').map(row => row.page),
    ['通知', 'site/notifications']);
  for (const page of [...basicSettings, ...advancedSettings]) {
    assert.ok(matches(page).some(row => row.title === page && row.page === page), page);
  }
});

test('child preferences are searchable by their label and description and open the owning page', () => {
  for (const [query, title, page] of [
    ['取代网站', '强制启用缩放', '无障碍'],
    ['主菜单中', '显示缩放选项', '无障碍'],
    ['默认搜索引擎', '改善搜索建议', 'Google 服务'],
    ['网络与应用', '网络与应用活动', '个性化 Google 服务'],
    ['输入', '改善搜索建议', 'Google 服务'],
    ['信用卡', '支付方式', '支付方式'],
    ['已保存的凭据', '自动登录', 'Google 密码管理工具'],
    ['地址', '保存并填写地址', '联系信息'],
    ['生物验证', '优先使用生物验证', '通行密钥'],
    ['实时防范', '增强型保护', '安全浏览'],
    ['缓存的图片', '缓存的图片和文件', '删除浏览数据'],
    ['关联网站', '允许关联网站查看您在该群组中的活动记录', '阻止第三方 Cookie'],
    ['安全连接', '使用安全 DNS', '使用安全 DNS'],
    ['视频聊天', '网站可以请求使用摄像头', 'site/camera'],
    ['窗口狭窄', '当窗口狭窄时，请求使用移动版视图', 'site/desktop'],
    ['保存位置', '下载内容保存位置', '下载内容'],
    ['内核版本', '内核版本', '关于 Chromium'],
    ['隐私权政策', 'Google 隐私权政策', '法律信息']
  ]) {
    assert.ok(matches(query).some(row => row.title === title && row.page === page), query);
  }
  for (const [key, label] of security.siteLabels) {
    assert.ok(matches(label).some(row => row.page === 'site/' + key && row.title === label), key);
  }
});

test('search applies live capability, account, language and screen gates, without indexing user data', () => {
  const restricted = { signedIn: false, largeScreen: true, showHome: false, privacy: {}, preferences: [],
    sites: [], languageEditable: false, googleVerification: '', passkeyCustom: false };
  for (const query of ['使用安全 DNS', '第三方 Cookie', '扩展型预加载', '通用退出机制', '强制启用缩放',
    '摄像头', '退出登录', '同步所有内容', '管理您的 Google 账号', '自动翻译', '添加语言',
    '底部', '自定义网址', '恢复默认保存位置', '优先使用生物验证']) {
    assert.ok(matches(query).length > 0, query);
    assert.deepEqual(matches(query, restricted), [], query);
  }
  assert.ok(!matches('地址栏', restricted).some(item => item.page === '地址栏'));
  assert.deepEqual(matches('自动翻译', { preferences: [{ ...setting('translate'), enabled: false }] }), []);
  assert.deepEqual(matches('视频聊天', { sites: [] }), []);
  assert.deepEqual(matches('窗口狭窄', { sites: [{ ...setting('desktop'), enabled: false }] }), []);
  const sound = { ...setting('sound'), canAdd: true };
  assert.equal(matches('静音', { sites: [sound] }).find(row => row.title === '添加网站例外情况')?.page, 'site/sound');
  sound.enabled = false;
  assert.ok(!matches('静音', { sites: [sound] }).some(row => row.title === '添加网站例外情况'));
  assert.ok(!matches('自定义').some(row => row.page === '使用安全 DNS'));
  const dns = { privacy: { dnsMode: 2, providers: [{ name: '示例提供商', server: 'https://private.example' }] } };
  assert.deepEqual(matches('示例提供商', dns), []);
  assert.deepEqual(matches('private.example', dns), []);
  assert.deepEqual(matches('private.example', { privacy: { dnsMode: 2, dnsTemplate: 'https://private.example' },
    sites: [{ ...setting('desktop'), patterns: [{ host: 'private.example' }] }] }), []);
});

test('each site and privacy group has stable, distinct destinations and the UI includes both illustrations', () => {
  for (const text of ['网站', '允许', '密码', '设置', 'Google', '通知']) {
    const groups = searchSettings(text, state);
    assert.equal(groups.length, new Set(groups.map(group => group.heading)).size);
    for (const group of groups) {
      const ids = group.items.map(row => row.page + '/' + row.title);
      assert.equal(ids.length, new Set(ids).size);
    }
  }
  assert.match(read('../build.py'), /ets\/PhoneSettingsSearch\.ets/);
  const views = read('../ets/PhonePreference.ets');
  assert.match(views, /搜索某项设置/);
  assert.match(ui, /phoneSettingsSearchBox/);
  assert.doesNotMatch(ui, /PhoneActionButton\(\{[^\n]*label: '搜索设置'/);
  for (const illustration of ['zero_state','no_match']) {
    const image = 'phone_settings_' + illustration;
    assert.ok(views.includes('app.media.' + image));
    for (const style of ['base','dark']) {
      assert.match(read('../resources/' + style + '/media/' + image + '.svg'), /viewBox="0 0 100 100"/);
    }
  }
});

function searchPage(width) {
  const methods = ['openSettingsSearch', 'closeSettingsSearch', 'openSettingsResult', 'selectSettingsCategory',
    'openPreference', 'settingsListScroller', 'pushSetting', 'currentSettingsPage', 'navigateBack',
    'consumeSettingsBack', 'isLanguagePicker', 'extraPage', 'advancedDeletion'].map(name => {
    const start = ui.indexOf('  private ' + name + '(');
    const end = ui.indexOf('\n  }', start);
    assert.ok(start >= 0 && end > start, name);
    return ui.slice(start, end + 4);
  });
  const spring = {};
  class DeviceUserAuthAdapter { checkScreenLockAvailable(done) { done(true); } }
  const Page = Function('splitSettings', 'settingsPageSpring', 'DeviceUserAuthAdapter', stripTypeScriptTypes('class Page {\n' +
    methods.join('\n') + '\n}') + '\nreturn Page;')(w => w >= 840, spring, DeviceUserAuthAdapter);
  const stack = [];
  const messages = [];
  const animations = [];
  const scroller = { scrollTo() { assert.fail('search must preserve the category scroll position'); } };
  const page = Object.assign(new Page(), {
    library: 'settings', windowWidth: width, searchingSettings: true, settingsQuery: '取代网站',
    settingsScroller: scroller, settingsRailScroller: scroller, settingsNav: {
      getAllPathName: () => stack, clear() { stack.length = 0; }, pop: () => stack.pop(),
      pushPathByName: name => stack.push(name), size: () => stack.length
    },
    getUIContext: () => ({
      getFocusController: () => ({ clearFocus() {} }),
      animateTo(options, apply) {
        assert.equal(options.curve, spring);
        animations.push(options);
        apply();
      }
    }),
    send: (...args) => messages.push(args),
    readPasskeySettings() {}
  });
  return { stack, messages, page, animations };
}

test('opening a result never toggles its switch, and Back preserves the search until closed', () => {
  const { page, stack, messages, animations } = searchPage(390);
  page.openSettingsResult(matches(page.settingsQuery)[0].page);
  assert.deepEqual(stack, ['无障碍']);
  assert.deepEqual(messages, []);
  page.navigateBack();
  assert.deepEqual(stack, []);
  assert.equal(page.searchingSettings, true);
  assert.equal(page.settingsQuery, '取代网站');
  page.openSettingsResult(matches('缓存的图片')[0].page);
  assert.deepEqual(stack, ['删除浏览数据']);
  assert.deepEqual(messages, []);
  page.navigateBack();
  page.navigateBack();
  assert.equal(page.searchingSettings, false);
  assert.equal(page.settingsQuery, '取代网站');
  animations.at(-1).onFinish();
  assert.equal(page.settingsQuery, '');
});

test('wide search replaces the detail, loads site rules, and respects in-progress deletion', () => {
  const { page, stack, messages } = searchPage(900);
  stack.push('语言', '自动翻译');
  page.openSettingsResult(matches('视频聊天')[0].page);
  assert.deepEqual(stack, ['site/camera']);
  assert.deepEqual(messages, [['siteSettings', '{"rulesFor":"camera"}']]);
  page.openSettingsResult('删除浏览数据');
  page.deleting = true;
  page.openSettingsResult('无障碍');
  assert.deepEqual(stack, ['删除浏览数据']);
  page.deleting = false;
  page.openSettingsResult('无障碍');
  assert.deepEqual(stack, ['无障碍']);
  page.openSettingsResult('Google 服务');
  assert.deepEqual(stack, ['Google 服务']);
  page.navigateBack();
  assert.deepEqual(stack, []);
  assert.equal(page.searchingSettings, true);
  assert.equal(page.selectSettingsCategory(), true);
  assert.equal(page.searchingSettings, false);
});

// The ArkUI pages aren't Android XML preference resources. Guard against new
// rows and renamed switches silently drifting away from the search index.
test('clickable settings with literal labels and native preference rows have a matching entry', () => {
  const pages = ui.slice(ui.indexOf('  servicesPage()'), ui.indexOf('  deletion(advanced:')) +
    read('../ets/PhonePrivacy.ets').split('export struct PhoneSafety')[0];
  const labels = new Set([...pages.matchAll(/Preference(?:Radio|Switch|Row)\(\{\s*label:\s*'([^']+)'/g)]
    .map(m => m[1]));
  assert.ok(labels.has('显示缩放选项') && labels.has('使用安全 DNS'));
  // Like SecureDnsProviderPreference in secure_dns_settings.xml, the picker
  // is a single custom preference with no searchable title or summary.
  const providerChoices = ['使用您当前的服务提供商', '选择其他服务提供商', '自定义'];
  for (const label of labels) {
    if (providerChoices.includes(label)) {
      assert.ok(!matches(label).some(row => row.page === '使用安全 DNS'));
      continue;
    }
    const options = { googleVerification: label === '启用生物验证' ? 'pin' : 'both',
      privacy: { ...state.privacy, dnsMode: 2 } };
    assert.ok(matches(label, options).some(row => row.title === label), label);
  }
  for (const [, key, title, detail] of pages.matchAll(/this\.nativeSwitch\('(\w+)',\s*'([^']+)'(?:,\s*'([^']+)')?/g)) {
    const withSwitch = { preferences: [setting(key)] };
    assert.ok(matches(title, withSwitch).some(row => row.title === title), title);
    if (detail) { assert.ok(matches(detail, withSwitch).some(row => row.title === title), detail); }
    assert.ok(!matches(title, { preferences: [] }).some(row => row.title === title), key);
  }
});

test('both directions use the settings spring, and a late exit cannot reset a new search', () => {
  for (const width of [390, 900]) {
    const { page, animations, messages } = searchPage(width);
    page.closeSettingsSearch();
    page.closeSettingsSearch();
    assert.equal(animations.length, 1);
    page.openSettingsSearch();
    page.openSettingsSearch();
    assert.equal(animations.length, 2);
    assert.equal(page.settingsQuery, '');
    page.settingsQuery = '缩放';
    animations[0].onFinish();
    assert.equal(page.settingsQuery, '缩放');
    assert.equal(page.searchingSettings, true);
    assert.deepEqual(messages, [['phoneLanguages']]);
  }
});

test('the header shares settings surfaces and uses the sliding pane only in single-column mode', () => {
  const header = ui.slice(ui.indexOf('  settingsSearchHeader()'), ui.indexOf('  settingsContent(name:'));
  assert.match(header, /backgroundColor\(this\.colors\.module\)/);
  assert.match(header, /backgroundColor\(this\.colors\.ntp\)/);
  assert.doesNotMatch(header, /this\.colors\.(toolbar|field)\b/);
  assert.match(header, /settingsSearchTransition\(splitSettings\(this\.windowWidth\)\)/);
  const motion = read('../ets/PhoneMotion.ets');
  const source = motion.slice(motion.indexOf('export function fadeSurface('), motion.indexOf('export function menuTransition('));
  const effects = [];
  const spring = {};
  const fade = {
    animation(options) { assert.equal(options.curve, spring); effects.push('fade'); return this; }
  };
  const transition = { OPACITY: fade, translate({ x }) {
    effects.push(x);
    return { combine(effect) { assert.equal(effect, fade); return effect; } };
  } };
  const play = Function('TransitionEffect', 'settingsPageSpring',
    stripTypeScriptTypes(source.replaceAll('export function', 'function')) + '\nreturn settingsSearchTransition;')(transition, spring);
  play(false);
  assert.deepEqual(effects, ['100%', 'fade']);
  effects.length = 0;
  play(true);
  assert.deepEqual(effects, ['fade']);
});

// Replay of Android 158 SettingsIndexData.resolveIndex().search().groupByHeader()
// for MainSettings, SecureDnsSettings and PrivacySettings in registry order.
test('DNS is one top-level group with distinct switch and link destinations in all modes', () => {
  const items = [
    { title: '使用安全 DNS', summary: '确定如何通过安全连接来连接到网站', page: '使用安全 DNS' },
    { title: '使用安全 DNS', summary: '', page: '隐私与安全' }
  ];
  for (const dnsMode of [0, 1, 2]) {
    const privacy = { dnsMode, providers: [{ name: 'Example DNS', server: 'https://private.example' }] };
    assert.deepEqual(searchSettings('dNs', { ...state, privacy }), [{ heading: '隐私与安全', items }]);
    assert.deepEqual(matches('使用安全 DNS', { privacy }), items);
    assert.deepEqual(matches('安全连接', { privacy }), items.slice(0, 1));
    assert.deepEqual(matches('服务提供商', { privacy }), []);
  }
  for (const item of items) {
    const { page, messages } = searchPage(390);
    page.settingsNav.pushPathByName = (name, target) => messages.push([name, target]);
    page.openSettingsResult(item.page, item.title);
    assert.deepEqual(messages, [[item.page, { title: item.title }]]);
  }
  for (const [q, expected] of [['实时防范', '隐私与安全'], ['视频聊天', '网站设置'],
    ['已保存的凭据', '自动填充和密码'], ['开源许可', '关于 Chromium']]) {
    assert.equal(searchSettings(q, state)[0].heading, expected);
  }
});

test('revealing the privacy link waits for layout and does not override later user scrolling', () => {
  const source = read('../ets/PhonePrivacy.ets');
  const start = source.indexOf('  private revealDnsEntry(');
  const method = source.slice(start, source.indexOf('\n  }', start) + 4);
  const Privacy = Function(stripTypeScriptTypes('class Privacy {\n' + method + '\n}') + '\nreturn Privacy;')();
  let height = 0;
  const moved = [];
  const pane = Object.assign(new Privacy(), {
    page: '隐私与安全', highlighted: '使用安全 DNS', revealed: false,
    getUIContext: () => ({
      getComponentUtils: () => ({ getRectangleById: key => ({
        size: { height }, windowOffset: { y: key === 'phonePrivacyDnsEntry' ? 2100 : 300 }
      }) }),
      px2vp: n => n / 3
    }),
    scroller: { scrollTo(offset) { moved.push(offset); } }
  });
  pane.revealDnsEntry();
  assert.deepEqual(moved, []);
  height = 180;
  pane.revealDnsEntry();
  pane.revealDnsEntry();
  assert.deepEqual(moved, [{ xOffset: 0, yOffset: 584 }]);
});

test('settings search keeps window-relative empty states and Android 158 result spacing', () => {
  const home = ui.slice(ui.indexOf('  settingsHome()'), ui.indexOf('  settingsContent(name:'));
  assert.match(home, /topSpacing: this\.windowHeight \/ 6,/);
  const views = read('../ets/PhonePreference.ets');
  const results = views.slice(views.indexOf('export struct PhoneSettingsResults'));
  assert.match(results, /margin\(\{ top: this\.topSpacing, bottom: 18 \}\)/);
  assert.match(results, /bottom: this\.groups\.length \? 16 : 56/);
  for (const view of ['PreferenceHeading', 'PreferenceGroup', 'PreferenceRow']) {
    assert.match(results, new RegExp(view + '\\(\\{[^}]*searchResult: true'));
  }
  // Android's ContainmentItemController uses a 16dp category margin and
  // adds 8dp to the final 1dp row margin. These only apply to search here.
  assert.match(views, /bottom: this\.searchResult \? 16 : 8/);
  assert.match(views, /bottom: this\.searchResult \? 9 : 1/);
  const row = views.slice(views.indexOf('export struct PreferenceRow'), views.indexOf('export struct PreferenceValue'));
  assert.match(row, /lineHeight\(this\.searchResult \? '24fp'/);
  assert.match(row, /lineHeight\(this\.searchResult \? '20fp'/);
  for (const side of ['top', 'bottom']) {
    assert.ok(row.includes(side + ': this.searchResult && !this.summary ? 16 : 12'));
  }
});

test('inactive tab preferences are discoverable with no archived tabs', () => {
  for (const largeScreen of [false,true]) {
    for (const query of ['已停用', '移至“闲置”部分', '闲置 7 天后', '闲置 14 天后', '闲置 21 天后',
      '一律不', '归档重复的标签页', '自动关闭闲置标签页', '3 个月后关闭']) {
      assert.equal(matches(query,{largeScreen})[0].page,'已停用',query);
    }
    const row = matches('移至“闲置”部分', {largeScreen,summary:p => p === '已停用' ? '一律不' : ''})[0];
    assert.equal(row.summary,'一律不');
  }
  assert.match(ui,/label: '移至“闲置”部分', summary: this\.prefSummary\('已停用'\),\s*open: \(\) => this\.openPreference\('已停用'\)/);
  assert.match(ui,/if \(name === '已停用'\) \{\s+PhoneInactiveSettings\(/);
});

test('auto-open synced groups links to the tab settings on both layouts, including when off', () => {
  const label = '自动打开其他设备的标签页分组';
  for (const largeScreen of [false, true]) {
    const preferences = [{key:'autoOpenSyncedTabGroups', enabled:false, editable:true}];
    const result = matches('其他设备的标签页分组', {largeScreen, preferences})[0];
    assert.equal(result.title, label);
    assert.equal(result.page, '标签页和标签页分组');
    assert.equal(matches(label, {largeScreen, preferences:[]}).length, 0);
  }
});

test('recent settings persist the last three distinct destinations in Android insertion order', () => {
  const remember = (saved, item) => rememberSetting(saved, item.page, item.title);
  const entries = ['搜索引擎', '地址栏', '主题', '下载内容'].map(q => matches(q)[0]);
  const three = entries.slice(0, 3).reduce(remember, '[]');
  assert.equal(remember(three, entries[0]), three);
  const saved = remember(three, entries[3]);
  assert.equal(JSON.parse(saved).length, 3);
  assert.deepEqual(searchSettings(' ', state, saved), [{heading: '最近用过', items: entries.slice(1)}]);
  assert.deepEqual(searchSettings('dns', state, saved), searchSettings('dns', state));
  assert.deepEqual(searchSettings('', state, '[]'), []);
  for (const bad of ['broken', '{}', '[42]', '[null]', '["gone\\nmissing"]']) {
    assert.deepEqual(searchSettings('', state, bad), []);
  }
});

test('recent settings resolve current entries without saving summaries, credentials or queries', () => {
  const selected = matches('通知').filter(r => r.title === '通知');
  const saved = [...selected, matches('主题')[0]].reduce((s, r) => rememberSetting(s, r.page, r.title), '[]');
  assert.ok(!saved.includes('深色'));
  const [group] = searchSettings('', { ...state, summary: () => '浅色' }, saved);
  assert.deepEqual(group.items.map(r => r.page), ['通知', 'site/notifications', '主题']);
  assert.equal(group.items[2].summary, '浅色');
  const hidden = rememberSetting('[]', '地址栏', '顶部');
  assert.deepEqual(searchSettings('', { ...state, largeScreen: true }, hidden), []);
  assert.equal(searchSettings('', state, hidden)[0].items[0].title, '顶部');
});

test('only normal settings result clicks persist, with explicit deletion and cache removal', () => {
  assert.match(ui, /if \(!this.privateMode\) \{ this.recentSettings = rememberSetting\(this.recentSettings, page, title\)/);
  assert.match(ui, /this.privateMode \? '\[\]' : this.recentSettings/);
  for (const action of ['clearRecent', 'cacheCleared']) {
    assert.ok(ui.includes(action + ": () => { this.recentSettings = '[]'; }"));
  }
  const deletion = read('../ets/PhoneDeletion.ets');
  const completed = deletion.slice(deletion.indexOf('  private completed()'), deletion.indexOf('  private historySummary()'));
  const run = Function('showPhoneNotice', stripTypeScriptTypes('class Page {\n' + completed + '\n}') + '\nreturn Page;')(() => {});
  for (const [result, selected, expected] of [[1, ['cache'], 1], [1, ['tabs'], 0], [-1, ['cache'], 0]]) {
    let calls = 0;
    const page = Object.assign(new run(), { result, selected, busy: true, cacheCleared: () => calls++,
      close() {}, getUIContext: () => ({getHostContext() {}}) });
    page.completed();
    assert.equal(calls, expected);
  }
});

test('automatic darkening lives in Appearance with the original exceptions page', () => {
  const groups = searchSettings('自动调暗网站', state);
  assert.deepEqual(groups.map(g => g.heading), ['外观']);
  assert.equal(groups[0].items[0].page, 'site/darkWeb');
  assert.match(ui, /\['主题', 'site\/darkWeb', '工具栏中的快捷方式'\]/);
  assert.doesNotMatch(ui.slice(ui.indexOf('  sitePreferences(category:'), ui.indexOf('  preferenceDetail(name:')), /darkWeb/);
});

test('site search management follows the experiment, including recent settings', () => {
  const name = '管理搜索引擎和网站搜索';
  const saved = rememberSetting('[]', name, name);
  const enabled = {...state, siteSearchEnabled: true};
  for (const query of ['', name]) {
    assert.deepEqual(searchSettings(query, state, saved), []);
    assert.equal(searchSettings(query, enabled, saved)[0].items[0].page, name);
  }
});
