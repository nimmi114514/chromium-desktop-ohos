import type { PrivacyState, SiteSetting, DataType } from './PhoneSecurityModel';
import { dataTypes, cookieChoices, cookieDetails, secureDnsDescription, httpsSummary,
  protectionNames, protectionDetails, preloadNames, preloadDetails, promptNames, siteDescriptions, siteLabels,
  biometricDetail, hasSystemPermissions, siteExceptionSummary, siteSummary } from './PhoneSecurityModel';

export const toolbarActions: string[] = ['打开新的标签页', '分享此页', '添加到书签', '翻译'];
export const basicSettings: string[] = ['搜索引擎', '地址栏', '隐私与安全', '安全检查', '默认浏览器', '自动填充和密码'];
export const DEVELOPER_OPTIONS = 'Developer options';
export const DARK_WEB_TOGGLE = '在主题设置中显示网页深色选项';
export const DARK_WEB_LABEL = '尽可能对网站应用深色主题';
export const DARK_WEB_EXCEPTIONS = '网页深色主题例外情况';

export function showDarkWebOptions(developer: boolean, show: boolean, scheme: string): boolean {
  return developer && show && (scheme === 'system' || scheme === 'dark');
}

export const MULTIPROCESS_TOGGLE = '多进程模式';
export const SITE_SEARCH_TOGGLE = '手动添加搜索引擎';

export function advancedSettings(developerEnabled: boolean): string[] {
  const pages = ['标签页和标签页分组', '首页', '通知', '外观', '无障碍', '网站设置', '语言', '下载内容'];
  if (developerEnabled) { pages.push(DEVELOPER_OPTIONS); }
  pages.push('关于 Chromium');
  return pages;
}

export interface SettingsMatch {
  title: string;
  summary: string;
  page: string;
}

export interface SettingsGroup {
  heading: string;
  items: SettingsMatch[];
}

// Only index settings metadata. In particular, don't search account identities,
// custom URLs, site exceptions, form values or the user's browsing history.
export interface SettingsSearchState {
  developerEnabled?: boolean;
  showDarkWeb?: boolean;
  colorScheme?: string;
  showMultiprocess?: boolean;
  siteSearchEnabled?: boolean;
  hasRecentEngines?: boolean;
  largeScreen: boolean;
  showHome: boolean;
  signedIn: boolean;
  canSignout: boolean;
  canEncrypt: boolean;
  syncAll: boolean;
  syncTypes: string[];
  languageEditable: boolean;
  hasTranslateTarget: boolean;
  passkeyCustom: boolean;
  googleVerification: string;
  systemPasskeyDetail: string;
  googlePasskeyDetail: string;
  biometrics: boolean;
  protectionLevel: number;
  privacy: PrivacyState;
  preferences: SiteSetting[];
  sites: SiteSetting[];
  summary: (page: string) => string;
}

function normalized(value: string): string {
  return value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
}

// Use Android SettingsIndexData's title / partial title / summary order,
// keeping the original preference order within each rank. Descendants inherit their top-level settings category.
class SettingsIndex {
  private recent: string[] = [];
  private current = new Map<string, SettingsMatch>();
  private query: string;
  private sections = new Map<string, string>();
  private ranks: Map<string, SettingsMatch[]>[] = [
    new Map<string, SettingsMatch[]>(), new Map<string, SettingsMatch[]>(), new Map<string, SettingsMatch[]>()
  ];

  constructor(query: string, recent: string[]) {
    this.recent = recent;
    this.query = normalized(query);
  }

  add(heading: string, title: string, summary: string = '', page: string = heading, aliases: string[] = []): void {
    if (!this.query) {
      const key = settingsKey(page, title);
      if (this.recent.includes(key) && !this.current.has(key)) {
        this.current.set(key, { title, summary, page });
      }
      return;
    }
    const name = normalized(title);
    const rank = name === this.query ? 0 : name.includes(this.query) ? 1 : 2;
    if (rank === 2 && !normalized(summary).includes(this.query) &&
        !aliases.some((alias: string) => normalized(alias).includes(this.query))) { return; }
    const item: SettingsMatch = { title, summary, page };
    const groups = this.ranks[rank];
    const section = this.sections.get(heading) || heading;
    const items = groups.get(section);
    if (items) { items.push(item); }
    else { groups.set(section, [item]); }
  }

