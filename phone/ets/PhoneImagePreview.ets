import { url } from '@kit.ArkTS';
import { PhoneColors } from './PhoneThemeColors';

export const PHONE_IMAGE_PREVIEW_COMMAND = 'previewImage';
export interface PhoneImagePreviewInfo {
  source: string;
  url: string;
  title: string;
  host: string;
  secure: boolean;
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

// Preview only the pixels supplied by the current Chromium document. The URL
// is used for attribution and for the explicit open-in-new-tab action.
export function phoneImageContext(imageUrl?: string, source?: string): PhoneImagePreviewInfo | undefined {
  if (!source || !source.startsWith('data:image/jpeg;base64,')) { return undefined; }
  const raw = imageUrl ?? '';
  if (!/^https?:\/\//i.test(raw)) { return undefined; }
  try {
    const parsed = new url.URL(raw);
    const host = parsed.hostname || parsed.host;
    if (!host) { return undefined; }
    return { source, url: parsed.href, title: imageName(parsed.pathname, host),
      host, secure: parsed.protocol === 'https:' };
  } catch (_) {
    return undefined;
  }
}

@Component
export struct PhoneImagePreview {
  @Consume('phoneColors') palette: PhoneColors;
  request: PhoneImagePreviewInfo = { source: '', url: '', title: '', host: '', secure: false };
  launch: () => void = () => {};
  dismiss: () => void = () => {};
  @State private zoom: number = 1;
  @State private x: number = 0;
  @State private y: number = 0;
  private startZoom: number = 1;
  private startX: number = 0;
  private startY: number = 0;
  private widthVp: number = 0;
  private heightVp: number = 0;

  private move(x: number, y: number): void {
    const dx = this.widthVp * (this.zoom - 1) / 2;
    const dy = this.heightVp * (this.zoom - 1) / 2;
    this.x = Math.max(-dx, Math.min(dx, x));
    this.y = Math.max(-dy, Math.min(dy, y));
  }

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
        Image(this.request.source).width('100%').height('100%').objectFit(ImageFit.Contain)
          .draggable(false).scale({ x: this.zoom, y: this.zoom }).translate({ x: this.x, y: this.y })
          .onComplete(() => { this.loading = false; })
          .onError(() => { this.loading = false; this.failed = true; })
          .gesture(GestureGroup(GestureMode.Parallel,
            PinchGesture().onActionStart(() => { this.startZoom = this.zoom; })
              .onActionUpdate((event: GestureEvent) => {
                this.zoom = Math.max(1, Math.min(5, this.startZoom * event.scale));
                this.move(this.x, this.y);
              }),
            PanGesture().onActionStart(() => { this.startX = this.x; this.startY = this.y; })
              .onActionUpdate((event: GestureEvent) => {
                this.move(this.startX + event.offsetX, this.startY + event.offsetY);
              }),
            TapGesture({ count: 2 }).onAction(() => {
              this.zoom = this.zoom > 1 ? 1 : 2;
              this.move(0, 0);
            })
          ))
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
      }.id('phoneImagePreviewContent').width('100%').layoutWeight(1).clip(true).backgroundColor(Color.Black)
        .onAreaChange((_: Area, area: Area) => {
          this.widthVp = Number(area.width);
          this.heightVp = Number(area.height);
          this.move(this.x, this.y);
        })
    }.id('phoneImagePreviewSurface').width('100%').height('100%').backgroundColor(this.palette.module)
  }
}
