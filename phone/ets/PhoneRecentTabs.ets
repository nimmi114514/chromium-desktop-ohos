import { settingsPageSpring } from './PhoneMotion';
import { LibraryRow } from './PhoneLibrary';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';

@Component
export struct PhoneRecentTabs {
  icons: SiteIcons = new SiteIcons();
  @Prop rows: LibraryRow[] = [];
  @Prop loading: boolean = false;
  @Prop syncing: boolean = false;
  @Prop bottomInset: number = 0;
  @State collapsed: string[] = [];
  history: () => void = () => {};
  account: () => void = () => {};
  restore: (row: LibraryRow) => void = () => {};
  fetch: (url: string) => void = () => {};

  private groupKey(row: LibraryRow): string {
    const id = row.id || '';
    return row.group ? id.slice(0, id.lastIndexOf('/')) : '';
  }
  private groups(): string[] {
    return Array.from(new Set(this.rows.filter((item: LibraryRow) => !!item.group).map((item: LibraryRow) => this.groupKey(item))));
  }
  private host(url: string): string { return url.replace(/^https?:\/\/(www\.)?/, '').split('/')[0]; }

  private deviceTime(key: string): string {
    const time = this.rows.find((item: LibraryRow) => this.groupKey(item) === key)?.time;
    if (!time) { return ''; }
    const minutes = Math.max(0, Math.floor((Date.now() - time) / 60000));
    if (!minutes) { return '刚刚'; }
    return minutes < 60 ? minutes + ' 分钟前' : minutes < 1440 ? Math.floor(minutes / 60) + ' 小时前' : Math.floor(minutes / 1440) + ' 天前';
  }

  @Builder
  group(key: string, name: string, icon: Resource) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).fillColor($r('app.color.phone_subtle'))
      Column({ space: 2 }) {
        Text(name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.phone_ink'))
        if (key && key !== '@other' && this.deviceTime(key)) {
          Text(this.deviceTime(key)).fontSize(14).fontColor($r('app.color.phone_subtle'))
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Image(this.collapsed.includes(key) ? $r('app.media.phone_down') : $r('app.media.phone_up')).width(24).height(24)
        .fillColor($r('app.color.phone_subtle'))
    }.width('100%').height(56).padding({ left: 16, right: 16 }).accessibilityGroup(true)
      .accessibilityDescription(this.collapsed.includes(key) ? '已收起' : '已展开')
      .onClick(() => this.getUIContext().animateTo({curve:settingsPageSpring}, () => {
        this.collapsed = this.collapsed.includes(key) ? this.collapsed.filter((item: string) => item !== key) : this.collapsed.concat([key]);
      }))
  }
  @Builder
  tabs(key: string) {
    ForEach(this.rows.filter((row: LibraryRow) => this.groupKey(row) === key), (row: LibraryRow) => {
      Row({ space: 16 }) {
        if (row.count) {
          Image($r('app.media.phone_hub_groups')).width(24).height(24).fillColor($r('app.color.phone_accent'))
        } else {
          PhoneSiteIcon({ url: row.url || '', diameter: 24, icons: this.icons, fetch: this.fetch })
        }
        Column() {
          Text(row.title || (row.count ? row.count + ' 个标签页' : this.host(row.url || ''))).fontSize(16).lineHeight(22).fontColor($r('app.color.phone_ink'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (row.url || row.domain) { Text(row.url ? this.host(row.url) : row.domain || '').fontSize(14).lineHeight(20).fontColor($r('app.color.phone_subtle')).maxLines(1) }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').height(56).padding({ left: 32, right: 16 }).accessibilityGroup(true).onClick(() => this.restore(row))
    }, (row: LibraryRow) => row.id || row.url || '')
  }
  build() {
    Scroll() {
      Column() {
        this.group('', '最近关闭的标签页', $r('app.media.phone_history'))
        if (!this.collapsed.includes('')) {
          this.tabs('')
          Row({ space: 16 }) {
            Image($r('app.media.phone_history')).width(24).height(24).fillColor($r('app.color.phone_subtle'))
            Text('显示完整历史记录').fontSize(16).fontColor($r('app.color.phone_ink'))
          }.height(48).width('100%').padding({ left: 32, right: 16 }).onClick(this.history)
        }
        ForEach(this.groups(), (key: string) => {
          Divider()
          this.group(key, this.rows.find((row: LibraryRow) => this.groupKey(row) === key)?.group || '', $r('app.media.phone_menu_desktop'))
          if (!this.collapsed.includes(key)) { this.tabs(key) }
        }, (key: string) => key)
        if (!this.loading && this.groups().length === 0) {
          Divider()
          this.group('@other', '其他设备上的标签页', $r('app.media.phone_menu_desktop'))
          if (!this.collapsed.includes('@other')) {
            Text(this.syncing ? '其他设备上没有打开的标签页' : '开启同步，即可在此处查看其他设备上打开的标签页。')
              .fontSize(14).fontColor($r('app.color.phone_subtle')).width('100%').padding({ left: 56, right: 16, top: 4, bottom: 12 })
            if (!this.syncing) {
              Button('管理同步设置').fontSize(14).height(40).margin({ left: 56 }).alignSelf(ItemAlign.Start)
                .fontColor($r('app.color.phone_accent')).backgroundColor(Color.Transparent).onClick(this.account)
            }
          }
        }
      }.width('100%').padding({ top: 8 })
    }.width('100%').layoutWeight(1).align(Alignment.Top).contentEndOffset(this.bottomInset)
  }
}
