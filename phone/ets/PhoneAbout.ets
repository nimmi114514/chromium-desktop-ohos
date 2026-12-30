import { curves } from '@kit.ArkUI';
import { http } from '@kit.NetworkKit';
import { PhoneMotionFrame } from './PhoneMotion';
import { AboutPreference } from './PhonePreference';
import { PhoneColors } from './PhoneThemeColors';

const repository = 'nimmi114514/chromium-desktop-ohos';
export const projectUrl = 'https://github.com/' + repository;
const latestApi = 'https://api.github.com/repos/' + repository + '/releases/latest';

interface ReleaseAsset {
  name: string;
  state: string;
}

interface Release {
  tag_name: string;
  draft: boolean;
  prerelease: boolean;
  assets: ReleaseAsset[];
}

// Compare numeric components, never the version of the Chromium engine.
// An unreleased local build may already be ahead of the latest public tag.
function availableVersion(installed: string, body: string): string {
  const release = JSON.parse(body) as Release;
  const version = /^(0|[1-9]\d{0,8})\.(0|[1-9]\d{0,8})\.(0|[1-9]\d{0,8})$/;
  const current = installed.replace(/_dev$/, '');
  if (!release || release.draft !== false || release.prerelease !== false ||
      typeof release.tag_name !== 'string' || !version.test(current)) {
    throw new Error('Invalid release');
  }
  const latest = release.tag_name.replace(/^v/, '');
  if (!version.test(latest)) { throw new Error('Invalid release version'); }
  const local = current.split('.');
  const remote = latest.split('.');
  for (let i = 0; i < local.length; i++) {
    const diff = Number(remote[i]) - Number(local[i]);
    if (diff < 0) { return ''; }
    if (diff > 0) {
      if (!Array.isArray(release.assets) || !release.assets.some((asset: ReleaseAsset) =>
        asset.name === 'Chromium_phone_unsigned.hap' && asset.state === 'uploaded')) {
        throw new Error('Phone package unavailable');
      }
      return latest;
    }
  }
  return '';
}

// Chromium ui/webui/resources/images/throbber_small.svg, adapted for ArkUI.
// Copyright The Chromium Authors. BSD-style license, see phone/CHROMIUM_LICENSE.
@Component
struct UpdateThrobber {
  private canvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private easing = curves.cubicBezierCurve(0.4, 0, 0.2, 1);
  private frame?: PhoneMotionFrame;

  private spin(): void {
    const start = Date.now();
    const ui = this.getUIContext();
    const frame = new PhoneMotionFrame(() => {
      if (this.frame !== frame) { return; }
      const elapsed = Math.max(0, Date.now() - start);
      const cycle = Math.floor(elapsed / 1333);
      const phase = elapsed % 1333 / 1333;
      const angle = 2 * Math.PI * (elapsed / 1568.63 - (cycle + 1) / 4);
      const arc = 1.5 * Math.PI;
      const from = phase < 0.5 ? 0 : this.easing.interpolate(2 * phase - 1);
      const to = phase < 0.5 ? this.easing.interpolate(2 * phase) : 1;
      this.canvas.clearRect(0, 0, 20, 20);
      this.canvas.strokeStyle = '#4285F4';
      this.canvas.lineCap = 'round';
      this.canvas.lineWidth = 2.8;
      this.canvas.beginPath();
      this.canvas.arc(10, 10, 8.5, angle + from * (arc - 0.07), angle + 0.02 + to * (arc - 0.02));
      this.canvas.stroke();
      ui.postFrameCallback(frame);
    });
    this.frame = frame;
    ui.postFrameCallback(frame);
  }

  aboutToDisappear(): void { this.frame = undefined; }

  build() {
    Canvas(this.canvas).width(20).height(20).onReady(() => this.spin())
  }
}

@Component
export struct PhoneAppVersion {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop detail: string;
  link: (url: string) => void = () => {};
  @State private status: string = 'checking';
  @State private update: string = '';
  private request?: http.HttpRequest;

  aboutToAppear(): void { this.check(); }

  aboutToDisappear(): void {
    const pending = this.request;
    this.request = undefined;
    pending?.destroy();
  }

  private async check(): Promise<void> {
    if (this.request) { return; }
    this.status = 'checking';
    this.update = '';
    let request: http.HttpRequest | undefined = undefined;
    try {
      request = http.createHttp();
      this.request = request;
      const response = await request.request(latestApi, {
        header: { 'Accept': 'application/vnd.github+json', 'User-Agent': 'Chromium-OHOS' },
        expectDataType: http.HttpDataType.STRING, usingCache: false, maxRedirects: 0,
        connectTimeout: 5000, readTimeout: 8000, maxLimit: 512 * 1024
      });
      if (this.request !== request) { return; }
      if (response.responseCode !== 200 || typeof response.result !== 'string') {
        throw new Error('Release unavailable');
      }
      this.update = availableVersion(this.detail, response.result);
      this.status = this.update ? 'available' : 'current';
    } catch (_) {
      if (this.request === request) { this.status = 'failed'; }
    } finally {
      if (this.request === request) {
        this.request = undefined;
        request?.destroy();
      }
    }
  }

  private message(): string {
    if (this.status === 'available') { return '有新版本 ' + this.update + '，点击查看'; }
    if (this.status === 'current') { return 'Chromium 已是最新版本'; }
    if (this.status === 'failed') { return '无法检查更新，点击重试'; }
    return '正在检查是否有更新…';
  }

  private tap(): void {
    if (this.status === 'available') { this.link(projectUrl + '/releases/latest'); }
    else if (this.status !== 'checking') { this.check(); }
  }

  build() {
    AboutPreference({ label: this.label, detail: this.detail, status: this.message(), open: () => this.tap() }) {
      Stack() {
        if (this.status === 'checking') {
          UpdateThrobber()
        } else {
          Image(this.status === 'current' ? $r('app.media.phone_update_current') :
            this.status === 'available' ? $r('app.media.phone_download') : $r('app.media.phone_refresh'))
            .width(24).height(24).fillColor(this.colors.accent)
        }
      }.width(24).height(24).margin({right: 16}).accessibilityLevel('no')
    }
  }
}

@Component
export struct AboutLink {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  open: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row({ space: 16 }) {
        Text(this.label).fontSize(16).fontColor(this.colors.ink).layoutWeight(1)
        Image($r('app.media.phone_image_preview_open')).width(20).height(20)
          .fillColor(this.colors.subtle).accessibilityLevel('no')
      }.width('100%')
    }.width('100%').constraintSize({ minHeight: 56 })
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .borderRadius(4).backgroundColor(this.colors.module)
      .onClick(() => this.open())
  }
}
