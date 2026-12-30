// Values sent by the phone bridge use Chromium's enums, not list indices.
export interface DesktopPattern {
  host: string;
  domain: boolean;
  enabled: boolean;
}

export interface SiteZoom {
  host: string;
  percent: number;
}

export interface SiteSetting {
  key: string;
  enabled: boolean;
  editable: boolean;
  ask?: boolean;
  canAdd?: boolean;
  narrow?: boolean;
  windowEditable?: boolean;
  patterns?: DesktopPattern[];
  prompt?: number;
  promptEditable?: boolean;
}

export interface SiteRule {
  category: string;
  primary: string;
  secondary: string;
  editable: boolean;
  allowed: boolean;
  grant?: string;
  canAllow?: boolean;
  value?: number;
  precise?: boolean;
}

// One embedded origin may have opposite decisions on different top-level
// sites. Android lists it once for each decision, then lists the embedders.
export interface SiteAccessGroup {
  key: string;
  name: string;
  summary: string;
  count: number;
}

export function accessGroupKey(rule: SiteRule): string {
  if (rule.category === 'storageAccess') { return rule.primary + '|' + String(rule.allowed); }
  return rule.grant !== undefined ? rule.secondary : '';
}

export function accessGroups(rules: SiteRule[]): SiteAccessGroup[] {
  const groups = new Map<string, SiteAccessGroup>();
  rules.forEach((rule:SiteRule) => {
    const key = accessGroupKey(rule);
    if (!key) { return; }
    const group = groups.get(key);
    if (group) { group.count++; return; }
    const embedded = rule.category === 'storageAccess';
    groups.set(key, {key:key, name:embedded ? rule.primary : (rule.grant || siteLabels.get(rule.category) || ''),
      summary:embedded ? (rule.allowed ? '已允许' : '已屏蔽') : '已获授权', count:1});
  });
  return Array.from(groups.values());
}

export interface DnsProvider {
  name: string;
  server: string;
  policy: string;
}

export interface PrivacyState {
  blockThirdParty?: boolean;
  cookiesEditable?: boolean;
  relatedSites?: boolean;
  relatedEditable?: boolean;
  preload?: number;
  preloadEditable?: boolean;
  httpsMode?: number;
  httpsEditable?: boolean;
  balanced?: boolean;
  dnsMode?: number;
  dnsEditable?: boolean;
  dnsTemplate?: string;
  dnsInvalid?: boolean;
  providers?: DnsProvider[];
}

export interface SafetyState {
  busy?: boolean;
  hasPasswords?: boolean;
  compromised?: number;
  reused?: number;
  weak?: number;
  revoked?: string[];
}

export function biometricDetail(available: boolean, configured: boolean): string {
  if (configured) {
    return available ? '创建或使用 Google 通行密钥时验证指纹或人脸。关闭后使用 Google PIN' : '生物验证不可用时使用 Google PIN';
  }
  return available ? '向 Google 验证一次身份，之后可用指纹或人脸创建和使用通行密钥' : '请先在系统设置中录入指纹或人脸';
}

export interface DataType { key: string; title: string }
export const dataTypes: DataType[] = [
  { key: 'history', title: '浏览记录' }, { key: 'cookies', title: 'Cookie 和网站数据' },
  { key: 'cache', title: '缓存的图片和文件' }, { key: 'tabs', title: '打开的标签页' },
  { key: 'passwords', title: '保存的密码' }, { key: 'forms', title: '自动填充表单数据' },
  { key: 'sites', title: '网站设置' }
];

export const cookieChoices: string[] = ['允许使用第三方 Cookie', '屏蔽第三方 Cookie'];
export const cookieDetails: string[] = [
  '网站可以利用 Cookie 了解您在不同网站上的浏览活动。',
  '网站无法利用第三方 Cookie 了解您在不同网站上的浏览活动。部分网站的功能可能无法正常使用。'
];
export const protectionDetails: string[] = [
  '不会防范危险的网站、下载内容和扩展程序。',
  '防范已知危险的网站、下载内容和扩展程序',
  '实时防范危险的网站、下载内容和扩展程序'
];
export const preloadDetails: string[] = [
  '不预加载网页',
  '预加载您访问的部分网页。从 Google 网站或应用链接到的网页可能会通过 Google 服务器预加载。',
  '预加载更多网页。被其他网站或应用请求的网页可能会通过 Google 服务器预加载。'
];
export const protectionNames: string[] = ['不保护（不建议）', '标准保护', '增强型保护'];
export const preloadNames: string[] = ['无预加载', '标准预加载', '扩展型预加载'];
export const privacyPages: string[] = ['隐私与安全', '隐私指南', '第三方 Cookie', '允许第三方 Cookie', '阻止第三方 Cookie', '发送“Do Not Track”请求',
  '通用退出机制', '预加载网页', '标准预加载', '扩展型预加载', '安全浏览', '增强型保护', '标准保护',
  '在使用不安全的连接前询问', '使用安全 DNS', '安全检查', '密码检查', '已移除的权限'];
