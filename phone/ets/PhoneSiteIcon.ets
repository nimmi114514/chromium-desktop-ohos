import { PhoneColors } from './PhoneThemeColors';
import { nativeTabScene, siteHost } from './PhoneLayout';

// The profile favicon database is consulted only for visible rows and tiles.
export class SiteIcons {
  private images: Map<string, string> = new Map();
  private listeners: Map<string, Set<(image: string) => void>> = new Map();

  read(url: string, deliver: (image: string) => void, fetch: (url: string) => void): void {
    if (!/^https?:\/\//i.test(url)) { return; }
    const previous = this.images.get(url);
    if (previous !== undefined) {
      deliver(previous);
      return;
    }
    const pending = this.listeners.get(url);
    if (pending) {
      pending.add(deliver);
    } else {
      this.listeners.set(url, new Set([deliver]));
      fetch(url);
    }
  }

  detach(url: string, deliver: (image: string) => void): void {
    const pending = this.listeners.get(url);
    if (pending) {
      pending.delete(deliver);
      if (!pending.size) { this.listeners.delete(url); }
    }
  }

  accept(url: string, png: string): void {
    const image = png ? 'data:image/png;base64,' + png : '';
    if (image) {
      if (this.images.size >= 256) { this.images.delete(this.images.keys().next().value); }
      this.images.set(url, image);
    }
    this.listeners.get(url)?.forEach((fn: (src: string) => void) => fn(image));
    this.listeners.delete(url);
  }

  // Use an already delivered favicon for typed addresses without starting a fetch.
  cached(url: string): string {
    const key = /^https?:\/\//i.test(url) ? url : 'https://' + url;
    const exact = this.images.get(key);
    if (exact) { return exact; }
    const host = siteHost(key);
    if (!host) { return ''; }
    let found = '';
    this.images.forEach((image: string, cachedUrl: string) => {
      if (!found && siteHost(cachedUrl) === host) { found = image; }
    });
    return found;
  }
}

@Component
export struct PhoneSiteIcon {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop @Watch('load') url: string;
  @Prop tile: boolean = false;
  @Prop tileBackground: ResourceColor | undefined = undefined;
  @Prop searchEngine: boolean = false;
  @Prop searchTint: ResourceColor | undefined = undefined;
  @Prop diameter: number = 36;
  @Prop history: boolean = false;
  @Prop strip: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetch: (url: string) => void = () => {};
  @State private image: string = '';
  private pending: string = '';
  private deliver = (image: string): void => { this.image = image; };

  private load(): void {
    this.icons.detach(this.pending, this.deliver);
    this.pending = this.url;
    this.image = '';
    this.icons.read(this.url, this.deliver, this.fetch);
  }

  aboutToAppear(): void { this.load(); }
  aboutToDisappear(): void { this.icons.detach(this.pending, this.deliver); }

  build() {
    Stack() {
      if (this.searchEngine) {
        if (this.image) {
          Image(this.image).width(this.diameter).height(this.diameter).objectFit(ImageFit.Contain)
        } else {
          Image($r('app.media.phone_search')).width(22).height(22).fillColor(this.searchTint ?? this.colors.subtle)
        }
      } else if (nativeTabScene(this.url, false)) {
        Image(this.url === 'chrome://bookmarks/' ? $r('app.media.phone_menu_bookmarks') :
          this.url === 'chrome://downloads/' ? $r('app.media.phone_menu_downloads') :
          this.url === 'chrome://history/' ? $r('app.media.phone_history') : $r('app.media.phone_menu_recent'))
          .width(this.diameter).height(this.diameter).objectFit(ImageFit.Contain).fillColor(this.colors.ink)
      } else if (this.image) {
        Image(this.image).width(this.history || this.strip ? 16 : this.tile ? 24 : this.diameter * 0.75).height(this.history || this.strip ? 16 : this.tile ? 24 : this.diameter * 0.75).objectFit(ImageFit.Contain)
      } else {
        Text(this.url.replace(/^https?:\/\/(www\.)?/i, '').charAt(0).toUpperCase())
          .fontSize(this.history ? 11 : this.tile ? 14 : this.diameter * 0.43).fontColor(this.tile || this.history ? Color.White : this.colors.ink)
          .textAlign(TextAlign.Center).width(this.history ? 16 : this.tile ? 26 : this.diameter).height(this.history ? 16 : this.tile ? 26 : this.diameter)
          .borderRadius(this.diameter / 2).backgroundColor(this.tile || this.history ? '#787878' : Color.Transparent)
      }
    }.width(this.diameter).height(this.diameter).borderRadius(this.strip ? 0 : this.diameter / 2)
      .backgroundColor(this.searchEngine || this.strip ? Color.Transparent :
        this.tile ? (this.tileBackground ?? this.colors.tile) : this.colors.field).accessibilityLevel('no')
  }
}
