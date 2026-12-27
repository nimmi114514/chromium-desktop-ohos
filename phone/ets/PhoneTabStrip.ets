import { phoneHaptic } from './PhoneHaptics';
import { groupColorHex } from './PhoneGroupDialogs';
import { curves } from '@kit.ArkUI';
import { i18n } from '@kit.LocalizationKit';
import { PhoneColors } from './PhoneThemeColors';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { STRIP_HEIGHT, StripSlot, showTabClose, stripEdgeVelocity, stripMotion, stripTabWidth } from './PhoneLayout';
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

// StripLayoutGroupTitle: a 24..156 dp label has 8 dp text padding
// on both sides, 13/9 margins and a 4 dp overlap with the previous tab.
interface StripHeader {
  id: number;
  first: number;
  group: string;
  title: string;
  count: number;
  color: number;
  width: number;
  collapsed: boolean;
}

function headerWidth(textWidth: number, collapsed: boolean): number {
  return Math.max(24, Math.min(156, textWidth + 17)) + (collapsed ? 22 : 18);
}

// StripLayoutUtils.calculateBottomIndicatorWidth. Our header slot already
// excludes 4 vp of overlap. The line begins at the chip and ends 12 vp
// before the far edge. During collapse it shrinks to the chip, then hides.
function indicatorWidth(header: number, members: number, inset: number, collapsed: boolean): number {
  const chip = Math.max(0, header - 2 * inset);
  return members > 0 ? Math.max(chip, header + members - 11 - 12) : collapsed ? 0 : chip;
}

// Left cap of Android's tab_group_outline.9. Coordinates are in vp until
// the Path boundary. The top radius is 14 outside / 12 inside, and the
// reversed lower corner meets the two-vp indicator at y=38..40.
function outlineCap(px: number): string {
  return 'M0 ' + 38*px + ' A' + 10*px + ' ' + 10*px + ' 0 0 0 ' + 10*px + ' ' + 28*px +
    ' V' + 16*px + ' A' + 14*px + ' ' + 14*px + ' 0 0 1 ' + 24*px + ' ' + 2*px +
    ' H' + 26*px + ' V' + 4*px + ' H' + 24*px +
    ' A' + 12*px + ' ' + 12*px + ' 0 0 0 ' + 12*px + ' ' + 16*px +
    ' V' + 28*px + ' A' + 12*px + ' ' + 12*px + ' 0 0 1 0 ' + 40*px + ' Z';
}

// NextTabSelectionUtil prefers expanded neighbours on the right, then left.
function nextExpandedTab(tabs: PhoneTab[], selected: number, hidden: Set<string>): number {
  const at = tabs.findIndex((tab: PhoneTab) => tab.id === selected);
  if (at < 0) { return -1; }
  for (let i = at + 1; i < tabs.length; ++i) {
    if (!hidden.has(tabs[i].group || '')) { return tabs[i].id; }
  }
  for (let i = at - 1; i >= 0; --i) {
    if (!hidden.has(tabs[i].group || '')) { return tabs[i].id; }
  }
  return -1;
}

function slotLeft(slots: StripSlot[], id: number): number {
  let x = 0;
  for (const slot of slots) {
    if (slot.id === id) { return x; }
    x += slot.width;
  }
  return x;
}

interface StripBlock {
  ids: number[];
  index: number;
  start: number;
  width: number;
}

// Reorder a header as one block, even while collapsed. In-group drags move
// just the member and never split its neighbours into disconnected runs.
function dragBlocks(tabs: PhoneTab[], headers: StripHeader[], slots: StripSlot[], id: number): StripBlock[] {
  const inner = tabs.find((tab: PhoneTab) => tab.id === id)?.group;
  const result: StripBlock[] = [];
  const indices = new Map<number, number>();
  tabs.forEach((tab: PhoneTab, i: number) => { indices.set(tab.id, i); });
  let start = 0;
  for (const slot of slots) {
    const header = headers.find((h: StripHeader) => h.id === slot.id);
    const index = indices.get(header ? header.first : slot.id);
    if (index === undefined) { return []; }
    const group = tabs[index].group;
    if (!inner && !header && group && result.length) {
      const block = result[result.length - 1];
      block.ids.push(slot.id);
      block.width += slot.width;
    } else if (!inner || (!header && group === inner)) {
      result.push({ ids: [slot.id], index, start, width: slot.width });
    }
    start += slot.width;
  }
  return result;
}