  link(parent: string, page: string, summary: string = ''): void {
    // Register even if this link does not itself match the query.
    this.sections.set(page, this.sections.get(parent) || parent);
    this.add(parent, page, summary, page);
  }

  rows(page: string, titles: string[]): void {
    titles.forEach((title: string) => this.add(page, title));
  }

  results(): SettingsGroup[] {
    if (!this.query) {
      const items: SettingsMatch[] = [];
      this.recent.forEach((key: string) => {
        const item = this.current.get(key);
        if (item) { items.push(item); }
      });
      return items.length ? [{ heading: '最近用过', items }] : [];
    }
    const byPage = new Map<string, SettingsGroup>();
    this.ranks.forEach((groups: Map<string, SettingsMatch[]>) => {
      groups.forEach((items: SettingsMatch[], heading: string) => {
        const earlier = byPage.get(heading);
        if (earlier) { earlier.items = earlier.items.concat(items); }
        else { byPage.set(heading, { heading, items }); }
      });
    });
    return Array.from(byPage.values());
  }
}

function accountSettings(index: SettingsIndex, state: SettingsSearchState): void {
  const services = 'Google 服务';
  index.add('我与 Google', state.signedIn ? '账号' : '登录 Chromium', state.signedIn ? '同步' : 'Google 账号', '账号');
  index.add('我与 Google', services, '', services);
  index.add(services, '允许登录 Chromium', state.signedIn ? '如需关闭，请先退出 Chromium。' : '');
  index.add(services, '改善搜索和浏览体验', '向 Google 发送您访问的网页的网址');
  index.add(services, '改善搜索建议', '将您在地址栏中输入的内容发送给默认搜索引擎');
  if (!state.signedIn) { return; }
  if (state.syncAll && state.syncTypes.length) { index.add('账号', '同步所有内容'); }
  index.rows('账号', state.syncTypes);
  index.link('账号', '个性化 Google 服务');
  index.add('个性化 Google 服务', '网络与应用活动', '管理您的 Google 活动记录');
  index.link('账号', '加密');
  if (state.canEncrypt) { index.add('加密', '使用您自己的同步密码短语'); }
  index.rows('账号', ['查看保存在账号中的数据', '管理您的 Google 账号']);
  if (state.canSignout) { index.add('账号', '退出登录'); }
}

