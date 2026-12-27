import { phoneHaptic } from './PhoneHaptics';
import { curves } from '@kit.ArkUI';
import { i18n } from '@kit.LocalizationKit';
import { PhoneColors } from './PhoneThemeColors';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { STRIP_HEIGHT, StripSlot, showTabClose, stripDropIndex, stripEdgeVelocity, stripMotion, stripScrollTarget, stripTabWidth } from './PhoneLayout';
import { PhoneMotionFrame, settingsPageSpring } from './PhoneMotion';

// Chromium 158 StripLayoutHelper, ReorderStrategyBase and STANDARD_DEFAULT_EFFECTS.
const REORDER_THRESHOLD = 30;
const FOLIO_PHASE_MS = 75;
const STRIP_SLIDE_MS = 125;
const stripCurve = curves.cubicBezierCurve(0.34, 0.8, 0.34, 1);

export interface PhoneTab {
  privateTab?: boolean;
  pinned?: boolean;
  muted?: boolean;
  lastActive?: number;
  lastNavigationCommitted?: number;
  archivedAt?: number;
  canArchive?: boolean;
  previewKey?: string;
  preview?: string;
  group?: string;
  groupName?: string;
  groupColor?: number;
  groupShared?: boolean;
  id: number;
  title: string;
  url: string;
}

// Scroll mounts every strip cell. Defer the profile lookup until selection
// or first exposure, then keep the real icon and drop the area observer.
@Component
struct StripSiteIcon {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop url: string;
  @Prop @Watch('selectIcon') active: boolean;
  icons: SiteIcons = new SiteIcons();
  fetch: (url: string) => void = () => {};
  @State private ready: boolean = false;

  aboutToAppear(): void { this.selectIcon(); }

  private selectIcon(): void {
    if (this.active) { this.ready = true; }
  }

  build() {
    if (this.active || this.ready || !/^https?:\/\//i.test(this.url)) {
      PhoneSiteIcon({ url: this.url, diameter: 16, strip: true, icons: this.icons, fetch: this.fetch })
    } else {
      Text(this.url.replace(/^https?:\/\/(www\.)?/i, '').charAt(0).toUpperCase())
        .fontSize(16 * 0.43).fontColor(this.colors.ink)
        .textAlign(TextAlign.Center).width(16).height(16)
        .borderRadius(8).backgroundColor(Color.Transparent).accessibilityLevel('no')
        .onVisibleAreaChange([0.01], (visible: boolean) => { if (visible) { this.ready = true; } })
    }
  }
}