export const siteLabels = new Map<string, string>([
  ['location', '位置信息'], ['camera', '摄像头'], ['microphone', '麦克风'], ['notifications', '通知'],
  ['sensors', '动作传感器'], ['clipboard', '剪贴板'], ['motion', '您对设备的使用情况'],
  ['localNetwork', '本地网络访问权限'], ['loopback', '此设备上的应用和服务'], ['usb', 'USB 设备'],
  ['midi', 'MIDI 设备'], ['autoPip', '自动进入画中画模式'], ['javascript', 'JavaScript'],
  ['images', '图片'], ['popups', '弹出式窗口和重定向'], ['sound', '声音'], ['automaticDownloads', '自动下载'],
  ['intrusive', '侵扰性广告'], ['backgroundSync', '后台同步'], ['storageAccess', '嵌入的内容'],
  ['identity', '第三方登录'], ['antiAbuse', '防滥用功能'],
  ['nfc', 'NFC 设备'], ['serial', '串行端口'], ['hid', 'HID 设备'], ['files', '文件修改'],
  ['bluetooth', '蓝牙设备'], ['scanning', '蓝牙扫描'], ['vr', '虚拟现实'], ['ar', '增强现实'],
  ['hands', '手部追踪'], ['windows', '窗口管理'], ['siteData', '设备上的网站数据'],
  ['desktop', '桌面版网站'], ['darkWeb', '强制网页深色模式'], ['optimizer', 'JavaScript 优化和安全性'],
  ['protectedMedia', '受保护的内容']
]);

// IDS_SETTINGS_SECURE_DNS_DESCRIPTION in Android's zh-CN resources.
export const secureDnsDescription = '确定如何通过安全连接来连接到网站';

export function dnsSummary(info: PrivacyState): string {
  if (info.dnsMode === 0) { return '关闭'; }
  if (info.dnsMode === 1) { return '自动'; }
  if (info.dnsMode !== 2) { return ''; }
  return info.providers?.find((p: DnsProvider) => p.server === info.dnsTemplate)?.name || '自定义';
}

export function httpsSummary(mode: number | undefined): string {
  if (mode === 0) { return '关闭'; }
  if (mode === 2) { return '针对所有网站发出警告'; }
  if (mode === 3) { return '针对不安全的公共网站发出警告'; }
  return '';
}

export function passwordSummary(state: SafetyState): string {
  if (state.busy) { return '正在检查密码…'; }
  if (state.hasPasswords === undefined) { return '无法获取密码检查结果'; }
  if (!state.hasPasswords) { return '没有已保存的密码'; }
  if (!hasRiskCounts(state)) { return '无法获取密码检查结果'; }
  if (state.compromised) { return state.compromised + ' 个密码已泄露'; }
  if (state.reused) { return state.reused + ' 个重复使用的密码'; }
  if (state.weak) { return state.weak + ' 个安全性较低的密码'; }
  return '未发现存在安全问题的密码';
}

export function hasRiskCounts(state: SafetyState): boolean {
  return state.hasPasswords === true && !state.busy && state.weak !== undefined &&
    state.reused !== undefined && state.compromised !== undefined;
}

export function passwordRisk(state: SafetyState): boolean {
  return hasRiskCounts(state) && !!(state.compromised || state.reused || state.weak);
}

export function guideSteps(improve: boolean, history: boolean, protection: number, cookies: boolean): string[] {
  const steps: string[] = ['welcome'];
  if (improve) { steps.push('improve'); }
  if (history) { steps.push('history'); }
  if (protection === 1 || protection === 2) { steps.push('protection'); }
  if (cookies) { steps.push('cookies'); }
  steps.push('done');
  return steps;
}

