import { webview } from '@kit.ArkWeb';

export const PRIVATE_START = 'about:blank#newtab';

// The Web component and controller live until this individual tab closes.
export class PhonePrivateTab {
  readonly controller: webview.WebviewController = new webview.WebviewController();
  readonly id: number;
  url: string = PRIVATE_START;
  title: string = '新的无痕式标签页';
  group?: string;
  groupName?: string;
  attached: boolean = false;
  pending: string = '';
  nativeUrl: string = '';
  progress: number = -1;
  desktop: boolean = false;
  private lastGetUrl: string = '';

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
    this.lastGetUrl = url;
    this.controller.loadUrl(url);
  }

  observeNavigation(request: WebResourceRequest): void {
    if (request.isMainFrame() && !request.isRedirect()) {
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

  configureUserAgent(desktop: boolean): void {
    const original = webview.WebviewController.getDefaultUserAgent();
    const token = original.match(/Chrome\/([0-9.]+)/);
    if (!token) { return; }
    const platform = desktop ? 'X11; Linux x86_64' : 'Linux; Android 10; K';
    const version = token[1].split('.')[0] + '.0.0.0';
    const agent = 'Mozilla/5.0 (' + platform + ') AppleWebKit/537.36 (KHTML, like Gecko) Chrome/' +
      version + (desktop ? '' : ' Mobile') + ' Safari/537.36';
    if (typeof this.controller.setUserAgentMetadata === 'function') {
      const meta = this.controller.getUserAgentMetadata(original);
      if (!meta.getBrandVersionList().length) {
        const chromium = new webview.UserAgentBrandVersion();
        chromium.setBrand('Chromium');
        chromium.setMajorVersion(token[1].split('.')[0]);
        chromium.setFullVersion(token[1]);
        meta.setBrandVersionList([chromium]);
        meta.setFullVersion(token[1]);
      }
      meta.setPlatform(desktop ? 'Linux' : 'Android');
      meta.setMobile(!desktop);
      meta.setFormFactors([desktop ? webview.UserAgentFormFactor.DESKTOP : webview.UserAgentFormFactor.MOBILE]);
      meta.setPlatformVersion('');
      meta.setModel('');
      meta.setArchitecture(desktop ? 'x86' : '');
      meta.setBitness(desktop ? '64' : '');
      this.controller.setUserAgentMetadata(agent, meta);
    }
    this.controller.setCustomUserAgent(agent);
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
