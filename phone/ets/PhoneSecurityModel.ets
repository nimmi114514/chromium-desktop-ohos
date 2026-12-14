// Values sent by the phone bridge use Chromium's enums, not list indices.
export interface SiteSetting {
  key: string;
  enabled: boolean;
  editable: boolean;
  ask?: boolean;
}

export interface SiteRule {
  category: string;
  primary: string;
  secondary: string;
  editable: boolean;
  allowed: boolean;
}

export interface DnsProvider {
  name: string;
  server: string;
  policy: string;
}

export interface PrivacyState {
  blockThirdParty?: boolean;
  cookiesEditable?: boolean;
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

export const protectionNames: string[] = ['不保护（不建议）', '标准保护', '增强型保护'];
export const preloadNames: string[] = ['无预加载', '标准预加载', '扩展型预加载'];
export const privacyPages: string[] = ['隐私与安全', '隐私指南', '第三方 Cookie', '发送“Do Not Track”请求',
  '通用退出机制', '预加载网页', '标准预加载', '扩展型预加载', '安全浏览', '增强型保护', '标准保护',
  '在使用不安全的连接前询问', '使用安全 DNS', '安全检查', '密码检查', '已移除的权限'];
export const siteLabels = new Map<string, string>([
  ['location', '位置信息'], ['camera', '摄像头'], ['microphone', '麦克风'], ['notifications', '通知'],
  ['sensors', '动作传感器'], ['clipboard', '剪贴板'], ['motion', '您对设备的使用情况'],
  ['localNetwork', '本地网络访问权限'], ['loopback', '此设备上的应用和服务'], ['usb', 'USB 设备'],
  ['midi', 'MIDI 设备'], ['autoPip', '自动进入画中画模式'], ['javascript', 'JavaScript'],
  ['images', '图片'], ['popups', '弹出式窗口和重定向'], ['sound', '声音'], ['automaticDownloads', '自动下载'],
  ['intrusive', '侵扰性广告'], ['backgroundSync', '后台同步'], ['storageAccess', '嵌入的内容'],
  ['identity', '第三方登录'], ['antiAbuse', '防滥用功能']
]);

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

export function siteSummary(item: SiteSetting): string {
  if (item.key === 'intrusive') { return item.enabled ? '允许' : '在显示侵扰性或误导性广告的网站上屏蔽广告'; }
  return item.enabled ? (item.ask ? '先询问' : '允许') : '已屏蔽';
}

export interface SiteData {
  host: string;
  bytes: number;
  cookies: number;
  rules: SiteRule[];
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
