// ChromeActivity.getTabletMode / DisplayUtil.getCurrentSmallestScreenWidth.
// Use the display, never the IME-resized page or the current split-screen pane.
export function tabletDisplay(widthPx: number, heightPx: number, density: number): boolean {
  return density > 0 && Math.round(Math.min(widthPx, heightPx) / density) >= 600;
}

// HeightTransitionHandler and the sw600dp toolbar resources in Chromium 158.
export const STRIP_HEIGHT: number = 40;
export function showStrip(tablet: boolean, width: number): boolean {
  return tablet && width >= 412;
}

export interface TabletToolbar {
  back: boolean;
  shortcut: boolean;
  account: boolean;
  reload: boolean;
  forward: boolean;
  home: boolean;
  bookmark: boolean;
}

// ToolbarUtils.RANKED_TOOLBAR_COMPONENTS. Reserve both edges, the menu,
// tab switcher and minimum location bar before assigning optional buttons.
export function tabletToolbar(width: number, homeEnabled: boolean, shortcutEnabled: boolean,
  incognito: boolean, showBookmark: boolean): TabletToolbar {
  let room = width - 2 * 4 - 2 * 48 - 200;
  const take = (): boolean => {
    if (room < 48) { return false; }
    room -= 48;
    return true;
  };
  const back = take();
  const shortcut = shortcutEnabled && take();
  const account = !incognito && take();
  const reload = take();
  const forward = take();
  const home = homeEnabled && take();
  const bookmark = showBookmark && take();
  return {back, shortcut, account, reload, forward, home, bookmark};
}

export interface TabletLocation {
  origin: string;
  rest: string;
}