function blockOffset(blocks: StripBlock[], from: number, to: number): number {
  return blocks[to].start - blocks[from].start + (to > from ? blocks[to].width - blocks[from].width : 0);
}

// Same 53% hysteresis as StripLayoutUtils, applied to actual visible widths.
function blockDrop(blocks: StripBlock[], from: number, current: number, dx: number): number {
  let to = from;
  if (dx > 0) {
    while (to + 1 < blocks.length &&
        dx > blockOffset(blocks, from, to) + blocks[to + 1].width * (current > to ? 0.47 : 0.53)) { ++to; }
  } else {
    while (to > 0 && -dx > -blockOffset(blocks, from, to) + blocks[to - 1].width * (current < to ? 0.47 : 0.53)) { --to; }
  }
  return to;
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
  @Prop dark: boolean = false;
  @Link collapsedGroups: string[];
  @State private headers: StripHeader[] = [];
  private nextHeader: number = -2; // -1 is reserved for no gesture, live tabs have nonnegative IDs.
  private blocks: StripBlock[] = [];
  @State private slots: StripSlot[] = [];
  private target: StripSlot[] = [];
  private cache: Map<number, PhoneTab> = new Map();
  private run: number = 0;
  private moving: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetchIcon: (url: string) => void = () => {};
  activate: (id: number) => void = () => {};
  close: (id: number) => void = () => {};
  groupMenu: (id: number, anchor: number) => void = () => {};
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

  private groupKey(group: string): string {
    return (this.incognito ? 'i:' : 'r:') + group;
  }

  private header(id: number): StripHeader | undefined {
    return this.headers.find((h: StripHeader) => h.id === id);
  }

  private groupHeaders(): StripHeader[] {
    const result: StripHeader[] = [];
    const previous = new Map<string, StripHeader>();
    this.headers.forEach((item: StripHeader) => { previous.set(item.group, item); });
    const ui = this.getUIContext();
    for (let i = 0; i < this.tabs.length; ++i) {
      const tab = this.tabs[i];
      const group = tab.group;
      if (!group) { continue; }
      const first = i;
      while (i + 1 < this.tabs.length && this.tabs[i + 1].group === group) { ++i; }
      const count = i - first + 1;
      const title = tab.groupName || count + ' 个标签页';
      const collapsed = this.collapsedGroups.includes(this.groupKey(group));
      const prev = previous.get(group);
      previous.delete(group);
      const width = prev && prev.title === title && prev.collapsed === collapsed ? prev.width :
        headerWidth(ui.px2vp(ui.getMeasureUtils().measureText({ textContent: title, fontSize: 13 })), collapsed);
      result.push({ id: prev ? prev.id : this.nextHeader--, first: tab.id, group, title, count,
        color: tab.groupColor ?? 0, width, collapsed });
    }
    return result;
  }

  private pitch(): number {
    let space = this.space();
    let count = this.tabs.length;
    for (const h of this.headers) {
      space -= h.width;
      if (h.collapsed) { count -= h.count; }
    }
    return stripTabWidth(space, count);
  }

  private layout(): StripSlot[] {
    const headers = this.groupHeaders();
    if (headers.length !== this.headers.length || headers.some((h: StripHeader, i: number) => {
      const old = this.headers[i];
      return old.id !== h.id || old.first !== h.first || old.title !== h.title || old.count !== h.count ||
        old.color !== h.color || old.collapsed !== h.collapsed;
    })) { this.headers = headers; }
    const width = this.pitch();
    const slots: StripSlot[] = [];
    let title = 0;
    for (let i = 0; i < this.tabs.length; ++i) {
      const tab = this.tabs[i];
      const h = headers[title];
      if (h && h.first === tab.id) {
        ++title;
        slots.push({ id: h.id, width: h.width });
        if (h.collapsed) { i += h.count - 1; continue; }
      }
      slots.push({ id: tab.id, width });
    }
    return slots;
  }

  private toggleGroup(id: number): void {
    const h = this.header(id);
    if (!h || this.blockedClick === id || this.dragId !== -1) { return; }
    const key = this.groupKey(h.group);
    this.collapsedGroups = h.collapsed ? this.collapsedGroups.filter((item: string) => item !== key) :
      this.collapsedGroups.concat([key]);
    this.tabsChanged();
    if (!h.collapsed && this.model(this.selected).group === h.group) {
      const hidden = new Set<string>();
      this.headers.forEach((item: StripHeader) => { if (item.collapsed) { hidden.add(item.group); } });
      const next = nextExpandedTab(this.tabs, this.selected, hidden);
      if (next >= 0) { this.activate(next); }
      else { this.addTab(); }
    }
  }

  private expandSelected(): boolean {
    const group = this.tabs.find((tab: PhoneTab) => tab.id === this.selected)?.group;
    if (!group || !this.collapsedGroups.includes(this.groupKey(group))) { return false; }
    this.collapsedGroups = this.collapsedGroups.filter((key: string) => key !== this.groupKey(group));
    return true;
  }

  private span(id: number): number {
    return this.slots.find((slot: StripSlot) => slot.id === id)?.width ?? 0;
  }

  private groupLineWidth(id: number): number {
    const h = this.header(id);
    if (!h) { return 0; }
    const start = this.slots.findIndex((s: StripSlot) => s.id === id);
    if (start < 0) { return 0; }
    let members = 0;
    let hasSlots = false;
    for (let i = start + 1; i < this.slots.length; ++i) {
      const slot = this.slots[i];
      if (slot.id < 0 || this.cache.get(slot.id)?.group !== h.group) { break; }
      members += slot.width;
      hasSlots = true;
    }
    // stripMotion keeps zero-width slots until its spring finishes.
    return indicatorWidth(this.slots[start].width, members, h.collapsed ? 11 : 9, h.collapsed && !hasSlots);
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

  private interactiveTab(id: number): boolean {
    const tab = this.tabs.find((item: PhoneTab) => item.id === id);
    return !!tab && (!tab.group || !this.collapsedGroups.includes(this.groupKey(tab.group)));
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

  aboutToAppear(): void { this.expandSelected(); this.resetLayout(); }
  aboutToDisappear(): void {
    this.endDrag(false);
    ++this.attachmentRun;
    ++this.run;
    ++this.scrollRun;
  }

  private tabsChanged(): void {
    const selected = this.tabs.find((tab: PhoneTab) => tab.id === this.selected);
    if (selected?.group && selected.group !== this.cache.get(this.selected)?.group) { this.expandSelected(); }
    if (this.collapsedGroups.length && this.headers.length) {
      const removed = this.headers.filter((h: StripHeader) => h.collapsed &&
        !this.tabs.some((tab: PhoneTab) => tab.group === h.group)).map((h: StripHeader) => this.groupKey(h.group));
      if (removed.length) { this.collapsedGroups = this.collapsedGroups.filter((key: string) => !removed.includes(key)); }
    }
    if (!this.widthVp || !this.target.length || !this.tabs.length) { this.resetLayout(); return; }
    this.tabs.forEach((tab: PhoneTab) => { this.cache.set(tab.id, tab); });
    const next = this.layout();
    if (next.length === this.target.length &&
        next.every((slot: StripSlot, i: number) => slot.id === this.target[i].id &&
          slot.width === this.target[i].width)) { return; }
    this.endDrag(false);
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

  private selectionChanged(): void {
    if (this.expandSelected()) { this.tabsChanged(); }
    this.reveal(true);
  }

  private reveal(animated: boolean): void {
    const scrollRun = ++this.scrollRun;
    this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
      if (scrollRun !== this.scrollRun || this.dragId !== -1 || this.selectedIndex < 0 || this.selectedIndex >= this.tabs.length ||
          this.space() <= 0) { return; }
      const offset = this.list.currentOffset()?.xOffset ?? 0;
      const index = this.target.findIndex((slot: StripSlot) => slot.id === this.selected);
      if (index < 0) { return; }
      const left = slotLeft(this.target, this.selected);
      const previous = this.target[index - 1];
      const include = previous && previous.id < -1 && previous.width + this.pitch() <= this.space() ? previous.width : 0;
      const x = Math.max(0, Math.min(left - include, Math.max(offset, left + this.pitch() - this.space())));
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
      this.grabX = this.axis > 0 ? event.touches[0].x : this.span(id) - event.touches[0].x;
    }
    if (this.armedId === id) {
      if (event.type === TouchType.Up) { this.armedId = -1; return; }
      if (event.type !== TouchType.Move || !event.touches.length ||
          Math.abs(event.touches[0].windowX - this.touchStart) <= REORDER_THRESHOLD) { return; }
      this.armedId = -1;
      this.dismissDragMenu(id);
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
    const h = this.header(id);
    if ((!h && !this.interactiveTab(id)) || this.dragId !== -1) { return; }
    this.blockedClick = id;
    phoneHaptic();
    this.armedId = id;
    const x = 14 + slotLeft(this.slots, id) + this.span(id) / 2 - (this.list.currentOffset()?.xOffset ?? 0);
    const anchor = this.axis > 0 ? x : this.widthVp - x;
    if (h) { this.groupMenu(h.first, anchor); }
    else { this.tabMenu(id, anchor); }
  }

  private dismissDragMenu(id: number): void {
    if (id < -1) { this.groupMenu(-1, 0); }
    else { this.tabMenu(-1, 0); }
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
    if (this.tabs.length < 2 || this.dragId !== -1) { return; }
    this.blocks = dragBlocks(this.tabs, this.headers, this.target, id);
    const from = this.blocks.findIndex((block: StripBlock) => block.ids.includes(id));
    if (this.blocks.length < 2 || from < 0) { return; }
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
    if (id < -1) { return; }
    this.attachTab(id, false);
    if (this.selected !== id) { this.activate(id); }
  }

  private updateDrag(): void {
    const scroll = this.list.currentOffset()?.xOffset ?? 0;
    const dx = this.pointerDx + scroll - this.startScroll;
    this.dragOffset = Math.max(blockOffset(this.blocks, this.fromIndex, 0),
      Math.min(dx, blockOffset(this.blocks, this.fromIndex, this.blocks.length - 1)));
    const next = blockDrop(this.blocks, this.fromIndex, this.dropIndex, dx);
    if (this.dropIndex !== next) {
      this.getUIContext().animateTo({duration:STRIP_SLIDE_MS, curve:stripCurve}, () => { this.dropIndex = next; });
    }
    const x = this.blocks[this.fromIndex].start + this.grabX + this.pointerDx - this.startScroll;
    const speed = stripEdgeVelocity(x, this.space());
    const max = this.slots.reduce((sum: number, slot: StripSlot) => sum + slot.width, 0) - this.space();
    if (speed === 0 || (speed < 0 ? scroll <= 0 : scroll >= max - 0.5)) {
      this.stopEdgeScroll();
    } else if (this.edgeTimer === -1) {
      this.edgeTime = Date.now();
      this.edgeTimer = setInterval(() => this.scrollDrag(), 16);
    }
  }

  private scrollDrag(): void {
    if (this.dragId === -1) { this.stopEdgeScroll(); return; }
    const now = Date.now();
    const x = this.blocks[this.fromIndex].start + this.grabX + this.pointerDx - this.startScroll;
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
    if (this.armedId !== -1) {
      if (!commit) { this.dismissDragMenu(this.armedId); }
      this.armedId = -1;
    }
    if (this.dragId === -1) { return; }
    if (this.awaitingMove !== -1) {
      if (commit) { return; }
      clearTimeout(this.awaitingMove);
      this.awaitingMove = -1;
    } else if (this.dragId >= 0) {
      this.attachTab(this.dragId, true);
    }
    const from = this.fromIndex;
    const to = this.dropIndex;
    if (commit && from !== to && this.blocks[from] && this.blocks[to]) {
      // The normal tab model acknowledges moves asynchronously. Keep the gap
      // open until tabsChanged, with a fallback for a rejected move.
      this.getUIContext().animateTo({duration:STRIP_SLIDE_MS, curve:stripCurve}, () => {
        this.dragOffset = blockOffset(this.blocks, from, to);
      });
      this.awaitingMove = setTimeout(() => this.endDrag(false), 500);
      this.moveTab(this.blocks[from].index, this.blocks[to].index);
      return;
    }
    this.dragId = -1;
    this.blocks = [];
    this.dragOffset = 0;
    this.dropIndex = -1;
    this.fromIndex = -1;
  }

  private movingBlock(id: number): boolean {
    return this.dragId !== -1 && this.blocks[this.fromIndex].ids.includes(id);
  }

  private shift(id: number): number {
    if (this.dragId === -1) { return 0; }
    if (this.movingBlock(id)) { return this.dragOffset * this.axis; }
    const index = this.blocks.findIndex((block: StripBlock) => block.ids.includes(id));
    if (index < 0) { return 0; }
    const width = this.blocks[this.fromIndex].width * this.axis;
    if (index > this.fromIndex && index <= this.dropIndex) { return -width; }
    if (index < this.fromIndex && index >= this.dropIndex) { return width; }
    return 0;
  }

  private isHome(tab: PhoneTab): boolean {
    return tab.url === 'about:blank#newtab' || tab.url === 'chrome://newtab/' || tab.url === 'chrome://new-tab-page/';
  }

  private title(tab: PhoneTab): string {
    return this.isHome(tab) ? '新标签页' : tab.title || tab.url.replace(/^https?:\/\/(www\.)?/i, '').split('/')[0];
  }

  // Keep the two shoulder arcs fixed while the centre of the folio resizes.
  private shoulder(radius: number): string {
    // Cover the last pixel of the snapped frame at both straight edges.
    const r = Math.ceil(this.getUIContext().vp2px(radius));
    return 'M0 ' + r + ' A' + r + ' ' + r + ' 0 0 0 ' + r + ' 0 V' + r + ' Z';
  }

  private outlined(id: number): boolean {
    return this.selected === id && !!this.model(id).group && !(this.liftingId === id && this.detached);
  }

  private tabTint(id: number): string {
    return groupColorHex(this.model(id).groupColor ?? 0, this.dark || this.incognito);
  }

  @Builder
  groupOutline(id: number) {
    // Stretch only the straight section when adding and closing tabs.
    // Overlap the caps by one vp to avoid fractional-density seams.
    Row().height(2).width('calc(100% - 30vp)').position({ x: 15, y: 2 })
      .backgroundColor(this.tabTint(id)).hitTestBehavior(HitTestMode.None)
    Path().commands(outlineCap(this.getUIContext().vp2px(1))).fill(this.tabTint(id))
      .strokeWidth(0).width(26).height(STRIP_HEIGHT).position({ left: -10, top: 0 })
      .hitTestBehavior(HitTestMode.None)
    Path().commands(outlineCap(this.getUIContext().vp2px(1))).fill(this.tabTint(id))
      .strokeWidth(0).width(26).height(STRIP_HEIGHT).position({ right: -10, top: 0 })
      .scale({ x: -1, y: 1 }).hitTestBehavior(HitTestMode.None)
  }

  @Builder
  tabBackground(id: number, radius: number) {
    if (this.liftingId === id && this.detached) {
      // The detached nine-patch has 16 dp clear on either side, compared
      // with the 14 dp half-overlap of an attached tab.
      Row().width('calc(100% - 4vp)').height(STRIP_HEIGHT - 2 - this.bottomMargin)
        .position({x:2,y:2}).backgroundColor(this.colors.toolbar).borderRadius(12)
        .hitTestBehavior(HitTestMode.None)
    } else {
      Stack() {
        Path().commands(this.shoulder(radius)).fill(this.colors.toolbar)
          .stroke(Color.Transparent).strokeWidth(0).width(radius).height(radius)
          .position({left:-radius, bottom:0})
        Path().commands(this.shoulder(radius)).fill(this.colors.toolbar)
          .stroke(Color.Transparent).strokeWidth(0).width(radius).height(radius)
          .scale({x:-1,y:1}).position({right:-radius, bottom:0})
      }.width('100%').height(STRIP_HEIGHT - 2 - (this.liftingId === id ? this.bottomMargin : 0))
        .position({x:0,y:2}).backgroundColor(this.colors.toolbar).borderRadius({topLeft:12,topRight:12})
        .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  tab(id: number) {
    Stack({ alignContent: Alignment.Start }) {
      if (this.selected === id || this.dragId === id || this.liftingId === id) {
        this.tabBackground(id, this.outlined(id) ? 10 : 14)
        if (this.outlined(id)) { this.groupOutline(id) }
      } else if (this.tabs[0]?.id !== id && this.tabs[this.selectedIndex + 1]?.id !== id &&
          !this.headers.some((h: StripHeader) => h.first === id)) {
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
            if (this.blockedClick !== id && this.dragId === -1) { this.activate(id); }
          })
        if (showTabClose(this.pitch(), this.selected === id)) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.phone_strip_close')).width(24).height(24).fillColor(this.colors.ink)
          }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
            .id('phoneStripClose' + id).accessibilityText('关闭标签页，' + this.title(this.model(id)))
            .onClick(() => this.close(id))
        }
      }.width('100%').height(38).padding({right:4}).margin({top:2}).clip(true)
    }.width('100%').height(STRIP_HEIGHT).opacity(this.span(id) > 0 ? 1 : 0)
      .hitTestBehavior(this.interactiveTab(id) ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel(this.interactiveTab(id) ? 'auto' : 'no-hide-descendants')
  }

  @Builder
  groupTitle(id: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      Button({ type: ButtonType.Normal, stateEffect: false }) {
        Text(this.header(id)?.title || '').fontSize(13).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor(this.dark || this.incognito || this.header(id)?.color === 3 || this.header(id)?.color === 8 ?
            '#202124' : Color.White)
          .textAlign(TextAlign.Center).width('100%').padding({ left: 8, right: 8 })
          .height(STRIP_HEIGHT - 16).borderRadius(9)
          .backgroundColor(groupColorHex(this.header(id)?.color ?? 0, this.dark || this.incognito))
      }.height(STRIP_HEIGHT).width('100%').borderRadius(0)
        .padding({ top: 7, bottom: 9, left: 11, right: this.header(id)?.collapsed ? 11 : 7 })
        .id('phoneStripGroup' + this.header(id)?.first).backgroundColor(Color.Transparent)
        .hoverEffect(HoverEffect.None).draggable(false)
        .onTouch((event: TouchEvent) => this.trackTouch(id, event))
        .priorityGesture(LongPressGesture({ duration: 400 }).onAction(() => this.armDrag(id))
          .onActionEnd(() => { if (this.dragId === id || this.armedId === id) { this.endDrag(true); } })
          .onActionCancel(() => { if (this.dragId === id || this.armedId === id) { this.endDrag(false); } }))
        .accessibilityText((this.header(id)?.title || '') + (this.header(id)?.collapsed ? '，展开标签页组' : '，收起标签页组'))
        .onClick(() => this.toggleGroup(id))
    }.width('100%').height(STRIP_HEIGHT).clip(true)
      .hitTestBehavior(this.header(id) ? HitTestMode.Default : HitTestMode.None)
  }

  build() {
    Row() {
      Scroll(this.list) {
        Row() {
          ForEach(this.slots, (slot: StripSlot) => {
            Stack() {
              if (slot.id < -1) {
                // One continuous line behind the whole group. The opaque
                // selected folio masks it between the two outline caps.
                Row().height(2).width(this.groupLineWidth(slot.id))
                  .backgroundColor(groupColorHex(this.header(slot.id)?.color ?? 0, this.dark || this.incognito))
                  .position({ x: 11, y: STRIP_HEIGHT - 2 }).hitTestBehavior(HitTestMode.None)
                this.groupTitle(slot.id)
              } else { this.tab(slot.id) }
            }.width(this.span(slot.id)).height(STRIP_HEIGHT).clip(false)
              .translate({x:this.shift(slot.id)})
              .zIndex(this.movingBlock(slot.id) ? 2 : this.selected === slot.id ? 1 : 0)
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
