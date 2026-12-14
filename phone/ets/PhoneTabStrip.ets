import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { STRIP_HEIGHT, StripSlot, showTabClose, stripMotion, stripScrollTarget, stripTabWidth } from './PhoneLayout';
import { PhoneMotionFrame, settingsPageSpring } from './PhoneMotion';

export interface PhoneTab {
  previewKey?: string;
  preview?: string;
  group?: string;
  groupName?: string;
  id: number;
  title: string;
  url: string;
}

// Retain closing cells only for drawing. All commands target live model ids.
@Component
export struct PhoneTabStrip {
  @Link @Watch('tabsChanged') tabs: PhoneTab[];
  @Prop @Watch('selectionChanged') selected: number;
  @Prop @Watch('selectionChanged') selectedIndex: number;
  @State @Watch('resetLayout') private widthVp: number = 0;
  @Prop @Watch('resetLayout') incognito: boolean;
  @Prop @Watch('resetLayout') hasPrivateTabs: boolean;
  @State private slots: StripSlot[] = [];
  private target: StripSlot[] = [];
  private cache: Map<number, PhoneTab> = new Map();
  private run: number = 0;
  private moving: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};
  activate: (id: number) => void = () => {};
  close: (id: number) => void = () => {};
  moveTab: (from: number, to: number) => void = () => {};
  addTab: () => void = () => {};
  toggleModel: () => void = () => {};
  private list: Scroller = new Scroller();
  private scrollRun: number = 0;

  private space(): number {
    // Unlike the inner overlaps, the two outer half-tabs occupy real space.
    return Math.max(0, this.widthVp - 28 - 8 - 42 - (this.hasPrivateTabs ? 44 : 0));
  }

  private pitch(): number {
    return stripTabWidth(this.space(), this.tabs.length);
  }

  private layout(): StripSlot[] {
    const width = this.pitch();
    return this.tabs.map((tab: PhoneTab): StripSlot => ({ id:tab.id, width }));
  }

  private span(id: number): number {
    return this.slots.find((slot: StripSlot) => slot.id === id)?.width ?? 0;
  }

  private listWidth(): number {
    return Math.min(this.space(), this.slots.reduce((w: number, slot: StripSlot) => w + slot.width, 0)) + 28;
  }

  private model(id: number): PhoneTab {
    // ForEach keeps the view alive across title, URL and index changes.
    return this.tabs.find((tab: PhoneTab) => tab.id === id) ?? this.cache.get(id) ?? {id, url:'', title:''};
  }

  private live(id: number): boolean {
    return this.tabs.some((tab: PhoneTab) => tab.id === id);
  }

  private resetLayout(): void {
    ++this.run;
    this.moving = false;
    this.cache.clear();
    this.tabs.forEach((tab: PhoneTab) => { this.cache.set(tab.id, tab); });
    this.target = this.layout();
    this.slots = this.target;
    this.reveal(false);
  }

  aboutToAppear(): void { this.resetLayout(); }
  aboutToDisappear(): void { ++this.run; ++this.scrollRun; }

  private tabsChanged(): void {
    if (!this.widthVp || !this.target.length || !this.tabs.length) { this.resetLayout(); return; }
    this.tabs.forEach((tab: PhoneTab) => { this.cache.set(tab.id, tab); });
    if (this.tabs.length === this.target.length &&
        this.tabs.every((tab: PhoneTab, i: number) => tab.id === this.target[i].id)) { return; }
    const next = this.layout();
    const motion = stripMotion(this.slots, next);
    const run = ++this.run;
    ++this.scrollRun;
    this.target = next;
    // For a reorder List already moves the item under the pointer.
    if (motion.start.every((slot: StripSlot, i: number) => slot.width === motion.end[i].width)) {
      this.resetLayout();
      return;
    }
    this.moving = true;
    this.slots = motion.start;
    const ui = this.getUIContext();
    const play = (): void => {
      if (run !== this.run) { return; }
      ui.animateTo({curve:settingsPageSpring, onFinish:() => {
        if (run !== this.run) { return; }
        this.moving = false;
        this.slots = next;
        this.cache.forEach((_tab: PhoneTab, id: number) => { if (!this.live(id)) { this.cache.delete(id); } });
        this.reveal(false);
      }}, () => { this.slots = motion.end; });
      this.reveal(true);
    };
    // onFrame precedes layout. Mount incoming cells at zero width for a
    // frame so the spring has a starting size, even on the first insertion.
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run === this.run) { ui.postFrameCallback(new PhoneMotionFrame(play)); }
    }));
  }

  private selectionChanged(): void { this.reveal(true); }

  private reveal(animated: boolean): void {
    const scrollRun = ++this.scrollRun;
    this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
      if (scrollRun !== this.scrollRun || this.selectedIndex < 0 || this.selectedIndex >= this.tabs.length ||
          this.space() <= 0) { return; }
      const offset = this.list.currentOffset()?.xOffset ?? 0;
      const x = stripScrollTarget(offset, this.space(), this.pitch(), this.selectedIndex, this.tabs.length);
      if (Math.abs(x - offset) < 0.5) { return; }
      if (animated) {
        this.list.scrollTo({xOffset:x, yOffset:0, animation:{duration:200, curve:settingsPageSpring}});
      } else {
        this.list.scrollTo({xOffset:x, yOffset:0, animation:false});
      }
    }));
  }

  private isHome(tab: PhoneTab): boolean {
    return tab.url === 'about:blank#newtab' || tab.url === 'chrome://newtab/' || tab.url === 'chrome://new-tab-page/';
  }

  private title(tab: PhoneTab): string {
    return this.isHome(tab) ? '新标签页' : tab.title || tab.url.replace(/^https?:\/\/(www\.)?/i, '').split('/')[0];
  }

  // Keep the two shoulder arcs fixed while the centre of the folio resizes.
  private shoulder(): string {
    // Cover the last pixel of the snapped frame at both straight edges.
    const r = Math.ceil(this.getUIContext().vp2px(14));
    return 'M0 ' + r + ' A' + r + ' ' + r + ' 0 0 0 ' + r + ' 0 V' + r + ' Z';
  }

  @Builder
  tab(id: number) {
    Stack({ alignContent: Alignment.Start }) {
      if (this.selected === id) {
        Stack() {
          // Some ArkUI versions outline closed paths unless the stroke is explicitly disabled.
          Path().commands(this.shoulder()).fill($r('app.color.phone_toolbar'))
            .stroke(Color.Transparent).strokeWidth(0).width(14).height(14)
            .position({left:-14, bottom:0})
          Path().commands(this.shoulder()).fill($r('app.color.phone_toolbar'))
            .stroke(Color.Transparent).strokeWidth(0).width(14).height(14)
            .scale({x:-1,y:1}).position({right:-14, bottom:0})
        }.width('100%').height(STRIP_HEIGHT - 2).position({x:0,y:2})
          .backgroundColor($r('app.color.phone_toolbar')).borderRadius({topLeft:12,topRight:12})
          .hitTestBehavior(HitTestMode.None)
      } else if (this.tabs[0]?.id !== id && this.tabs[this.selectedIndex + 1]?.id !== id) {
        Divider().vertical(true).height(18).color($r('app.color.phone_subtle')).opacity(0.4)
      }
      Row() {
        Button({ type: ButtonType.Normal }) {
          Row({ space: 8 }) {
            if (this.isHome(this.model(id)) || this.incognito) {
              Image(this.incognito ? $r('app.media.phone_menu_incognito') : $r('app.media.phone_chromium'))
                .width(16).height(16).objectFit(ImageFit.Contain)
                .fillColor(this.incognito ? $r('app.color.phone_ink') : undefined)
            } else {
              PhoneSiteIcon({ url: this.model(id).url, diameter: 16, strip: true, icons: this.icons, fetch: this.fetchIcon })
            }
            Text(this.title(this.model(id))).layoutWeight(1).maxLines(1).fontSize(13)
              .fontColor($r('app.color.phone_ink')).textOverflow({overflow:TextOverflow.Ellipsis})
          }.width('100%')
        }.height(38).layoutWeight(1).padding({left:12,right:2}).borderRadius(12)
          .id('phoneStripTab' + id).backgroundColor(Color.Transparent)
          .accessibilityText((this.model(id).groupName ? this.model(id).groupName + '，' : '') + this.title(this.model(id)))
          .accessibilitySelected(this.selected === id).onClick(() => this.activate(id))
        if (showTabClose(this.pitch(), this.selected === id)) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.phone_strip_close')).width(24).height(24).fillColor($r('app.color.phone_ink'))
          }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
            .id('phoneStripClose' + id).accessibilityText('关闭标签页，' + this.title(this.model(id)))
            .onClick(() => this.close(id))
        }
      }.width('100%').height(38).padding({right:4}).margin({top:2}).clip(true)
      if (this.model(id).group) {
        Divider().width('100%').strokeWidth(2).color($r('app.color.phone_accent'))
          .position({x:0, y:STRIP_HEIGHT - 2}).hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height(STRIP_HEIGHT).opacity(this.span(id) > 0 ? 1 : 0)
      .hitTestBehavior(this.live(id) ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel(this.live(id) ? 'auto' : 'no-hide-descendants')
  }

  build() {
    Row() {
      List({ scroller: this.list }) {
        ForEach(this.slots, (slot: StripSlot) => {
          ListItem() { this.tab(slot.id) }
            .width(this.span(slot.id)).height(STRIP_HEIGHT).clip(false).zIndex(this.selected === slot.id ? 1 : 0)
        }, (slot: StripSlot) => String(slot.id))
          .onMove((from: number, to: number) => { if (!this.moving) { this.moveTab(from, to); } })
      }.listDirection(Axis.Horizontal).scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
        .contentStartOffset(14).contentEndOffset(14)
        .width(this.listWidth()).height(STRIP_HEIGHT)
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_add')).width(24).height(24).fillColor($r('app.color.phone_ink'))
      }.width(40).height(40).margin({left:2}).padding(0).backgroundColor(Color.Transparent)
        .id('phoneStripNewTab').accessibilityText(this.incognito ? '打开新的无痕式标签页' : '打开新的标签页')
        .onClick(() => this.addTab())
      if (this.hasPrivateTabs) {
        Blank().layoutWeight(1)
        Button({ type: ButtonType.Circle }) {
          Image(this.incognito ? $r('app.media.phone_tabs') : $r('app.media.phone_menu_incognito'))
            .width(24).height(24).fillColor($r('app.color.phone_ink'))
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
          .id('phoneStripSwitchModel').accessibilityText(this.incognito ? '切换到普通标签页' : '切换到无痕标签页')
          .onClick(() => this.toggleModel())
      }
    }.width('100%').height(STRIP_HEIGHT).padding({right:8}).id('phoneTabStrip')
      .onAreaChange((_old: Area, area: Area) => { this.widthVp = Number(area.width); })
  }
}