// Retain closing cells only for drawing. All commands target live model ids.
@Component
export struct PhoneTabStrip {
  @Consume('phoneColors') colors: PhoneColors;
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
  tabMenu: (id: number, anchor: number) => void = () => {};
  moveTab: (from: number, to: number) => void = () => {};
  addTab: () => void = () => {};
  toggleModel: () => void = () => {};
  private list: Scroller = new Scroller();
  private scrollRun: number = 0;
  private armedId: number = -1;
  private attachmentRun: number = 0;
  @State private liftingId: number = -1;
  @State private detached: boolean = false;
  @State private bottomMargin: number = 0;
  @State private dragId: number = -1;
  @State private dragOffset: number = 0;
  @State private dropIndex: number = -1;
  private fromIndex: number = -1;
  private touchStart: number = 0;
  private grabX: number = 0;
  private pointerDx: number = 0;
  private startScroll: number = 0;
  private axis: number = 1;
  private edgeTimer: number = -1;
  private edgeTime: number = 0;
  private blockedClick: number = -1;
  private awaitingMove: number = -1;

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
    this.endDrag(false);
    ++this.run;
    this.moving = false;
    this.cache.clear();
    this.tabs.forEach((tab: PhoneTab) => { this.cache.set(tab.id, tab); });
    this.target = this.layout();
    this.slots = this.target;
    this.reveal(false);
  }

  aboutToAppear(): void { this.resetLayout(); }
  aboutToDisappear(): void {
    this.endDrag(false);
    ++this.attachmentRun;
    ++this.run;
    ++this.scrollRun;
  }

  private tabsChanged(): void {
    if (!this.widthVp || !this.target.length || !this.tabs.length) { this.resetLayout(); return; }
    this.tabs.forEach((tab: PhoneTab) => { this.cache.set(tab.id, tab); });
    if (this.tabs.length === this.target.length &&
        this.tabs.every((tab: PhoneTab, i: number) => tab.id === this.target[i].id)) { return; }
    this.endDrag(false);
    const next = this.layout();
    const motion = stripMotion(this.slots, next);
    const run = ++this.run;
    ++this.scrollRun;
    this.target = next;
    // A reorder changes only slot order, not the spring-driven widths.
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
      if (scrollRun !== this.scrollRun || this.dragId >= 0 || this.selectedIndex < 0 || this.selectedIndex >= this.tabs.length ||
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

  // Only the title starts a reorder. Keep short swipes available to Scroll
  // and let the close button handle its own taps independently.
  private trackTouch(id: number, event: TouchEvent): void {
    if (event.type === TouchType.Cancel || event.touches.length > 1) {
      this.endDrag(false);
      return;
    }
    if (event.type === TouchType.Down && event.touches.length) {
      if (this.awaitingMove !== -1) { this.endDrag(false); }
      this.blockedClick = -1;
      this.axis = i18n.isRTL(i18n.System.getSystemLanguage()) ? -1 : 1;
      this.touchStart = event.touches[0].windowX;
      this.grabX = this.axis > 0 ? event.touches[0].x : this.pitch() - event.touches[0].x;
    }
    if (this.armedId === id) {
      if (event.type === TouchType.Up) { this.armedId = -1; return; }
      if (event.type !== TouchType.Move || !event.touches.length ||
          Math.abs(event.touches[0].windowX - this.touchStart) <= REORDER_THRESHOLD) { return; }
      this.armedId = -1;
      this.tabMenu(-1, 0);
      this.beginDrag(id);
    }
    if (id !== this.dragId || this.awaitingMove !== -1) { return; }
    if (event.type === TouchType.Move && event.touches.length) {
      // Window coordinates stay stable as the tab translates and the strip scrolls.
      this.pointerDx = (event.touches[0].windowX - this.touchStart) * this.axis;
      this.updateDrag();
    } else if (event.type === TouchType.Up) {
      this.endDrag(true);
    }
  }

  // A stationary long press opens the anchored menu, without changing the
  // selection or applying a rectangular pressed state to the title.
  private armDrag(id: number): void {
    const index = this.tabs.findIndex((tab: PhoneTab) => tab.id === id);
    if (index < 0 || this.dragId >= 0) { return; }
    this.blockedClick = id;
    phoneHaptic();
    this.armedId = id;
    const x = 14 + (index + 0.5) * this.pitch() - (this.list.currentOffset()?.xOffset ?? 0);
    this.tabMenu(id, this.axis > 0 ? x : this.widthVp - x);
  }

  // Only the container changes height. At -12 vp its lower corners are
  // outside the clip, so the two outlines can swap without a visible jump.
  private attachTab(id: number, attached: boolean): void {
    const run = ++this.attachmentRun;
    const ui = this.getUIContext();
    if (this.liftingId !== id) {
      this.liftingId = id;
      this.detached = false;
      this.bottomMargin = 0;
    }
    ui.animateTo({duration:FOLIO_PHASE_MS, curve:stripCurve, onFinish:() => {
      if (run !== this.attachmentRun) { return; }
      this.detached = !attached;
      ui.animateTo({duration:FOLIO_PHASE_MS, curve:stripCurve, onFinish:() => {
        if (attached && run === this.attachmentRun) { this.liftingId = -1; }
      }}, () => { this.bottomMargin = attached ? 0 : 4; });
    }}, () => { this.bottomMargin = -12; });
  }

  private beginDrag(id: number): void {
    const from = this.tabs.findIndex((tab: PhoneTab) => tab.id === id);
    if (this.tabs.length < 2 || from < 0 || this.dragId >= 0) { return; }
    if (this.moving) {
      ++this.run;
      this.moving = false;
      this.slots = this.target;
    }
    ++this.scrollRun;
    this.startScroll = this.list.currentOffset()?.xOffset ?? 0;
    this.fromIndex = from;
    this.dropIndex = from;
    this.pointerDx = 0;
    this.dragOffset = 0;
    this.dragId = id;
    this.attachTab(id, false);
    if (this.selected !== id) { this.activate(id); }
  }

  private updateDrag(): void {
    const pitch = this.pitch();
    const count = this.tabs.length;
    const scroll = this.list.currentOffset()?.xOffset ?? 0;
    const dx = this.pointerDx + scroll - this.startScroll;
    this.dragOffset = Math.max(-this.fromIndex * pitch, Math.min(dx, (count - 1 - this.fromIndex) * pitch));
    const next = stripDropIndex(this.fromIndex, this.dropIndex, count, pitch, dx);
    if (this.dropIndex !== next) {
      this.getUIContext().animateTo({duration:STRIP_SLIDE_MS, curve:stripCurve}, () => { this.dropIndex = next; });
    }
    const x = this.fromIndex * pitch + this.grabX + this.pointerDx - this.startScroll;
    const speed = stripEdgeVelocity(x, this.space());
    const max = count * pitch - this.space();
    if (speed === 0 || (speed < 0 ? scroll <= 0 : scroll >= max - 0.5)) {
      this.stopEdgeScroll();
    } else if (this.edgeTimer === -1) {
      this.edgeTime = Date.now();
      this.edgeTimer = setInterval(() => this.scrollDrag(), 16);
    }
  }

  private scrollDrag(): void {
    if (this.dragId < 0) { this.stopEdgeScroll(); return; }
    const now = Date.now();
    const x = this.fromIndex * this.pitch() + this.grabX + this.pointerDx - this.startScroll;
    const step = stripEdgeVelocity(x, this.space()) * Math.min(32, now - this.edgeTime) / 1000;
    this.edgeTime = now;
    this.list.scrollBy(step, 0);
    this.updateDrag();
  }

  private stopEdgeScroll(): void {
    if (this.edgeTimer !== -1) { clearInterval(this.edgeTimer); this.edgeTimer = -1; }
  }

  private endDrag(commit: boolean): void {
    this.stopEdgeScroll();
    if (this.armedId >= 0) {
      this.armedId = -1;
      if (!commit) { this.tabMenu(-1, 0); }
    }
    if (this.dragId < 0) { return; }
    if (this.awaitingMove !== -1) {
      if (commit) { return; }
      clearTimeout(this.awaitingMove);
      this.awaitingMove = -1;
    } else {
      this.attachTab(this.dragId, true);
    }
    const from = this.fromIndex;
    const to = this.dropIndex;
    if (commit && from !== to && this.tabs[from]?.id === this.dragId && this.tabs[to]?.id === this.target[to]?.id) {
      // The normal tab model acknowledges moves asynchronously. Keep the gap
      // open until tabsChanged, with a fallback for a rejected move.
      this.getUIContext().animateTo({duration:STRIP_SLIDE_MS, curve:stripCurve}, () => {
        this.dragOffset = (to - from) * this.pitch();
      });
      this.awaitingMove = setTimeout(() => this.endDrag(false), 500);
      this.moveTab(from, to);
      return;
    }
    this.dragId = -1;
    this.dragOffset = 0;
    this.dropIndex = -1;
    this.fromIndex = -1;
  }

  private shift(id: number): number {
    if (this.dragId < 0) { return 0; }
    if (this.dragId === id) { return this.dragOffset * this.axis; }
    const index = this.tabs.findIndex((tab: PhoneTab) => tab.id === id);
    if (index > this.fromIndex && index <= this.dropIndex) { return -this.pitch() * this.axis; }
    if (index < this.fromIndex && index >= this.dropIndex) { return this.pitch() * this.axis; }
    return 0;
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
  tabBackground(id: number) {
    if (this.liftingId === id && this.detached) {
      // The detached nine-patch has 16 dp clear on either side, compared
      // with the 14 dp half-overlap of an attached tab.
      Row().width('calc(100% - 4vp)').height(STRIP_HEIGHT - 2 - this.bottomMargin)
        .position({x:2,y:2}).backgroundColor(this.colors.toolbar).borderRadius(12)
        .hitTestBehavior(HitTestMode.None)
    } else {
      Stack() {
        Path().commands(this.shoulder()).fill(this.colors.toolbar)
          .stroke(Color.Transparent).strokeWidth(0).width(14).height(14)
          .position({left:-14, bottom:0})
        Path().commands(this.shoulder()).fill(this.colors.toolbar)
          .stroke(Color.Transparent).strokeWidth(0).width(14).height(14)
          .scale({x:-1,y:1}).position({right:-14, bottom:0})
      }.width('100%').height(STRIP_HEIGHT - 2 - (this.liftingId === id ? this.bottomMargin : 0))
        .position({x:0,y:2}).backgroundColor(this.colors.toolbar).borderRadius({topLeft:12,topRight:12})
        .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  tab(id: number) {
    Stack({ alignContent: Alignment.Start }) {
      if (this.selected === id || this.dragId === id || this.liftingId === id) {
        this.tabBackground(id)
      } else if (this.tabs[0]?.id !== id && this.tabs[this.selectedIndex + 1]?.id !== id) {
        Divider().vertical(true).height(18).color(this.colors.subtle).opacity(0.4)
      }
      Row() {
        Button({ type: ButtonType.Normal, stateEffect: false }) {
          Row({ space: 8 }) {
            if (this.isHome(this.model(id)) || this.incognito) {
              Image(this.incognito ? $r('app.media.phone_menu_incognito') : $r('app.media.phone_chromium'))
                .width(16).height(16).objectFit(ImageFit.Contain)
                .fillColor(this.incognito ? this.colors.ink : undefined)
            } else {
              StripSiteIcon({ url: this.model(id).url, active: this.selected === id, icons: this.icons, fetch: this.fetchIcon })
            }
            Text(this.title(this.model(id))).layoutWeight(1).maxLines(1).fontSize(13)
              .fontColor(this.colors.ink).textOverflow({overflow:TextOverflow.Ellipsis})
          }.width('100%')
        }.height(38).layoutWeight(1).padding({left:12,right:2}).borderRadius(12)
          .id('phoneStripTab' + id).backgroundColor(Color.Transparent)
          .hoverEffect(HoverEffect.None).draggable(false)
          .onTouch((event: TouchEvent) => this.trackTouch(id, event))
          .priorityGesture(LongPressGesture({duration: 400})
            .onAction(() => this.armDrag(id))
            .onActionEnd(() => { if (this.dragId === id || this.armedId === id) { this.endDrag(true); } })
            .onActionCancel(() => { if (this.dragId === id || this.armedId === id) { this.endDrag(false); } }))
          .accessibilityText((this.model(id).groupName ? this.model(id).groupName + '，' : '') + this.title(this.model(id)))
          .accessibilitySelected(this.selected === id).onClick(() => {
            if (this.blockedClick !== id && this.dragId < 0) { this.activate(id); }
          })
        if (showTabClose(this.pitch(), this.selected === id)) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.phone_strip_close')).width(24).height(24).fillColor(this.colors.ink)
          }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
            .id('phoneStripClose' + id).accessibilityText('关闭标签页，' + this.title(this.model(id)))
            .onClick(() => this.close(id))
        }
      }.width('100%').height(38).padding({right:4}).margin({top:2}).clip(true)
      if (this.model(id).group) {
        Divider().width('100%').strokeWidth(2).color(this.colors.accent)
          .position({x:0, y:STRIP_HEIGHT - 2}).hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height(STRIP_HEIGHT).opacity(this.span(id) > 0 ? 1 : 0)
      .hitTestBehavior(this.live(id) ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel(this.live(id) ? 'auto' : 'no-hide-descendants')
  }

  build() {
    Row() {
      Scroll(this.list) {
        Row() {
          ForEach(this.slots, (slot: StripSlot) => {
            Stack() { this.tab(slot.id) }
              .width(this.span(slot.id)).height(STRIP_HEIGHT).clip(false)
              .translate({x:this.shift(slot.id)})
              .zIndex(this.dragId === slot.id ? 2 : this.selected === slot.id ? 1 : 0)
          }, (slot: StripSlot) => String(slot.id))
        }.padding({left:14,right:14}).height(STRIP_HEIGHT)
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).edgeEffect(EdgeEffect.None)
        .align(Alignment.Start).clip(true).width(this.listWidth()).height(STRIP_HEIGHT)
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.ink)
      }.width(40).height(40).margin({left:2}).padding(0).backgroundColor(Color.Transparent)
        .id('phoneStripNewTab').accessibilityText(this.incognito ? '打开新的无痕式标签页' : '打开新的标签页')
        .onClick(() => this.addTab())
      if (this.hasPrivateTabs) {
        Blank().layoutWeight(1)
        Button({ type: ButtonType.Circle }) {
          Image(this.incognito ? $r('app.media.phone_tabs') : $r('app.media.phone_menu_incognito'))
            .width(24).height(24).fillColor(this.colors.ink)
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
          .id('phoneStripSwitchModel').accessibilityText(this.incognito ? '切换到普通标签页' : '切换到无痕标签页')
          .onClick(() => this.toggleModel())
      }
    }.width('100%').height(STRIP_HEIGHT).padding({right:8}).id('phoneTabStrip')
      .onAreaChange((_old: Area, area: Area) => { this.widthVp = Number(area.width); })
  }
}
