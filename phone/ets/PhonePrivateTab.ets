import { webview } from '@kit.ArkWeb';
import deviceInfo from '@ohos.deviceInfo';
import { PHONE_COMPAT_HOSTS, phoneRelease, PrivateUserAgents } from 'web_engine/src/main/ets/utils/PhoneUserAgent';

export const PRIVATE_START = 'about:blank#newtab';

// The Web component and controller live until this individual tab closes.
export class PhonePrivateTab {
  readonly controller: webview.WebviewController = new webview.WebviewController();
  readonly id: number;
  url: string = PRIVATE_START;
  title: string = '新的无痕式标签页';
  group?: string;
  groupName?: string;
  groupColor?: number;
  attached: boolean = false;
  controlsLocked: boolean = true;
  controlsError: boolean = false;
  pending: string = '';
  nativeUrl: string = '';
  progress: number = -1;
  desktop: boolean = false;
  private lastGetUrl: string = '';
  desktopForUrl: (address:string) => boolean = () => false;

  private prepareNavigation(address:string): void {
    const desktop = this.desktopForUrl(address);
    if (desktop !== this.desktop) { this.configureUserAgent(desktop); }
  }

  nativeEntry(): string {
    if (this.nativeUrl === 'chrome://history/') { return 'about:blank#phone-history'; }
    return this.nativeUrl === 'chrome://bookmarks/' ? 'about:blank#phone-bookmarks' : 'about:blank#phone-downloads';
  }

  showNativePage(): void {
    this.url = this.nativeUrl;
    this.title = this.nativeUrl === 'chrome://history/' ? '历史记录' :
      this.nativeUrl === 'chrome://bookmarks/' ? '书签' : '下载内容';
    this.progress = -1;
  }

  loadUrl(url: string): void {
    this.prepareNavigation(url);
    this.lastGetUrl = url;
    this.controller.loadUrl(url);
  }

  observeNavigation(request: WebResourceRequest): void {
    if (request.isMainFrame() && !request.isRedirect()) {
      this.prepareNavigation(request.getRequestUrl());
      this.lastGetUrl = request.getRequestMethod() === 'GET' ? request.getRequestUrl() : '';
    }
  }

  requestDesktopSite(desktop: boolean): void {
    const original = this.controller.getOriginalUrl();
    const repeatGet = /^https?:\/\//i.test(original) && original === this.lastGetUrl && original !== this.url;
    this.configureUserAgent(desktop);
    if (repeatGet) {
      this.loadUrl(original);
    } else {
      this.controller.refresh();
    }
  }

  private static agents?: PrivateUserAgents;

  // ArkWeb gives per-controller overrides priority over host rules. Register
  // the mobile defaults before creating a Web and reserve that override for
  // an explicitly requested desktop tab.
  static initializeUserAgents(): void {
    const agents = new PrivateUserAgents(webview.WebviewController.getDefaultUserAgent(),
      phoneRelease(deviceInfo.majorVersion, deviceInfo.seniorVersion));
    PhonePrivateTab.agents = agents;
    webview.WebviewController.setAppCustomUserAgent(agents.mobile);
    webview.WebviewController.setUserAgentForHosts(agents.compatible, PHONE_COMPAT_HOSTS);
  }

  private registerMetadata(agents: PrivateUserAgents, agent: string, desktop: boolean): void {
    const meta = this.controller.getUserAgentMetadata(webview.WebviewController.getDefaultUserAgent());
    if (agents.version && !meta.getBrandVersionList().length) {
      const chromium = new webview.UserAgentBrandVersion();
      chromium.setBrand('Chromium');
      chromium.setMajorVersion(agents.version.split('.')[0]);
      chromium.setFullVersion(agents.version);
      meta.setBrandVersionList([chromium]);
      meta.setFullVersion(agents.version);
    }
    meta.setPlatform(desktop ? 'Linux' : 'OpenHarmony');
    meta.setMobile(!desktop);
    meta.setFormFactors([desktop ? webview.UserAgentFormFactor.DESKTOP : webview.UserAgentFormFactor.MOBILE]);
    meta.setPlatformVersion(desktop ? '' : agents.release);
    meta.setModel('');
    meta.setArchitecture(desktop ? 'arm' : '');
    meta.setBitness(desktop ? '64' : '');
    this.controller.setUserAgentMetadata(agent, meta);
  }

  configureUserAgent(desktop: boolean): void {
    const agents = PhonePrivateTab.agents;
    if (!agents) { return; }
    if (typeof this.controller.setUserAgentMetadata === 'function') {
      this.registerMetadata(agents, agents.mobile, false);
      this.registerMetadata(agents, agents.compatible, false);
      this.registerMetadata(agents, agents.desktop, true);
    }
    if (desktop || this.desktop) {
      this.controller.setCustomUserAgent(desktop ? agents.desktop : '');
    }
    this.desktop = desktop;
  }

  constructor(id: number) {
    this.id = id;
  }
}

export function privateDestination(text: string, template: string): string {
  const input = text.trim();
  if (!input) { return ''; }
  if (/^https?:\/\//i.test(input)) { return input; }
  if (/^(localhost|(?:[\w-]+\.)+[\w-]+|\[[\da-f:]+\])(?::\d+)?(?:[/?#][^\s]*)?$/i.test(input)) {
    return 'https://' + input;
  }
  return privateSearchDestination(input, template);
}

export function privateSearchDestination(input: string, template: string): string {
  if (!/^https?:\/\//i.test(template) || !template.includes('chromiumprivatesearchterms')) { return ''; }
  return template.split('chromiumprivatesearchterms').join(encodeURIComponent(input));
}