export function siteExceptionSummary(item: SiteSetting): string {
  if (item.key === 'desktop') {
    return item.enabled ? '始终请求访问移动版网站' : '始终请求访问桌面版网站';
  }
  const block = item.enabled;
  switch (item.key) {
    case 'siteData': return block ? '禁止某个网站将数据保存在您的设备上' : '允许某个网站将数据保存在您的设备上';
    case 'javascript': return block ? '禁止特定网站运行 JavaScript。' : '允许特定网站运行 JavaScript。';
    case 'sound': return block ? '将某个特定网站静音。' : '允许特定网站播放声音。';
    case 'identity': return block ? '禁止使用第三方账号登录特定网站。' : '允许使用第三方账号登录特定网站。';
    case 'optimizer': return block ? '禁止网站使用 V8 优化工具。' : '允许网站使用 V8 优化工具。';
    case 'backgroundSync': return '允许特定网站进行后台同步。';
    case 'automaticDownloads': return '允许网站自动下载多个文件。';
    case 'darkWeb': return '让指定网站保留原有配色';
    default: return '';
  }
}

export function hasSystemPermissions(key: string): boolean {
  return ['location', 'microphone', 'camera', 'bluetooth', 'scanning', 'clipboard'].includes(key);
}

export function siteSummary(item: SiteSetting): string {
  if (item.key === 'desktop') { return item.enabled ? '请求获取桌面版视图' : '请求使用移动视图'; }
  if (item.key === 'darkWeb') { return item.enabled ? '随 Chromium 的深色主题开启' : '已关闭'; }
  if (item.key === 'siteData') { return item.enabled ? '允许网站在您的设备上保存数据' : '不允许网站在您的设备上保存数据'; }
  if (item.key === 'optimizer') { return item.enabled ? '已开启' : '已关闭'; }
  if (item.key === 'protectedMedia') { return item.enabled ? '网站可以播放受保护内容' : '不允许网站播放受保护内容'; }
  if (item.enabled && item.prompt !== undefined) { return promptNames[item.prompt] || '先询问'; }
  if (item.key === 'intrusive') { return item.enabled ? '允许' : '在显示侵扰性或误导性广告的网站上屏蔽广告'; }
  return item.enabled ? (item.ask ? '先询问' : '允许') : '已屏蔽';
}

export interface SiteData {
  host: string;
  bytes: number;
  cookies: number;
  zoom?: number;
  rules: SiteRule[];
}

// Hide experimental exceptions in the ordinary site list without changing
// Chromium's stored rules or removing sites with other data.
export function regularSiteData(sites: SiteData[]): SiteData[] {
  const visible: SiteData[] = [];
  for (const site of sites) {
    const rules = site.rules.filter((rule: SiteRule) => rule.category !== 'darkWeb');
    if (rules.length === site.rules.length) {
      visible.push(site);
    } else if (rules.length || site.cookies || site.bytes || site.zoom) {
      visible.push({ host: site.host, bytes: site.bytes, cookies: site.cookies, zoom: site.zoom, rules: rules });
    }
  }
  return visible;
}

export function siteUsage(site: SiteData): string {
  const items: string[] = [];
  if (site.bytes > 0) {
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB'];
    let value = site.bytes;
    let unit = 0;
    while (value >= 1024 && unit < sizes.length - 1) { unit++; value /= 1024; }
    items.push(value.toFixed(unit === 0 ? 0 : 1) + ' ' + sizes[unit]);
  }
  if (site.cookies > 0) { items.push(site.cookies + ' 个 Cookie'); }
  if (site.zoom) { items.push('缩放 ' + site.zoom + '%'); }
  if (site.rules.length) { items.push(site.rules.length + ' 项例外情况'); }
  return items.join(' · ');
}

export function filterSites(sites: SiteData[], search: string, sortByStorage: boolean): SiteData[] {
  const term = search.trim().toLowerCase();
  const matches = sites.filter((site:SiteData) => site.host.includes(term));
  if (sortByStorage) {
    matches.sort((a:SiteData,b:SiteData) => b.bytes - a.bytes || b.cookies - a.cookies || a.host.localeCompare(b.host));
  }
  return matches;
}

export const promptNames: string[] = ['展开所有请求', '收起不需要的请求（推荐）', '收起所有请求'];

// Android 158 ContentSettingsResources and browser_ui_strings_zh-CN.
export interface SiteOptions {
  allow: string;
  block: string;
  detail?: string;
}