function privacySettings(index: SettingsIndex, state: SettingsSearchState): void {
  const privacy = '隐私与安全';
  const info = state.privacy;
  const has = (key: string): boolean => state.preferences.some((item: SiteSetting) => item.key === key);
  index.link(privacy, '删除浏览数据', '删除历史记录、Cookie、网站数据、缓存内容…');
  dataTypes.forEach((item: DataType) => index.add('删除浏览数据', item.title));
  index.link(privacy, '隐私指南', '逐步了解重要的隐私和安全设置');
  if (info.blockThirdParty !== undefined) {
    const cookies = '第三方 Cookie';
    index.link(privacy, cookies, info.blockThirdParty ? '已屏蔽第三方 Cookie' : '允许使用第三方 Cookie');
    cookieChoices.forEach((name: string, i: number) => index.add(cookies, name, cookieDetails[i]));
    index.link(cookies, '允许第三方 Cookie');
    index.link(cookies, '阻止第三方 Cookie');
    if (info.relatedSites !== undefined) {
      index.add('阻止第三方 Cookie', '允许关联网站查看您在该群组中的活动记录',
        '公司可以定义一组网站，允许它们使用 Cookie 在该群组中分享您的活动记录。在无痕模式下，此设置处于关闭状态。');
    }
    if (info.cookiesEditable) {
      index.add(cookies, '添加网站例外情况', info.blockThirdParty ? '允许指定网站使用第三方 Cookie' : '为指定网站屏蔽第三方 Cookie');
    }
  }
  index.link(privacy, '发送“Do Not Track”请求');
  if (has('optOut')) { index.link(privacy, '通用退出机制'); }
  if (info.preload !== undefined) {
    index.link(privacy, '预加载网页', preloadNames[info.preload]);
    preloadNames.forEach((name: string, i: number) => index.add('预加载网页', name, preloadDetails[i]));
  }
  index.add(privacy, '离开 Chromium 时锁定无痕式标签页', '使用设备屏幕锁定功能查看打开的无痕式标签页');
  index.link(privacy, '安全浏览', protectionNames[state.protectionLevel]);
  protectionNames.forEach((name: string, i: number) => index.add('安全浏览', name, protectionDetails[i]));
  if (has('leaks')) { index.add(privacy, '发现密码遭遇数据泄露时向您发出警告', '当您使用的密码遭遇数据泄露时，Chromium 会通知您'); }
  if (info.httpsMode !== undefined) {
    const https = '在使用不安全的连接前询问';
    index.link(privacy, https, '在建立连接时优先使用 HTTPS，并在网站不支持 HTTPS 时向您发出警告');
    if (info.balanced) {
      index.add(https, httpsSummary(3), '不适用于专用网站，例如您公司网络中的网站');
      index.add(https, httpsSummary(2), '包括专用网站');
    }
  }
  if (info.dnsMode !== undefined) {
    // Android indexes the switch (secure_dns_settings.xml) before the
    // privacy link (privacy_preferences.xml). Both have the same title.
    // The provider picker has no indexed title or summary of its own.
    index.add(privacy, '使用安全 DNS', secureDnsDescription, '使用安全 DNS');
    index.add(privacy, '使用安全 DNS');
  }
  index.add('安全检查', '网站权限', '查看 Chromium 为不常访问的网站移除的权限。');
  index.add('安全检查', 'Chromium 无痕模式', '无痕模式可实现私密浏览，与您共用设备的其他人无法知晓您浏览了什么内容');
  index.add('安全检查', 'Chromium 的安全工具', '借助 Chromium 中的工具，您可以安全地浏览并掌控个人数据的安全');
}

function autofillSettings(index: SettingsIndex, state: SettingsSearchState): void {
  const parent = '自动填充和密码';
  const passwords = 'Google 密码管理工具';
  const passkeys = '通行密钥';
  const has = (key: string): boolean => state.preferences.some((item: SiteSetting) => item.key === key);
  index.link(parent, passwords, '密码 • 通行密钥');
  index.link(parent, passkeys, state.summary(passkeys));
  index.link(parent, '支付方式', '信用卡和借记卡');
  index.link(parent, '联系信息', '地址');
  index.link(passwords, '密码检查', '检查已保存的密码');
  index.add('密码检查', '检查 Google 账号中的密码', 'passwords.google.com');
  if (has('passwords')) { index.add(passwords, '提示保存密码'); }
  if (has('autoSignIn')) { index.add(passwords, '自动登录', '使用已保存的凭据自动登录网站'); }
  index.add(passwords, '填充密码前验证身份', '验证后填充浏览器保存的密码。密码保险箱由系统验证。');
  index.add(passwords, '管理 Google 账号中的密码', 'passwords.google.com');
  index.add(passkeys, '新通行密钥的保存位置');
  index.add(passkeys, '鸿蒙系统通行密钥', state.systemPasskeyDetail);
  index.add(passkeys, passwords, state.googlePasskeyDetail);
  index.add(passkeys, '每次询问', '创建时从可用的保存位置中选择');
  if (state.passkeyCustom) { index.add(passkeys, '恢复默认保存位置'); }
  if (state.googleVerification === 'pin') {
    index.add(passkeys, '启用生物验证', biometricDetail(state.biometrics, false));
  } else if (state.googleVerification === 'both') {
    index.add(passkeys, '优先使用生物验证', biometricDetail(state.biometrics, true));
  }
  index.add(passkeys, '密码和通行密钥');
  if (has('payments')) { index.add('支付方式', '保存并填写付款方式'); }
  if (has('canMakePayment')) { index.add('支付方式', '查询付款方式', '允许网站检查您是否已保存付款方式'); }
  index.add('支付方式', '管理付款方式', 'payments.google.com');
  if (has('addresses')) { index.add('联系信息', '保存并填写地址'); }
  index.add('联系信息', '管理地址', 'Google 账号');
}

