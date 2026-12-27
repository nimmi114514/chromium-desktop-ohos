import { groupColorHex } from './PhoneGroupDialogs';
import { SiteIcons } from './PhoneSiteIcon';
import { PhoneColors } from './PhoneThemeColors';

// TabGroupTimeAgoTextResolver counts complete ChronoUnits, including the
// average Gregorian year and month, rather than calendar date boundaries.
function groupUpdateLabel(updated: number, now: number): string {
  if (!(updated > 0)) { return ''; }
  const seconds = Math.floor((now - updated) / 1000);
  if (seconds >= 31556952) { return Math.floor(seconds / 31556952) + ' 年前更新'; }
  if (seconds >= 2629746) { return Math.floor(seconds / 2629746) + ' 个月前更新'; }
  if (seconds >= 604800) { return Math.floor(seconds / 604800) + ' 周前更新'; }
  if (seconds >= 86400) { return Math.floor(seconds / 86400) + ' 天前更新'; }
  if (seconds >= 3600) { return Math.floor(seconds / 3600) + ' 小时前更新'; }
  if (seconds >= 60) { return Math.floor(seconds / 60) + ' 分钟前更新'; }
  return '上次更新时间：刚才';
}

// The fourth favicon is itself included in the count when replaced.
function groupOverflow(count: number): number {
  return count > 4 ? count - 3 : 0;
}

// TabGroupListFaviconResolverFactory uses a browser logo for internal
// schemes and a globe (not the host's initial) on a favicon cache miss.
function internalGroupPage(url: string): boolean {
  return !url || /^(?:chrome|chrome-native|about):/i.test(url);
}

function groupTitle(title: string, count: number): string {
  return title || count + ' 个标签页';
}

@Component
struct GroupListFavicon {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop @Watch('load') url: string;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};
  @State private image: string = '';
  private pending: string = '';
  private deliver = (image: string): void => { this.image = image; };

  private load(): void {
    this.icons.detach(this.pending, this.deliver);
    this.pending = this.url;
    this.image = '';
    if (!internalGroupPage(this.url)) {
      this.icons.read(this.url, this.deliver, this.fetchIcon);
    }
  }

  aboutToAppear(): void { this.load(); }
  aboutToDisappear(): void { this.icons.detach(this.pending, this.deliver); }

  build() {
    Stack() {
      if (internalGroupPage(this.url)) {
        Image($r('app.media.phone_chromium')).width(16).height(16).fillColor(this.colors.ink)
      } else if (this.image) {
        Image(this.image).width(16).height(16).objectFit(ImageFit.Contain).borderRadius(4)
      } else {
        Image($r('app.media.phone_image_preview_globe')).width(16).height(16).fillColor(this.colors.ink)
      }
    }.width(16).height(16)
  }
}

// Android 158 TabGroupRowView.setupForContainment and TabGroupFaviconCluster.
// The host supplies the trailing 48 vp menu button and the row click action.
@Component
export struct PhoneGroupListRow {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop title: string;
  @Prop color: number;
  @Prop dark: boolean;
  @Prop urls: string[];
  @Prop count: number;
  @Prop updated: number;
  @Prop first: boolean = false;
  @Prop last: boolean = false;
  @Prop picker: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};

  private rowColor(): ResourceColor {
    return this.dark && !this.colors.arkTheme ? this.colors.module : this.colors.hubSwitch;
  }

  private brightColor(): ResourceColor {
    return this.dark ? this.colors.card : this.colors.bookmarkSurface;
  }

  private emptyColor(): ResourceColor {
    if (this.picker && this.dark) { return this.colors.tile; }
    return this.dark && !this.colors.arkTheme ? this.colors.bookmarkSurface : this.colors.search;
  }

  @Builder
  quarter(index: number) {
    Stack() {
      if (index === 3 && groupOverflow(this.count) > 0) {
        Text('+' + groupOverflow(this.count)).fontSize(12).fontColor(this.colors.ink)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      } else if (index < this.count && index < this.urls.length) {
        GroupListFavicon({ url: this.urls[index], icons: this.icons, fetchIcon: this.fetchIcon })
      }
    }.width(34).height(34)
      .borderRadius({ topLeft: index === 0 ? 12 : 4, topRight: index === 1 ? 12 : 4,
        bottomLeft: index === 2 ? 12 : 4, bottomRight: index === 3 ? 12 : 4 })
      .backgroundColor(index < this.urls.length && index < this.count && !(index === 3 && this.count > 4) ?
        (this.picker ? this.brightColor() : this.rowColor()) : this.emptyColor())
  }

  build() {
    Row({ space: 16 }) {
      Column({ space: 4 }) {
        Row({ space: 4 }) {
          this.quarter(0)
          this.quarter(1)
        }
        Row({ space: 4 }) {
          this.quarter(2)
          this.quarter(3)
        }
      }.width(80).height(80).padding(4).borderRadius(16)
        .backgroundColor(this.picker ? this.rowColor() : this.brightColor())
        .accessibilityLevel('no-hide-descendants')
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Circle().width(12).height(12).margin({ top: 1 }).fill(groupColorHex(this.color, this.dark))
          Text(groupTitle(this.title, this.count)).fontSize(16).fontColor(this.colors.ink)
            .accessibilityText((this.picker ? '添加到包含 ' : '打开包含 ') + this.count + ' 个标签页的“' +
              groupTitle(this.title, this.count) + '”分组')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        }.width('100%')
        if (this.updated > 0) {
          Text(groupUpdateLabel(this.updated, Date.now())).width('100%').fontSize(14).fontColor(this.colors.subtle)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.layoutWeight(1)
    }.width('100%').height(this.picker ? 96 : 104)
      .padding({ left: this.picker ? 16 : 12, right: this.picker ? 16 : 50 })
      .borderRadius({ topLeft: this.first ? 24 : 3, topRight: this.first ? 24 : 3,
        bottomLeft: this.last ? 24 : 3, bottomRight: this.last ? 24 : 3 })
      .backgroundColor(this.picker ? Color.Transparent : this.rowColor())
  }
}