// A bare hostname or an explicit http(s) URL opens as a URL; other text searches.
export function addressDestination(text: string): string {
  const input = text.trim();
  if (!input) { return ''; }
  if (/^https?:\/\//i.test(input)) { return input; }
  if (/^(localhost|(?:[\w-]+\.)+[\w-]+|\[[\da-f:]+\])(?::\d+)?(?:[/?#][^\s]*)?$/i.test(input)) {
    return 'https://' + input;
  }
  return '';
}

// Compare site icons by their normalized authority, not by path or query.
export function siteHost(value: string): string {
  const match = /^https?:\/\/([^/?#]+)/i.exec(value.trim());
  if (!match) { return ''; }
  const authority = match[1].slice(match[1].lastIndexOf('@') + 1);
  return authority.replace(/^www\.(?=[^.]+\.)/i, '').toLowerCase();
}

// Only shorten the display string. Editing, sharing and bookmarking use the
// original URL, including the scheme, query and fragment.
export function tabletLocation(value: string): TabletLocation {
  const parts = /^(https?:\/\/)([^/?#]+)(.*)$/i.exec(value);
  if (!parts) {
    return {origin: internalAddressLabel(value), rest: ''};
  }
  const authority = parts[2].slice(parts[2].lastIndexOf('@') + 1);
  const origin = authority.replace(/^www\.(?=[^.]+\.)/i, '');
  return {origin, rest: parts[3] === '/' ? '' : parts[3]};
}

// TabListMediator.getSpanCount uses window width even on landscape phones.
export function tabColumns(tablet: boolean, width: number): string {
  if (width < 600) { return '1fr 1fr'; }
  return tablet && width >= 800 ? '1fr 1fr 1fr 1fr' : '1fr 1fr 1fr';
}

export interface TabBounds {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface TabPageBounds extends TabBounds {
  bottomControls: number;
}

// The selected page can dock its toolbar on the opposite edge from the
// current page (notably when switching between a web page and the NTP).
export function tabPageBounds(host: TabBounds, barY: number, barHeight: number,
  bottomInset: number, currentBottom: boolean, targetBottom: boolean): TabPageBounds | undefined {
  const end = host.y + host.height;
  const top = targetBottom ? host.y : (currentBottom ? host.y : barY) + barHeight;
  const bottom = targetBottom ? (currentBottom ? barY : end - bottomInset - barHeight) : end;
  if (host.width <= 0 || barHeight <= 0 || bottom <= top || bottom > end) { return undefined; }
  return { x: host.x, y: top, width: host.width, height: bottom - top, bottomControls: end - bottom };
}

// The grid can lay out an off-screen row before scrollToIndex takes effect.
// In a short window the thumbnail may itself be taller than the viewport.
export function tabTargetVisible(top: number, height: number, gridTop: number, gridHeight: number): boolean {
  const visible = Math.min(top + height, gridTop + gridHeight) - Math.max(top, gridTop);
  return height > 0 && gridHeight > 0 && visible > 0 && visible >= Math.min(height, gridHeight) - 1;
}

export function sameTabBounds(a?: TabBounds, b?: TabBounds): boolean {
  return !!a && !!b && a.x === b.x && a.y === b.y && a.width === b.width && a.height === b.height;
}

// StripLayoutUtils counts the two overlapping curved ends in the tab width.
// The pitch is the non-overlapping part, i.e. 80..237 vp.
const OVERLAP: number = 28;
export function stripTabWidth(available: number, count: number): number {
  return Math.min(265 - OVERLAP, Math.max(108 - OVERLAP, available / Math.max(1, count)));
}

export function showTabClose(width: number, selected: boolean): boolean {
  return selected || width + OVERLAP >= 156;
}

// Android StripLayoutUtils switches sides after 53% overlap. Retain the
// previous index inside the small dead band so a stationary finger can't jitter.
export function stripDropIndex(from: number, current: number, count: number, pitch: number, dx: number): number {
  if (pitch <= 0 || from < 0 || from >= count || !Number.isFinite(dx)) { return from; }
  const position = from + dx / pitch;
  const target = Math.max(Math.ceil(position - 0.53), Math.min(current, Math.floor(position + 0.53)));
  return Math.max(0, Math.min(count - 1, target));
}

// ReorderDelegate ramps from zero to 1000 dp/s at the outer edge.
export function stripEdgeVelocity(x: number, width: number): number {
  const edge = Math.min(87.4, width / 2);
  if (edge <= 18.4) { return 0; }
  const distance = Math.min(x, width - x);
  return Math.sign(x - width / 2) * 1000 * Math.min(1, Math.max(0, (edge - distance) / (edge - 18.4)));
}

// StripLayoutHelper animates the *effective* width. The two overlapping
// shoulders still occupy their normal area at either end of the strip.
export interface StripSlot {
  id: number;
  width: number;
}

export interface StripMotion {
  start: StripSlot[];
  end: StripSlot[];
}

export function stripMotion(previous: StripSlot[], next: StripSlot[]): StripMotion {
  const widths = new Map<number, number>();
  const targets = new Map<number, number>();
  previous.forEach((slot: StripSlot) => { widths.set(slot.id, slot.width); });
  next.forEach((slot: StripSlot) => { targets.set(slot.id, slot.width); });
  // Keep a closing tab before its next surviving neighbour until the space
  // has collapsed. An undo can reuse its id even during the exit animation.
  const left = new Map<number, number[]>();
  let removed: number[] = [];
  for (const slot of previous) {
    if (!targets.has(slot.id)) { removed.push(slot.id); }
    else if (removed.length) { left.set(slot.id, removed); removed = []; }
  }
  const start: StripSlot[] = [];
  const end: StripSlot[] = [];
  const append = (id: number): void => {
    start.push({ id, width: widths.get(id) ?? 0 });
    end.push({ id, width: targets.get(id) ?? 0 });
  };
  for (const slot of next) {
    left.get(slot.id)?.forEach(append);
    append(slot.id);
  }
  removed.forEach(append);
  return {start, end};
}

// Match ScrollAlign.AUTO while keeping the curved ends of the tab visible.
export function stripScrollTarget(offset: number, space: number, pitch: number, index: number, count: number): number {
  const max = Math.max(0, count * pitch - space);
  const left = index * pitch;
  return Math.max(0, Math.min(max, left, Math.max(offset, left + pitch - space)));
}

// MultiColumnSettings and UiConfig use the available window width, even if the
// screen configuration itself falls in the phone bucket.
export function splitSettings(width: number): boolean {
  return width >= 840;
}

export const SETTINGS_HEADER_WIDTH: number = 360;
export const WIDE_CONTENT_WIDTH: number = 600;

// SelectableListLayout and DateOrderedListView use 16 dp minimum side
// padding. RecentTabsExpandableListView has its own 550 dp content limit.
export function nativePageInset(width: number, recent: boolean): number {
  if (recent) { return Math.max(0, (width - 550) / 2); }
  return width < WIDE_CONTENT_WIDTH ? 0 : Math.max(16, (width - WIDE_CONTENT_WIDTH) / 2);
}

export function internalAddressLabel(value: string): string {
  return /^chrome:\/\/[^/?#]+\/$/i.test(value) ? value.slice(0, -1) : value;
}

// Used only for the active tab's display URL. Typed destinations still go
// through the native WebUI policy and the browser's normal navigation path.
export function omniboxPage(value: string, incognito: boolean): boolean {
  if (/^https?:\/\//i.test(value)) { return true; }
  return !incognito && /^chrome:\/\/[a-z0-9-]+(?:\/|$)/i.test(value) &&
    !/^chrome:\/\/(?:newtab|new-tab-page|new-tab-page-third-party)(?:\/|$)/i.test(value);
}

// MostVisitedTilesProcessor and DynamicSpacingRecyclerViewItemDecoration.
// In portrait leave half of the next 80 dp tile visible after the 20 dp inset.
export function omniboxTileGap(width: number, largeScreen: boolean, landscape: boolean): number {
  const minimum = largeScreen ? 8 : 6;
  const room = width - 20 - 40;
  const count = Math.floor(room / (80 + minimum));
  return landscape || count < 1 ? minimum : (room / count) - 80;
}

// Only rewrite destinations implemented by ArkUI. Keep other omnibox input
// intact for Chromium, including mixed-case paths and flag fragments.
export function nativeAddress(input: string): string {
  // Android's NativePage accepts chrome-native URLs. Resolve them only in
  // the shell, without registering a privileged scheme for website links.
  const parts = /^(?:chrome-native:\/\/|(?:chrome|about):\/{0,2})([a-z-]+)([/?#].*)?$/i.exec(input);
  if (!parts) { return ''; }
  const host = parts[1].toLowerCase();
  if (/^chrome-native:/i.test(input) &&
      !/^(newtab|history|bookmarks|downloads|recent-tabs|settings)$/.test(host)) { return ''; }
  switch (host) {
    case 'new-tab-page':
    case 'new-tab-page-third-party':
    case 'newtab': return 'about:blank#newtab';
    case 'password-manager': return 'chrome://settings/passwords';
    case 'help': return 'chrome://settings/help';
    case 'settings': return 'chrome://settings' + (parts[2] || '/');
    case 'history':
    case 'bookmarks':
    case 'downloads':
    case 'recent-tabs': return 'chrome://' + host + '/';
    default: return '';
  }
}

export function settingsAddressPage(url: string): string {
  const path = url.split(/[?#]/)[0].toLowerCase().replace(/\/$/, '').slice('chrome://settings'.length);
  switch (path) {
    case '': return '';
    case '/people':
    case '/syncsetup':
    case '/syncsetup/advanced': return '账号';
    case '/googleservices': return 'Google 服务';
    case '/search':
    case '/searchengines': return '搜索引擎';
    case '/appearance': return '外观';
    case '/accessibility': return '无障碍';
    case '/privacy': return '隐私与安全';
    case '/privacyguide': return '隐私指南';
    case '/security': return '安全浏览';
    case '/safetycheck':
    case '/safetyhub': return '安全检查';
    case '/cookies':
    case '/trackingprotection': return '第三方 Cookie';
    case '/content': return '网站设置';
    case '/content/storage': return '已存储的数据';
    case '/content/nfc': return 'site/nfc';
    case '/content/midi': return 'site/midi';
    case '/content/bluetoothscanning': return 'site/scanning';
    case '/content/handtracking': return 'site/hands';
    case '/content/autodarkwebcontent': return 'site/darkWeb';
    case '/content/all': return '所有网站';
    case '/content/cookies': return '第三方 Cookie';
    case '/content/sitedata': return 'site/siteData';
    case '/content/zoomlevels': return '缩放';
    case '/content/requestdesktopsite': return 'site/desktop';
    case '/content/desktopsite': return 'site/desktop';
    case '/content/javascript': return 'site/javascript';
    case '/content/javascriptoptimizer': return 'site/optimizer';
    case '/content/images': return 'site/images';
    case '/content/popups': return 'site/popups';
    case '/content/sound': return 'site/sound';
    case '/content/location': return 'site/location';
    case '/content/microphone': return 'site/microphone';
    case '/content/camera': return 'site/camera';
    case '/content/notifications': return 'site/notifications';
    case '/content/sensors': return 'site/sensors';
    case '/content/clipboard': return 'site/clipboard';
    case '/content/ads': return 'site/intrusive';
    case '/content/automaticdownloads': return 'site/automaticDownloads';
    case '/content/backgroundsync': return 'site/backgroundSync';
    case '/content/storageaccess': return 'site/storageAccess';
    case '/content/usbdevices': return 'site/usb';
    case '/content/serialports': return 'site/serial';
    case '/content/hiddevices': return 'site/hid';
    case '/content/bluetoothdevices': return 'site/bluetooth';
    case '/content/fileediting': return 'site/files';
    case '/content/protectedcontent': return 'site/protectedMedia';
    case '/content/federatedidentityapi': return 'site/identity';
    case '/content/antiabuse': return 'site/antiAbuse';
    case '/content/windowmanagement': return 'site/windows';
    case '/content/localnetwork': return 'site/localNetwork';
    case '/content/loopbacknetwork': return 'site/loopback';
    case '/content/vr': return 'site/vr';
    case '/content/ar': return 'site/ar';
    case '/content/idledetection': return 'site/motion';
    case '/content/ondevicesitedata': return 'site/siteData';
    case '/content/autopictureinpicture': return 'site/autoPip';
    case '/clearbrowserdata': return '删除浏览数据';
    case '/languages': return '语言';
    case '/downloads': return '下载内容';
    case '/autofill': return '自动填充和密码';
    case '/passwords': return 'Google 密码管理工具';
    case '/payments': return '支付方式';
    case '/addresses': return '联系信息';
    case '/help': return '关于 Chromium';
    default: return 'unsupported';
  }
}

// Only native pages supported by the mobile UI may be mounted in a tab.
// SettingsActivity, quick delete, help and bookmark editing have their own hosts.
export function nativeTabScene(url: string, incognito: boolean): string {
  switch (url) {
    case 'chrome://history/': return incognito ? 'privateHistory' : 'history';
    case 'chrome://bookmarks/': return 'bookmarks';
    case 'chrome://downloads/': return 'downloads';
    case 'chrome://recent-tabs/': return incognito ? '' : '最近打开的标签页';
    default: return '';
  }
}

// FeedStreamViewResizerUtils.computePaddingWide. Keep the column at 840 vp as
// its gutters grow to 200 vp, then let it grow again up to 1200 vp.
export function homeSideInset(tablet: boolean, width: number, landscapeContentHeight: number): number {
  if (width >= WIDE_CONTENT_WIDTH && tablet) {
    return Math.max(72, Math.min((width - 840) / 2, 200), (width - 1200) / 2);
  }
  const regular = width >= WIDE_CONTENT_WIDTH ? Math.max(72, (width - WIDE_CONTENT_WIDTH) / 2) : 16;
  // In a landscape phone window the feed tries to fit a full 16:9 image.
  if (landscapeContentHeight <= 0) { return regular; }
  return Math.max(regular, (width - Math.max(240, landscapeContentHeight * 1.778)) / 2);
}

// Apply the Android search margins once to the window. All NTP modules,
// including the two Discover lanes together, share this centered width.
export function homeSearchWidth(tablet: boolean, width: number, sideInset: number): number {
  const column = width - 2 * sideInset;
  const wide = width >= WIDE_CONTENT_WIDTH;
  const search = tablet && wide ? width - 200 : column - (wide ? 32 : 0);
  return Math.max(0, Math.min(680, column, search));
}

export interface OmniboxBounds {
  left: number;
  width: number;
}

// LocationBarTablet.setMarginsForAvailableWidth. Center a roughly centered
// holder, otherwise expand equally on either side and clamp to the window.
export function omniboxBounds(tablet: boolean, width: number, left: number, anchor: number): OmniboxBounds {
  if (!tablet || width < WIDE_CONTENT_WIDTH) { return { left: 0, width: width }; }
  const target = Math.min(width, Math.max(504, anchor + 16));
  const center = anchor <= 0 || Math.abs(left - (width - anchor) / 2) <= 16 ?
    width / 2 : left + anchor / 2;
  return { left: Math.max(0, Math.min(width - target, center - target / 2)), width: target };
}

// MostVisitedTilesLayout uses a 64 dp tile, 16 dp gaps, and 20 dp minimum
// end margins. Overflow remains scrollable instead of compressing each tile.
export function homeTileEdge(width: number, count: number): number {
  return Math.max(20, (width - count * 64 - Math.max(0, count - 1) * 16) / 2);
}

export interface HomeTileLayout {
  width: number;
  inset: number;
  edge: number;
  gap: number;
  overflow: boolean;
}

// SuggestionsConfig.getTileStyle and MostVisitedTilesMediator. Portrait
// phones hint at a fifth tile. Android allows at most 4 dp of overlap.
// Reduce the hit boxes equally on both sides for a negative interval, so
// adjacent ArkUI targets never overlap and their centers stay unchanged.
export function homeTileLayout(tablet: boolean, landscape: boolean, windowWidth: number,
  windowHeight: number, column: number, count: number): HomeTileLayout {
  const tile = tablet || Math.min(windowWidth, windowHeight) <= 320 ? 64 : 80;
  const edge = tablet ? homeTileEdge(column, count) : landscape ? 16 : 12;
  const interval = tablet || landscape ? 16 : Math.max(-4, (column - edge - tile * 4.5) / 4);
  const overlap = Math.max(0, -interval);
  const extent = 2 * edge + count * tile + Math.max(0, count - 1) * interval;
  return { width: tile - overlap, inset: 4 - overlap / 2, edge: edge + overlap / 2,
    gap: Math.max(0, interval), overflow: extent > column + 0.5 };
}

// Android FeedSurfaceMediator uses the outer window width for the span count.
export function twoColumnFeed(tablet: boolean, width: number): boolean {
  return tablet && width >= 700;
}

// SearchBoxMediator and ToolbarTablet: fade during the first 40% of the
// transition, with 60 vp start / 4 vp end offsets on large screens.
export function homeHeaderAlpha(scrollY: number, searchTop: number, strip: number): number {
  const progress = (scrollY - searchTop + strip + 60) / 64;
  return Math.min(1, Math.max(0, 1 - 2.5 * progress));
}

// Match Android's floating_toolbar_vertical_margin in density-independent units.
export const SELECTION_MENU_GAP = 8;

export interface SelectionMenuPlacement {
  below: boolean;
  edge: number;
  center: number;
}

// The clipped Text anchors the centre of ArkUI's system menu. A bound popup
// uses the selection edge and adds its own spacing. All coordinates are vp.
export function selectionMenuPlacement(start: number, end: number, visibleTop: number, visibleBottom: number,
  height: number): SelectionMenuPlacement {
  const above = start - visibleTop;
  const below = above < height + SELECTION_MENU_GAP && visibleBottom - end > above;
  const edge = below ? end : start;
  const desired = edge + (below ? 1 : -1) * (SELECTION_MENU_GAP + height / 2);
  const half = Math.min(height, Math.max(0, visibleBottom - visibleTop)) / 2;
  const center = Math.max(visibleTop + half, Math.min(desired, visibleBottom - half));
  return {below, edge, center};
}