function siteSettings(index: SettingsIndex, state: SettingsSearchState): void {
  const parent = '网站设置';
  index.link(parent, '所有网站');
  index.link(parent, '缩放');
  index.link(parent, '已存储的数据');
  state.sites.forEach((site: SiteSetting) => {
    if (site.key === 'darkWeb') { return; }
    const title = siteLabels.get(site.key);
    if (!title) { return; }
    const page = 'site/' + site.key;
    const choices = siteDescriptions.get(site.key);
    index.add(parent, title, siteSummary(site), page);
    if (choices) {
      index.add(parent, choices.allow, choices.detail, page);
      if (choices.block) { index.add(parent, choices.block, '', page); }
    }
    if (site.enabled && site.prompt !== undefined) {
      promptNames.forEach((label: string) => index.add(parent, label, title, page));
    }
    if (site.key === 'desktop' && site.enabled) {
      index.add(parent, '当窗口狭窄时，请求使用移动版视图', '', page);
    }
    if (site.key === 'notifications') { index.add(parent, '系统通知设置', '', page); }
    if (hasSystemPermissions(site.key)) { index.add(parent, '系统权限设置', title, page); }
    if (site.canAdd) { index.add(parent, '添加网站例外情况', siteExceptionSummary(site) || title, page); }
  });
}

// Android RecentSearchQueue uses insertion order. Keep only entry keys, never
// the typed query or summaries. Resolve them against the current settings index.
function settingsKey(page: string, title: string): string {
  return page + '\n' + title;
}

function recentKeys(saved: string): string[] {
  if (!saved || saved === '[]') { return []; }
  try {
    const keys = JSON.parse(saved) as string[];
    if (Array.isArray(keys) && keys.length <= 3 &&
      keys.every((key: string) => typeof key === 'string' && key.includes('\n'))) {
      // Saved results use the displayed title as part of their key.
      const renamed = keys.map((key: string) => {
        if (key === settingsKey('site/darkWeb', '自动调暗网站') ||
            key === settingsKey('site/darkWeb', siteLabels.get('darkWeb')!)) {
          return settingsKey('主题', DARK_WEB_LABEL);
        }
        return key;
      });
      return renamed.filter((key: string, i: number) => renamed.indexOf(key) === i);
    }
  } catch (_) {}
  return [];
}

export function rememberSetting(saved: string, page: string, title: string): string {
  const keys = recentKeys(saved);
  const key = settingsKey(page, title);
  if (page && title && !keys.includes(key)) { keys.push(key); }
  return JSON.stringify(keys.slice(-3));
}

