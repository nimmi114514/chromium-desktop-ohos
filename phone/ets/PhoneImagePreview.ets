import { webview } from '@kit.ArkWeb';
import { url } from '@kit.ArkTS';
import { PhoneColors } from './PhoneThemeColors';

export const PHONE_IMAGE_PREVIEW_COMMAND = 'previewImage';
// IDC_CONTENT_CONTEXT_OPENIMAGENEWTAB from chrome/app/chrome_command_ids.h.
export const PHONE_IMAGE_OPEN_TAB_COMMAND = '50123';

const PHONE_IMAGE_COMMANDS: string[] = [
  '50120', '50121', '50122', '50123', '50124', '50125', '50126', '50127', '50128'
];
const PHONE_LINK_COMMANDS: string[] = [
  '50100', '50101', '50102', '50103', '50104', '50107', '50108', '50109', '50111', '50112', '50113',
  'shareLink', 'privateLink'
];

export interface PhoneImagePreviewInfo {
  url: string;
  title: string;
  host: string;
  secure: boolean;
}

function containsCommand(commands: string[], key: string): boolean {
  return commands.indexOf(key) >= 0;
}

function imageName(pathname: string, fallback: string): string {
  const parts = pathname.split('/').filter((part: string): boolean => part.length > 0);
  let name = parts.length ? parts[parts.length - 1] : '';
  try {
    name = decodeURIComponent(name);
  } catch (_) {
    // Keep the raw path segment if it contains a malformed escape.
  }
  const suffix = name.indexOf('@');
  if (suffix > 0) { name = name.slice(0, suffix); }
  return name || fallback;
}

// The current adapter only exposes the image source when no link target took
// precedence. Restrict preview/thumbnail to that unambiguous case.
export function phoneImageContext(keys: string[] | undefined, title?: string, body?: string): PhoneImagePreviewInfo | undefined {
  if (!keys || !keys.length) { return undefined; }
  let image = false;
  let link = false;
  for (const key of keys) {
    if (containsCommand(PHONE_IMAGE_COMMANDS, key)) { image = true; }
    if (containsCommand(PHONE_LINK_COMMANDS, key)) { link = true; }
  }
  if (!image || link) { return undefined; }
  const raw = (body || title || '').trim();
  if (!/^https?:\/\//i.test(raw)) { return undefined; }
  try {
    const parsed = new url.URL(raw);
    const host = parsed.hostname || parsed.host;
    if (!host) { return undefined; }
    const preferred = (title || '').trim();
    const label = preferred && !/^https?:\/\//i.test(preferred) ? preferred : imageName(parsed.pathname, host);
    return { url: parsed.href, title: label, host: host, secure: parsed.protocol === 'https:' };
  } catch (_) {
    return undefined;
  }
}

@Component
export struct PhoneImagePreview {
  @Consume('phoneColors') palette: PhoneColors;
  request: PhoneImagePreviewInfo = { url: '', title: '', host: '', secure: false };
  launch: () => void = () => {};
  dismiss: () => void = () => {};
  private controller: webview.WebviewController = new webview.WebviewController();
  @State private loading: boolean = true;
  @State private failed: boolean = false;

  build() {
    Column() {
      Row() {
        Row().width(36).height(4).borderRadius(2).backgroundColor(this.palette.outline)
      }.width('100%').height(18).justifyContent(FlexAlign.Center).backgroundColor(this.palette.module)
        .accessibilityLevel('no')
      Row({ space: 12 }) {
        Stack() {
          Image($r('app.media.phone_image_preview_globe')).width(24).height(24).fillColor(this.palette.ink)
            .accessibilityLevel('no')
        }.width(40).height(40).borderRadius(20).backgroundColor(this.palette.field)

        Column({ space: 2 }) {
          Text(this.request.title).width('100%').fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Row({ space: 4 }) {
            if (this.request.secure) {
              Image($r('app.media.phone_safety_lock')).width(12).height(12).fillColor(this.palette.subtle)
                .accessibilityLevel('no')
            }
            Text(this.request.host).fontSize(13).fontColor(this.palette.subtle).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          }.width('100%').alignItems(VerticalAlign.Center)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)

        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_image_preview_open')).width(24).height(24).fillColor(this.palette.ink)
            .accessibilityLevel('no')
        }.id('phoneImagePreviewOpen').accessibilityText('在 Chromium 的新标签页中打开图片')
          .width(44).height(44).backgroundColor(Color.Transparent).onClick(() => this.launch())

        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_close')).width(22).height(22).fillColor(this.palette.ink)
            .accessibilityLevel('no')
        }.id('phoneImagePreviewClose').accessibilityText('关闭图片预览')
          .width(44).height(44).backgroundColor(Color.Transparent).onClick(() => this.dismiss())
      }.width('100%').height(68).padding({ left: 16, right: 4 }).alignItems(VerticalAlign.Center)
        .backgroundColor(this.palette.module)

      Stack({ alignContent: Alignment.Center }) {
        Web({ src: this.request.url, controller: this.controller })
          .width('100%').height('100%')
          .backgroundColor(Color.Black)
          .javaScriptAccess(false).domStorageAccess(false).fileAccess(false)
          .zoomAccess(true)
          .onPageBegin(() => { this.loading = true; this.failed = false; })
          .onPageEnd(() => { this.loading = false; })
          .onErrorReceive((event) => {
            if (!event || event.request.isMainFrame()) { this.loading = false; this.failed = true; }
          })
          .onHttpErrorReceive((event) => {
            if (event && event.request.isMainFrame() && event.response.getResponseCode() >= 400) {
              this.loading = false;
              this.failed = true;
            }
          })
        if (this.loading && !this.failed) {
          LoadingProgress().width(28).height(28).color('#CCFFFFFF').hitTestBehavior(HitTestMode.None)
        }
        if (this.failed) {
          Column({ space: 10 }) {
            Image($r('app.media.phone_image_preview_globe')).width(36).height(36).fillColor('#99FFFFFF')
              .accessibilityLevel('no')
            Text('无法预览图片').fontSize(15).fontColor('#CCFFFFFF')
          }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor(Color.Black)
            .hitTestBehavior(HitTestMode.None)
        }
      }.id('phoneImagePreviewContent').width('100%').layoutWeight(1).backgroundColor(Color.Black)
    }.id('phoneImagePreviewSurface').width('100%').height('100%').backgroundColor(this.palette.module)
  }
}