export const siteDescriptions = new Map<string, SiteOptions>([
  ['location', {allow:'网站可以请求获取您的位置信息', block:'不允许网站查看您的位置信息',
    detail:'网站通常会使用您的位置信息以实现相关功能或提供相关信息（例如本地新闻或附近的商店）'}],
  ['camera', {allow:'网站可以请求使用摄像头', block:'不允许网站使用您的摄像头',
    detail:'网站通常会使用您的摄像头以实现通信功能（例如视频聊天）'}],
  ['microphone', {allow:'网站可以请求使用麦克风', block:'不允许网站使用您的麦克风',
    detail:'网站通常会使用您的麦克风以实现通信功能（例如视频聊天）'}],
  ['notifications', {allow:'网站可以询问能否向您发送通知', block:'不允许网站发送通知',
    detail:'网站通常会发送通知，告知您重大新闻或聊天消息。'}],
  ['storageAccess', {allow:'网站可以请求使用其保存的与您相关的信息', block:'禁止网站向您请求使用其保存的与您相关的信息',
    detail:'您访问的网站可能会嵌入来自其他网站的内容，例如图片、广告和文字。这些其他网站可能会向您请求权限，以便在您浏览相关网站时使用之前保存的与您相关的信息。'}],
  ['sensors', {allow:'网站可以使用移动传感器', block:'不允许网站使用移动传感器',
    detail:'网站通常会使用您设备的移动传感器以实现某些功能（例如虚拟现实或健身跟踪）'}],
  ['nfc', {allow:'网站可以请求使用 NFC 设备', block:'不允许网站使用 NFC 设备',
    detail:'网站通常会通过近距离无线通信 (NFC) 与附近的标签或设备互动，例如扫描徽章或感应式付款'}],
  ['usb', {allow:'网站可以请求连接到 USB 设备', block:'不允许网站连接到 USB 设备',
    detail:'网站通常会连接到 USB 设备以实现某些功能（例如打印文档或保存到存储设备）'}],
  ['serial', {allow:'网站可以请求连接到串行端口', block:'不允许网站连接到串行端口',
    detail:'网站通常会连接到串行端口以实现数据传输功能（例如设置您的网络）'}],
  ['hid', {allow:'网站可以请求连接到 HID 设备', block:'不允许网站连接到 HID 设备',
    detail:'网站通常会连接到 HID 设备以实现某些需要使用非标准键盘、游戏控制器和其他设备的功能'}],
  ['files', {allow:'网站可以请求修改您设备上的文件和文件夹', block:'不允许网站修改您设备上的文件或文件夹',
    detail:'网站通常会访问您设备上的文件和文件夹以实现某些功能（例如自动保存您的工作成果）'}],
  ['clipboard', {allow:'网站可以请求查看您剪贴板中的文字和图片', block:'不允许网站查看您剪贴板中的文字或图片',
    detail:'网站通常会读取您的剪贴板内容以实现某些功能，例如保留您所复制文字的格式'}],
  ['bluetooth', {allow:'网站可以请求使用蓝牙设备', block:'禁止网站连接到设备'}],
  ['scanning', {allow:'在网站想发现附近的蓝牙设备时询问您', block:'不允许网站扫描附近的蓝牙设备'}],
  ['vr', {allow:'网站可以请求使用虚拟现实设备和数据', block:'不允许网站使用虚拟现实设备或数据',
    detail:'网站通常会使用您的虚拟现实设备和数据以让您进入 VR 会话'}],
  ['ar', {allow:'网站可以请求为您的周边环境创建 3D 地图或跟踪摄像头位置', block:'不允许网站为您的周边环境创建 3D 地图或跟踪摄像头位置',
    detail:'网站通常会跟踪您的摄像头位置以实现 AR 功能（例如游戏或方向提醒）'}],
  ['hands', {allow:'网站可以请求跟踪您的手部动作', block:'不允许网站跟踪您的双手'}],
  ['motion', {allow:'网站可以询问能否了解您何时在主动使用自己的设备', block:'不允许网站了解您何时在主动使用自己的设备',
    detail:'网站通常会检测您何时在主动使用自己的设备，以便在聊天应用上设置您是否空闲'}],
  ['windows', {allow:'网站可以询问能否管理您的所有显示屏上的窗口', block:'不允许网站管理所有显示屏上的窗口',
    detail:'网站可以使用此功能管理所有显示屏上的窗口'}],
  ['autoPip', {allow:'网站可以自动进入画中画模式', block:'不允许网站自动进入画中画模式',
    detail:'网站可以自动进入画中画模式。这样，您就可以继续观看视频，同时腾出屏幕空间来处理其他任务。'}],
  ['localNetwork', {allow:'网站可以请求访问本地网络中的其他设备', block:'不允许网站访问本地网络中的其他设备',
    detail:'网站可以使用此功能访问本地网络中的其他设备'}],
  ['loopback', {allow:'网站可以请求访问此设备上的其他应用和服务', block:'不允许网站访问此设备上的其他应用和服务',
    detail:'网站可以使用此功能访问此设备上的其他应用和服务'}],
  ['midi', {allow:'网站可以请求使用 MIDI 设备', block:'不允许网站使用 MIDI 设备'}],
  ['javascript', {allow:'网站可以使用 JavaScript', block:'不允许网站使用 JavaScript',
    detail:'网站通常使用 JavaScript 显示互动功能，例如视频游戏或网络表单'}],
  ['images', {allow:'网站可以显示图片', block:'不允许网站显示图片'}],
  ['popups', {allow:'网站可以发送弹出式窗口并使用重定向', block:'不允许网站显示弹出式窗口和使用重定向',
    detail:'网站可能会发送弹出式窗口以展示广告，或者使用重定向将您引导至您可能不想访问的网站'}],
  ['sound', {allow:'网站可以播放声音', block:'不允许网站播放声音',
    detail:'网站可能会播放声音来为音乐、视频和其他媒体提供音频'}],
  ['intrusive', {allow:'您访问的任何网站都可向您展示任何广告', block:'在已知会展示侵扰性或误导性广告的网站上屏蔽广告',
    detail:'网站通常会显示广告，以便能够免费提供内容或服务。但据我们所知，有些网站会展示侵扰性或误导性广告。'}],
  ['protectedMedia', {allow:'网站可以播放受保护内容', block:'不允许网站播放受保护内容',
    detail:'网站可能需要使用一项内容保护服务，才能播放受版权保护的内容。'}],
  ['identity', {allow:'网站可以显示来自身份服务的登录提示', block:'屏蔽来自身份服务的登录提示',
    detail:'允许使用您在身份服务中注册的账号登录网站'}],
  ['antiAbuse', {allow:'您访问的网站可以验证您是真人而非机器人', block:''}],
  ['siteData', {allow:'网站可将数据保存在您的设备上', block:'不允许网站将数据保存在设备上（不推荐）',
    detail:'您访问的网站可以保存与您正在进行的浏览活动有关的信息，以便网站能按预期运行，例如，以便保持您在网站上的登录状态或者保存您的购物车内的商品。网站通常会将这类信息暂时保存在您的设备上。'}],
  ['desktop', {allow:'请求获取桌面版视图', block:'请求使用移动视图',
    detail:'您可以查看桌面版网站'}],
  ['darkWeb', {allow:'强制使用深色模式', block:'保留网页原有配色',
    detail:'当 Chromium 使用深色主题时，会尝试将浅色网页转换为深色。部分网页的颜色可能显示异常。'}],
  ['backgroundSync', {allow:'最近关闭的网站可以完成数据收发操作', block:'不允许已关闭的网站完成数据收发操作',
    detail:'当您离开网站后，网站可保持同步以完成各项任务（例如上传照片或发送聊天消息）'}],
  ['automaticDownloads', {allow:'网站可以请求自动下载多个文件', block:'不允许网站自动下载多个文件',
    detail:'网站可能会自动将相关文件一起下载，从而为您节省时间'}],
  ['optimizer', {allow:'使用 Chromium 的 V8 引擎加速网站，但 Chromium 的防攻击能力会略微降低', block:'不使用 Chromium 的 V8 引擎加速网站，但 Chromium 的防攻击能力会略微增强',
    detail:'V8 是 Chromium 的 JavaScript 和 WebAssembly 引擎，用于提升网站性能'}]
]);