export function searchSettings(query: string, state: SettingsSearchState, saved: string = '[]'): SettingsGroup[] {
  const recent = query.trim() ? [] : recentKeys(saved);
  if (!query.trim() && !recent.length) { return []; }
  const index = new SettingsIndex(query.trim(), recent);
  accountSettings(index, state);
  if (state.developerEnabled) {
    index.add(DEVELOPER_OPTIONS, DARK_WEB_TOGGLE, '', DEVELOPER_OPTIONS,
      ['强制网页深色模式', '自动调暗网站', '强制深色模式']);
    index.add(DEVELOPER_OPTIONS, SITE_SEARCH_TOGGLE);
    if (state.showMultiprocess) { index.add(DEVELOPER_OPTIONS, MULTIPROCESS_TOGGLE); }
  }
  if (state.siteSearchEnabled) {
    index.add('搜索引擎', '网站搜索', '', '搜索引擎', ['添加网站', '未使用的快捷字词']);
  } else if (state.hasRecentEngines) {
    index.add('搜索引擎', '最近用过的搜索引擎');
  }
  basicSettings.forEach((page: string) => {
    if (!state.largeScreen || page !== '地址栏') { index.add('基本', page, state.summary(page), page); }
  });
  advancedSettings(!!state.developerEnabled).forEach((page: string) => index.add('高级', page, state.summary(page), page));
  if (!state.largeScreen) { index.rows('地址栏', ['顶部', '底部']); }
  privacySettings(index, state);
  autofillSettings(index, state);
  index.add('标签页和标签页分组', '移至“闲置”部分', state.summary('已停用'), '已停用');
  index.add('标签页和标签页分组', '已停用', '选择何时自动将标签页和标签页分组移至“闲置”部分。', '已停用');
  for (const title of ['一律不', '闲置 7 天后', '闲置 14 天后', '闲置 21 天后']) {
    index.add('标签页和标签页分组', title, '', '已停用');
  }
  index.add('标签页和标签页分组', '归档重复的标签页', '现在，所有重复的标签页也将归档，最近使用的副本除外。', '已停用');
  index.add('标签页和标签页分组', '自动关闭闲置标签页', '闲置标签页和分组将在 3 个月后关闭', '已停用');
  if (state.preferences.some((item: SiteSetting) => item.key === 'autoOpenSyncedTabGroups')) {
    index.add('标签页和标签页分组', '自动打开其他设备的标签页分组');
  }
  index.rows('标签页和标签页分组', ['标签页组', '最近打开的标签页']);
  if (state.showHome) { index.rows('首页', ['Chromium 首页', '自定义网址']); }
  index.link('外观', '主题', state.summary('主题'));
  index.link('外观', '工具栏中的快捷方式', state.summary('工具栏中的快捷方式'));
  index.rows('工具栏中的快捷方式', toolbarActions);
  index.add('主题', '系统默认设置', '在设备开启深色主题时启用深色主题');
  index.rows('主题', ['浅色', '深色']);
  if (showDarkWebOptions(!!state.developerEnabled, !!state.showDarkWeb, state.colorScheme || '')) {
    index.add('主题', DARK_WEB_LABEL, '', '主题', ['强制网页深色模式', '自动调暗网站', '强制深色模式']);
    if (state.sites.some((site: SiteSetting) => site.key === 'darkWeb' && site.canAdd)) {
      index.add('主题', DARK_WEB_EXCEPTIONS, '', 'site/darkWeb', ['添加网站例外情况', '保留网页原有配色']);
    }
  }
  index.add('无障碍', '默认缩放设置', '在您访问的所有网站上放大或缩小文字和图片');
  index.add('无障碍', '显示缩放选项', '在主菜单中显示缩放选项');
  if (state.preferences.some((item: SiteSetting) => item.key === 'forceZoom')) {
    index.add('无障碍', '强制启用缩放', '取代网站不允许缩放的请求');
  }
  if (state.preferences.some((item: SiteSetting) => item.key === 'caret')) {
    index.add('无障碍', '使用光标浏览网页', '使用文本光标在网页中浏览');
  }
  siteSettings(index, state);
  if (state.preferences.some((item: SiteSetting) => item.key === 'unusedPermissions')) {
    index.add('网站设置', '移除未使用的网站的权限', '自动移除您最近未访问的网站的权限');
  }
  index.add('语言', '当前设备语言', 'Chromium 的语言');
  index.add('语言', '首选语言', '让网站知道您所用的语言。它们将尽可能以这些语言显示内容。');
  if (state.languageEditable) { index.link('语言', '添加语言'); }
  const translate = state.preferences.find((item: SiteSetting) => item.key === 'translate');
  if (translate) { index.add('语言', '询问是否要在其他语言的网页上显示 Google 翻译'); }
  if (translate?.enabled && state.hasTranslateTarget) {
    index.add('语言', '翻译成所选语言');
    index.add('语言', '自动翻译以下语言', '', '自动翻译');
    index.add('语言', '不询问是否翻译这些语言', '', '一律不翻译');
  }
  index.add('下载内容', '下载内容保存位置');
  index.add('关于 Chromium', '应用版本', '检查更新');
  index.rows('关于 Chromium', ['内核版本', '操作系统']);
  index.add('关于 Chromium', '项目地址', 'GitHub', '关于 Chromium', ['源码', '源代码']);
  index.add('关于 Chromium', '问题反馈', 'GitHub Issues');
  index.link('关于 Chromium', '法律信息', '开源许可和服务条款');
  index.rows('法律信息', ['开源许可', 'Google 服务条款', 'Google 隐私权政策']);
  return index.results();
}
