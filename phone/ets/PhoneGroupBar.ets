// Android 158 bottom_tab_strip_toolbar.xml, TabStripViewBinder and
// tab_strip_selected_ring.xml. The enclosing browser owns the safe area.
import { PhoneMotionFrame } from './PhoneMotion';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import type { PhoneTab } from './PhoneTabStrip';
import { PhoneColors } from './PhoneThemeColors';

export const PHONE_GROUP_BAR_HEIGHT = 48;

function groupMembers(tabs: PhoneTab[], activeId: number): PhoneTab[] {
  const group = tabs.find((tab: PhoneTab) => tab.id === activeId)?.group;
  return group ? tabs.filter((tab: PhoneTab) => tab.group === group && !tab.archivedAt) : [];
}

@Component
export struct PhoneGroupBar {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop @Watch('centerActive') tabs: PhoneTab[] = [];
  @Prop @Watch('centerActive') activeId: number = -1;
  @Prop @Watch('centerActive') incognito: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetch: (url: string) => void = () => {};
  onAction: (action: string, id: number) => void = () => {};
  private scroller: Scroller = new Scroller();
  private lastPosition: string = '';
  private pendingFrame: boolean = false;
  private mounted: boolean = false;

  aboutToAppear(): void {
    this.mounted = true;
    this.lastPosition = '';
    this.centerActive();
  }

  aboutToDisappear(): void { this.mounted = false; }

  // Wait until the new list has been measured. Page title and progress
  // updates must not snap the row back while the user is scrolling.
  private centerActive(): void {
    if (!this.mounted || this.pendingFrame) { return; }
    this.pendingFrame = true;
    this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
      this.pendingFrame = false;
      if (!this.mounted) { return; }
      const members = groupMembers(this.tabs, this.activeId);
      const index = members.findIndex((tab: PhoneTab) => tab.id === this.activeId);
      if (index < 0) { return; }
      const position = String(this.incognito) + ':' + this.activeId + ':' + index + ':' + members.length;
      if (position === this.lastPosition) { return; }
      this.scroller.scrollToIndex(index, false, ScrollAlign.CENTER);
      this.lastPosition = position;
    }));
  }

  private home(tab: PhoneTab): boolean {
    return tab.url === 'about:blank#newtab' || tab.url === 'chrome://newtab/' || tab.url === 'chrome://new-tab-page/';
  }

  private activate(tab: PhoneTab): void {
    const members = groupMembers(this.tabs, this.activeId);
    if (!members.some((item: PhoneTab) => item.id === tab.id && item.group === tab.group)) { return; }
    this.onAction(tab.id === this.activeId ? 'close' : 'select', tab.id);
  }

  @Builder
  siteButton(tab: PhoneTab) {
    Button({ type: ButtonType.Normal }) {
      Stack() {
        Stack() {
          if (this.incognito) {
            // ArkWeb private URLs must never enter the regular favicon cache.
            Image($r('app.media.phone_menu_incognito')).width(18).height(18).fillColor(this.colors.ink)
          } else if (this.home(tab)) {
            Image($r('app.media.phone_chromium')).width(16).height(16).objectFit(ImageFit.Contain)
          } else {
            PhoneSiteIcon({ url: tab.url, diameter: 20, strip: true, icons: this.icons, fetch: this.fetch })
              .scale({ x: 0.875, y: 0.875 })
          }
        }.width(36).height(36).borderRadius(18).backgroundColor(this.colors.field)
        if (this.activeId === tab.id) {
          Circle().width(38).height(38).fill(Color.Transparent).stroke(this.colors.accent).strokeWidth(2)
          Image($r('app.media.phone_close')).width(16).height(16).padding(1).fillColor(this.colors.page)
            .backgroundColor(this.colors.accent).borderRadius(8).position({ x: 28, y: 4 })
        }
      }.width(48).height(48)
    }.id('phoneGroupSite' + tab.id).width(48).height(48).padding(0).borderRadius(24)
      .backgroundColor(Color.Transparent).onClick(() => this.activate(tab))
      .accessibilityText((this.activeId === tab.id ? '关闭标签页，' : '切换到标签页，') +
        (this.home(tab) ? '新标签页' : (tab.title || tab.url)))
  }

  build() {
    Row() {
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_up')).width(24).height(24).fillColor(this.colors.ink)
      }.id('phoneExpandGroup').width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText('展开标签页组').onClick(() => this.onAction('open', this.activeId))
      List({ scroller: this.scroller }) {
        ForEach(groupMembers(this.tabs, this.activeId), (tab: PhoneTab) => {
          ListItem() { this.siteButton(tab) }
        }, (tab: PhoneTab) => String(this.incognito) + ':' + tab.id + ':' + tab.group + ':' + tab.url + ':' + tab.title)
      }.listDirection(Axis.Horizontal).layoutWeight(1).height(PHONE_GROUP_BAR_HEIGHT)
        .scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
        .onAreaChange((old: Area, area: Area) => {
          if (old.width !== area.width) { this.lastPosition = ''; this.centerActive(); }
        })
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.ink)
      }.id('phoneGroupNewTab').width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText('在组内新建标签页').onClick(() => this.onAction('new', this.activeId))
    }.id('phoneGroupBar').width('100%').height(PHONE_GROUP_BAR_HEIGHT).backgroundColor(this.colors.toolbar)
  }
}