export function siteChoice(key: string, allow: boolean): string {
  const labels = siteDescriptions.get(key);
  return (allow ? labels?.allow : labels?.block) || (allow ? '允许' : '屏蔽');
}

export function ruleValueLabel(rule: SiteRule): string {
  if (rule.category === 'darkWeb') { return siteChoice(rule.category, rule.allowed); }
  if (rule.category === 'desktop') { return rule.allowed ? '桌面版视图' : '移动版视图'; }
  if (rule.value === 3) { return '先询问'; }
  if (rule.value === 4) { return '退出时清除'; }
  if (rule.allowed && rule.precise !== undefined) { return rule.precise ? '允许 • 精确位置' : '允许 • 大致位置'; }
  return rule.allowed ? '允许' : '已屏蔽';
}

// The normal renderer uses HostContentSettingsMap. ArkWeb reads the same
// ordered desktop patterns without sending private URLs to the normal profile.
export function desktopForHost(pref: SiteSetting | undefined, host: string, width: number): boolean {
  if (!pref || !host) { return false; }
  const name = host.toLowerCase().replace(/\.$/, '');
  const match = pref.patterns?.find((pattern: DesktopPattern) =>
    name === pattern.host || (pattern.domain && name.endsWith('.' + pattern.host)));
  if (match) { return match.enabled; }
  return pref.enabled && !(pref.narrow && width > 0 && width < 600);
}
