import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const moduleURL = source => 'data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(source));
const securityURL = moduleURL(read('../ets/PhoneSecurityModel.ets'));
const security = await import(securityURL);
const { searchSettings, rememberSetting, advancedSettings, basicSettings, SITE_SEARCH_TOGGLE,
  DARK_WEB_TOGGLE, DARK_WEB_LABEL, DARK_WEB_EXCEPTIONS, showDarkWebOptions, DEVELOPER_OPTIONS } = await import(moduleURL(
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
  for (const page of [...basicSettings, ...advancedSettings(false)]) {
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
    ['检查更新', '应用版本', '关于 Chromium'],
    ['源码', '项目地址', '关于 Chromium'],
    ['Issues', '问题反馈', '关于 Chromium'],
    ['隐私权政策', 'Google 隐私权政策', '法律信息']
  ]) {
    assert.ok(matches(query).some(row => row.title === title && row.page === page), query);
  }
  for (const [key, label] of security.siteLabels) {
    if (key === 'darkWeb') { continue; }
    assert.ok(matches(label, { developerEnabled: true }).some(row => row.page === 'site/' + key && row.title === label), key);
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
    'changeSiteSearch', 'openPreference', 'darkWebVisible', 'darkWebSetting', 'darkWebExceptionsVisible',
    'changeDarkWeb', 'settingsListScroller', 'pushSetting', 'currentSettingsPage', 'navigateBack',
    'consumeSettingsBack', 'isLanguagePicker', 'extraPage', 'advancedDeletion'].map(name => {
    const start = ui.indexOf('  private ' + name + '(');
    const end = ui.indexOf('\n  }', start);
    assert.ok(start >= 0 && end > start, name);
    return ui.slice(start, end + 4);
  });
  const spring = {};
  class DeviceUserAuthAdapter { checkScreenLockAvailable(done) { done(true); } }
  const Page = Function('splitSettings', 'settingsPageSpring', 'DeviceUserAuthAdapter',
    'showDarkWebOptions', 'DEVELOPER_OPTIONS', stripTypeScriptTypes('class Page {\n' +
    methods.join('\n') + '\n}') + '\nreturn Page;')(w => w >= 840, spring, DeviceUserAuthAdapter,
    showDarkWebOptions, DEVELOPER_OPTIONS);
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

test('only the experimental entries move, with Developer options immediately before About', () => {
  assert.equal(DEVELOPER_OPTIONS, 'Developer options');
  assert.deepEqual(advancedSettings(false), ['标签页和标签页分组', '首页', '通知', '外观', '无障碍', '网站设置', '语言', '下载内容', '关于 Chromium']);
  assert.deepEqual(advancedSettings(true), [...advancedSettings(false).slice(0, -1), DEVELOPER_OPTIONS, '关于 Chromium']);
  assert.equal(SITE_SEARCH_TOGGLE, '手动添加搜索引擎');
  for (const developerEnabled of [true, false]) {
    for (const name of ['主题', '工具栏中的快捷方式', '搜索引擎']) {
      const group = searchSettings(name, {...state, developerEnabled}).find(g => g.items.some(r => r.page === name));
      assert.equal(group.heading, name === '搜索引擎' ? '基本' : '外观');
    }
  }
});

test('multiprocess is searchable only in unlocked fork builds and reports the active mode', () => {
  const title = '多进程模式';
  const saved = rememberSetting('[]', DEVELOPER_OPTIONS, title);
  for (const developerEnabled of [true, false]) {
    for (const showMultiprocess of [true, false]) {
      const options = { developerEnabled, showMultiprocess };
      const expected = developerEnabled && showMultiprocess ? [DEVELOPER_OPTIONS] : [];
      assert.deepEqual(matches(title, options).map(r => r.page), expected);
      assert.deepEqual(searchSettings('', {...state, ...options}, saved).flatMap(g => g.items.map(r => r.page)), expected);
    }
  }
  const {page} = processPage();
  Object.assign(page, {processLaunch: 'on', multiprocess: true, processMode: 'fork'});
  assert.match(page.processSummary(), /实验性多进程/);
  page.processMode = 'native';
  assert.match(page.processSummary(), /系统原生/);
  page.processMode = 'single';
  assert.match(page.processSummary(), /回退/);
  page.multiprocess = false;
  assert.match(page.processSummary(), /回退.*\n重启 Chromium 后关闭/);
  page.processLaunch = 'off';
  assert.match(page.processSummary(), /正在使用单进程/);
  page.multiprocess = true;
  assert.match(page.processSummary(), /正在使用单进程\n重启 Chromium 后开启/);
});

function processPage() {
  const method = ui.slice(ui.indexOf('  private processSummary('), ui.indexOf('  private changeSiteSearch('));
  const page = Function('DEVELOPER_OPTIONS', stripTypeScriptTypes('class Page {\n' +
    method + '\n}') + '\nreturn new Page();')(DEVELOPER_OPTIONS);
  const dialogs = [];
  Object.assign(page, {developerEnabled: true, processLaunch: 'off', multiprocess: false, processMode: 'single',
    currentSettingsPage: () => DEVELOPER_OPTIONS,
    getUIContext: () => ({showAlertDialog: dialog => dialogs.push(dialog)})});
  return {page, dialogs};
}

test('tablet process mode is read-only, shows fallback and never changes the phone preference', () => {
  const row = ui.split("if (this.processLaunch === 'tablet') {").at(-1).split('} else if')[0];
  assert.match(row, /MULTIPROCESS_TOGGLE, isOn: this\.processMode !== 'single'/);
  assert.match(row, /available: false, detail: this\.processSummary\(\)/);
  assert.match(row, /\.grayscale\(1\)/);
  assert.doesNotMatch(row, /change:/);
  for (const multiprocess of [false, true]) {
    const {page, dialogs} = processPage();
    Object.assign(page, {processLaunch: 'tablet', multiprocess, processMode: 'native'});
    assert.equal(page.processSummary(), '平板默认使用系统原生多进程');
    page.changeMultiprocess(!multiprocess);
    page.processMode = 'single';
    assert.equal(page.processSummary(), '平板默认开启，本次已回退到单进程');
    page.changeMultiprocess(!multiprocess);
    assert.equal(page.multiprocess, multiprocess);
    assert.equal(dialogs.length, 0);
  }
});

test('phone multiprocess is opt-in and discloses benefits and risks before saving', () => {
  assert.match(ui, /PersistentStorage\.persistProp\('phoneMultiprocess', false\)/);
  assert.match(ui, /@StorageLink\('phoneMultiprocess'\) multiprocess: boolean = false/);
  assert.match(ui, /detail: this\.processSummary\(\), change: \(on: boolean\) => this\.changeMultiprocess\(on\)/);
  const {page, dialogs} = processPage();
  assert.match(page.processSummary(), /网页崩溃.*其他标签页.*更多内存/);
  page.changeMultiprocess(true);
  assert.equal(page.multiprocess, false);
  const dialog = dialogs.pop();
  assert.equal(dialog.title, '开启多进程模式？');
  assert.equal(dialog.message, '开启后可能降低安全性。重启 Chromium 后生效。');
  assert.equal(dialog.primaryButton.value, '取消');
  dialog.primaryButton.action();
  assert.equal(page.multiprocess, false);
  page.changeMultiprocess(true);
  assert.equal(dialogs[0].secondaryButton.value, '开启');
  dialogs.pop().secondaryButton.action();
  assert.equal(page.multiprocess, true);
  assert.match(page.processSummary(), /重启 Chromium 后开启/);
  page.changeMultiprocess(false);
  assert.equal(page.multiprocess, false);
  assert.doesNotMatch(page.processSummary(), /重启/);
  assert.equal(dialogs.length, 0);
});

test('leaving Developer options invalidates a pending multiprocess confirmation', () => {
  const {page, dialogs} = processPage();
  page.changeMultiprocess(true);
  page.currentSettingsPage = () => '关于 Chromium';
  dialogs.pop().secondaryButton.action();
  assert.equal(page.multiprocess, false);
  page.processLaunch = '';
  page.changeMultiprocess(true);
  assert.equal(dialogs.length, 0);
});

test('web theme search follows the developer switch, scheme, native permission and recent entries', () => {
  const saved = JSON.stringify(['site/darkWeb\n自动调暗网站', 'site/darkWeb\n强制网页深色模式']);
  assert.deepEqual(matches('developer'), []);
  assert.equal(matches('自动调暗网站', {developerEnabled:true})[0].title, DARK_WEB_TOGGLE);
  for (const developerEnabled of [false, true]) {
    for (const showDarkWeb of [false, true]) {
      for (const colorScheme of ['', 'system', 'dark', 'light']) {
        const options = {developerEnabled, showDarkWeb, colorScheme};
        const visible = developerEnabled && showDarkWeb && ['system','dark'].includes(colorScheme);
        const sites = [{...setting('darkWeb'), canAdd:true}];
        assert.equal(matches(DARK_WEB_TOGGLE, options).length, Number(developerEnabled));
        assert.equal(matches(DARK_WEB_LABEL, options).length, Number(visible));
        assert.equal(matches(DARK_WEB_EXCEPTIONS, {...options, sites}).length, Number(visible));
        assert.deepEqual(matches(DARK_WEB_EXCEPTIONS, options), []);
        const recent = searchSettings('', {...state,...options}, saved).flatMap(group => group.items);
        assert.deepEqual(recent.map(row => [row.title,row.page]), visible ? [[DARK_WEB_LABEL,'主题']] : []);
      }
    }
  }
});

test('theme changes never rewrite the native choice or site exceptions', () => {
  assert.match(ui, /PersistentStorage.persistProp\('phoneShowDarkWeb', false\)/);
  const theme = ui.split("} else if (name === '主题') {")[1].split("} else if (name === '无障碍')")[0];
  assert.deepEqual([...theme.matchAll(/browserColorScheme === '(\w+)' && this.darkWebVisible\(\)/g)]
    .map(match => match[1]), ['system', 'dark']);
  assert.doesNotMatch(theme, /send\('siteSettings'/);
  for (const width of [390,900]) {
    const {page,messages} = searchPage(width);
    Object.assign(page, {developerEnabled:true,showDarkWeb:true,browserColorScheme:'system',siteSettings:[]});
    page.changeDarkWeb(true);
    const item = {...setting('darkWeb'), editable:false};
    page.siteSettings = [item];
    page.changeDarkWeb(false);
    item.editable = true;
    page.changeDarkWeb(true);
    page.browserColorScheme = 'light';
    page.changeDarkWeb(false);
    page.browserColorScheme = 'dark';
    page.showDarkWeb = false;
    page.changeDarkWeb(false);
    assert.deepEqual(messages, []);
    page.showDarkWeb = true;
    page.changeDarkWeb(false);
    item.enabled = false;
    page.browserColorScheme = 'system';
    page.changeDarkWeb(true);
    assert.deepEqual(messages, [['siteSettings','{"darkWeb":false}'], ['siteSettings','{"darkWeb":true}']]);
  }
  assert.equal(security.siteSummary(setting('darkWeb')), '随 Chromium 的深色主题开启');
  assert.equal(security.siteSummary({...setting('darkWeb'), enabled:false}), '已关闭');
  assert.match(security.siteDescriptions.get('darkWeb').detail, /Chromium 使用深色主题时.*浅色网页转换为深色/);
  for (const allowed of [true, false]) {
    assert.equal(security.ruleValueLabel({category:'darkWeb', allowed}),
      allowed ? '强制使用深色模式' : '保留网页原有配色');
  }
});

test('About rows have native pressed feedback and long press copies only the local summary', async () => {
  const about = ui.split("name === '关于 Chromium') {")[1].split("name === '法律信息') {")[0];
  assert.deepEqual([...about.matchAll(/(PhoneAppVersion|AboutPreference|KernelVersion|AboutLink)\(\{ label: '([^']+)'/g)].map(m => m.slice(1)), [
    ['PhoneAppVersion','应用版本'], ['KernelVersion','内核版本'],
    ['AboutPreference','操作系统'], ['AboutLink','项目地址'], ['AboutLink','问题反馈'], ['AboutPreference','法律信息']
  ]);
  assert.match(about, /open: \(\) => this.openPreference\('法律信息'\)/);
  assert.ok(about.includes("label: '项目地址', open: () => this.googleLink(projectUrl)"));
  assert.ok(about.includes("label: '问题反馈', open: () => this.googleLink(projectUrl + '/issues')"));
  const preferences = read('../ets/PhonePreference.ets');
  const row = preferences.split('export struct AboutPreference {')[1].split('@Component')[0];
  assert.match(row, /Button\(\{ type: ButtonType.Normal, stateEffect: true \}\)/);
  assert.match(row, /\.priorityGesture\(LongPressGesture.*this\.copyDetail\(\)/);
  assert.match(row, /\.onClick\(\(\) => this\.open\(\)\)/);
  const copy = row.slice(row.indexOf('  private async copyDetail('), row.indexOf('  build()'));
  const copied = [];
  const pasteboard = {
    MIMETYPE_TEXT_PLAIN: 'text/plain', ShareOption:{LOCALDEVICE:1},
    createData: (mime, text) => ({mime, text, getProperty: () => ({}), setProperty(p) { this.scope = p.shareOption; }}),
    getSystemPasteboard: () => ({setData: async data => copied.push([data.mime, data.text, data.scope])})
  };
  const notices = [];
  const Row = Function('pasteboard', 'showPhoneNotice', stripTypeScriptTypes('class Row {\n' + copy + '\n}') +
    '\nreturn Row;')(pasteboard, (_, text) => notices.push(text));
  const aboutRow = Object.assign(new Row(), {label:'内核版本', detail:'Chromium 158', open:assert.fail,
    getUIContext: () => ({getHostContext: () => ({})})});
  await aboutRow.copyDetail();
  pasteboard.getSystemPasteboard = () => ({setData: async () => { throw Error('unavailable'); }});
  await aboutRow.copyDetail();
  assert.deepEqual(copied, [['text/plain', 'Chromium 158', 1]]);
  assert.deepEqual(notices, ['已复制', '未能复制内核版本']);
});

function aboutVersion(enabled, prompt) {
  const view = read('../ets/PhonePreference.ets').split('export struct KernelVersion {')[1];
  const behavior = view.slice(view.indexOf('  private remaining:'), view.indexOf('  build()'));
  const Version = Function(stripTypeScriptTypes('class Version {\n' + behavior + '\n}') + '\nreturn Version;')();
  const page = Object.assign(new Version(), {
    developerEnabled: enabled, getUIContext: () => ({getPromptAction: () => prompt})
  });
  page.aboutToAppear();
  return page;
}

test('only the kernel version unlocks Developer options after seven taps in one visit', async () => {
  const shown = [], closed = [];
  const prompt = {
    openToast: async options => shown.push(options),
    closeToast: id => closed.push(id)
  };
  const previous = aboutVersion(false, prompt);
  previous.tapVersion();
  previous.tapVersion();
  const page = aboutVersion(previous.developerEnabled, prompt);
  for (let i = 1; i <= 7; i++) {
    page.tapVersion();
    await Promise.resolve();
    assert.equal(page.developerEnabled, i === 7);
    assert.equal(shown.length, Math.max(0, i - 2));
  }
  page.tapVersion();
  assert.deepEqual(shown.map(t => t.message), [
    '4 more taps to enable Developer options.', '3 more taps to enable Developer options.',
    '2 more taps to enable Developer options.', '1 more tap to enable Developer options.',
    'Developer options are now enabled.'
  ]);
  assert.deepEqual(shown.map(t => t.duration), [2000, 2000, 2000, 2000, 3500]);
  assert.deepEqual(closed, [1, 2, 3, 4]);
  aboutVersion(page.developerEnabled, prompt).tapVersion();
  assert.equal(shown.at(-1).message, 'Developer options are already enabled.');
  assert.match(ui, /PersistentStorage.persistProp\('phoneDeveloperEnabled', false\)/);
  assert.match(ui, /@StorageLink\('phoneDeveloperEnabled'\) developerEnabled/);
  assert.match(ui, /KernelVersion\(\{ label: '内核版本', detail: 'Chromium [^']+', developerEnabled: \$developerEnabled/);
  assert.equal(ui.match(/KernelVersion\(\{/g).length, 1);
  assert.match(read('../ets/PhonePreference.ets'), /AboutPreference\(\{ label: this.label, detail: this.detail, open: \(\) => this.tapVersion\(\)/);
});

test('late countdown toast IDs cannot replace the enabled toast on rapid taps', async () => {
  const pending = [], closed = [];
  const page = aboutVersion(false, {
    openToast: () => new Promise(resolve => pending.push(resolve)),
    closeToast: id => closed.push(id)
  });
  for (let i = 0; i < 7; i++) { page.tapVersion(); }
  assert.equal(page.developerEnabled, true);
  for (const i of [4, 2, 1, 3, 0]) { pending[i](i); }
  await Promise.resolve();
  assert.equal(page.toastId, 4);
  assert.deepEqual(closed, [2, 1, 3, 0]);
});

test('hiding experimental exceptions preserves the stored rules and nonexperimental site data', () => {
  const dark = {category:'darkWeb'}, popups = {category:'popups'};
  const host = {host:'example.test', cookies:0, bytes:0, rules:[dark]};
  const sites = [host, {...host, rules:[dark, popups]}, {...host, zoom:120},
    {...host, bytes:1024}, {...host, cookies:1}, {...host, rules:[popups]}];
  const visible = security.regularSiteData(sites);
  assert.deepEqual(visible.map(s => s.rules), [[popups], [], [], [], [popups]]);
  assert.equal(visible[1].zoom, 120);
  assert.equal(visible[2].bytes, 1024);
  assert.equal(visible[3].cookies, 1);
  assert.deepEqual(sites[1].rules, [dark, popups]);
});

test('site search results open the main engine page and respect available sections', () => {
  const oldPage = '管理搜索引擎和网站搜索';
  const oldRecent = rememberSetting('[]', oldPage, oldPage);
  const saved = rememberSetting(oldRecent, '搜索引擎', '网站搜索');
  for (const developerEnabled of [false, true]) {
    const enabled = {...state, siteSearchEnabled:true, developerEnabled};
    assert.deepEqual(searchSettings('', enabled, oldRecent), []);
    assert.deepEqual(searchSettings(oldPage, enabled), []);
    for (const query of ['', '网站搜索', '添加网站', '未使用的快捷字词']) {
      const results = on => searchSettings(query, {...enabled, siteSearchEnabled:on}, saved)
        .flatMap(group => group.items).filter(item => item.page === '搜索引擎');
      assert.deepEqual(results(false), []);
      assert.deepEqual(results(true), [{title:'网站搜索', summary:'', page:'搜索引擎'}]);
    }
  }
  const plain = {...state, hasRecentEngines:true, siteSearchEnabled:false};
  assert.equal(searchSettings('最近用过的搜索引擎', plain)[0].items[0].page, '搜索引擎');
  for (const query of ['网站搜索', '添加网站', '未使用的快捷字词']) {
    assert.ok(!searchSettings(query, plain).flatMap(g => g.items).some(item => item.page === '搜索引擎'));
  }
  assert.ok(!ui.includes(oldPage));
  assert.match(ui, /name === '搜索引擎' && this\.siteSearchEnabled\) \{\s*PhoneSiteSearch\(\{ engines: this\.engines,/);
  assert.match(ui, /name === '搜索引擎'\) \{\s*PhonePageScroll[^]*?最近用过的搜索引擎/);
});

test('developer options only configure site search and the search engine page reads engines directly', () => {
  const developer = ui.slice(ui.indexOf('} else if (name === DEVELOPER_OPTIONS &&'), ui.indexOf("} else if (name === '工具栏中的快捷方式')"));
  assert.match(developer, /PreferenceSwitch\(\{ label: SITE_SEARCH_TOGGLE/);
  assert.doesNotMatch(developer, /openPreference|PhoneSiteSearch|PreferenceRow/);
  for (const width of [390, 900]) {
    const {page, stack, messages} = searchPage(width);
    for (const name of [DEVELOPER_OPTIONS, 'site/darkWeb']) { page.openPreference(name); }
    assert.deepEqual(stack, []);
    assert.deepEqual(messages, []);
    page.developerEnabled = true;
    page.openPreference(DEVELOPER_OPTIONS);
    page.openPreference('site/darkWeb');
    assert.deepEqual(stack, [DEVELOPER_OPTIONS]);
    Object.assign(page, {showDarkWeb:true, browserColorScheme:'dark', siteSettings:[{...setting('darkWeb'),canAdd:true}]});
    page.openPreference('主题');
    page.openPreference('site/darkWeb');
    assert.deepEqual(stack, [DEVELOPER_OPTIONS, '主题', 'site/darkWeb']);
    assert.deepEqual(messages, [['engines'], ['siteSettings'], ['siteSettings', '{"rulesFor":"darkWeb"}']]);
    page.navigateBack();
    assert.equal(stack.at(-1), '主题');
    for (const siteSearchEnabled of [false, true]) {
      const settings = searchPage(width);
      Object.assign(settings.page, {siteSearchEnabled, siteSearchConfigured:!siteSearchEnabled});
      settings.page.openPreference('搜索引擎');
      assert.deepEqual(settings.stack, ['搜索引擎']);
      assert.deepEqual(settings.messages, [['engines']]);
    }
  }
});

test('only unlocked settings can find the manual search switch, regardless of the running flag', () => {
  const saved = rememberSetting('[]', DEVELOPER_OPTIONS, SITE_SEARCH_TOGGLE);
  for (const siteSearchEnabled of [false, true]) {
    for (const query of ['', SITE_SEARCH_TOGGLE]) {
      assert.deepEqual(searchSettings(query, {...state, siteSearchEnabled}, saved), []);
      const results = searchSettings(query, {...state, siteSearchEnabled, developerEnabled: true}, saved);
      assert.deepEqual(results[0].items, [{title:SITE_SEARCH_TOGGLE, page:DEVELOPER_OPTIONS, summary:''}]);
    }
  }
});

test('changing the site search flag leaves the running mode in place until restart', () => {
  const {page, messages} = searchPage(390);
  Object.assign(page, {siteSearchEnabled:false, siteSearchConfigured:false, siteSearchWritable:true});
  page.changeSiteSearch(true);
  page.developerEnabled = true;
  page.siteSearchWritable = false;
  page.changeSiteSearch(true);
  page.siteSearchWritable = true;
  page.changeSiteSearch(false);
  assert.deepEqual(messages, []);
  page.changeSiteSearch(true);
  assert.deepEqual(messages, [['setSiteSearchEnabled','on']]);
  assert.equal(page.siteSearchConfigured, false);
  page.siteSearchConfigured = true;
  assert.equal(page.siteSearchEnabled, false);
  page.siteSearchEnabled = true;
  page.changeSiteSearch(false);
  assert.deepEqual(messages.at(-1), ['setSiteSearchEnabled','off']);
  page.siteSearchConfigured = false;
  assert.equal(page.siteSearchEnabled, true);
  page.changeSiteSearch(true);
  assert.deepEqual(messages.at(-1), ['setSiteSearchEnabled','on']);
  assert.equal(page.siteSearchEnabled, true);
});
