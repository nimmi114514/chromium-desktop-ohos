import { TabPageBounds } from './PhoneLayout';
import { phoneHaptic } from './PhoneHaptics';
import { FrameCallback, curves } from '@kit.ArkUI';

export class PhoneMotionFrame extends FrameCallback {
  private start: () => void;

  constructor(start: () => void) {
    super();
    this.start = start;
  }

  onFrame(_time: number): void { this.start(); }
}

// Use the settings stack spring for every app-authored transition. Drag
// velocity still decides the destination, not the easing of the release.
export const settingsPageSpring = curves.interpolatingSpring(0, 1, 342, 37);

// interpolatingSpring ignores duration. Sample the same step response over
// its 0.5 s settling interval so ArkWeb can use the Android snap clock too.
export const toolbarSpring = curves.customCurve((fraction: number): number => {
  if (fraction >= 1) { return 1; }
  const t = 0.5 * fraction;
  return 1 - (19 * Math.exp(-18 * t) - 18 * Math.exp(-19 * t));
});

// Android 158 NewForegroundTabAnimationHostView expands a solid home surface,
// selects the new tab under it, then fades the surface. Keep the live page
// underneath until selection, including when its controls are docked below it.
@Component
export struct PhoneForegroundTab {
  page: TabPageBounds = { x: 0, y: 0, width: 0, height: 0, bottomControls: 0 };
  rtl: boolean = false;
  surface: ResourceColor = Color.Transparent;
  select: () => void = () => {};
  finish: () => void = () => {};
  @Prop @Watch('reveal') ready: boolean = false;
  @State private expanded: boolean = false;
  @State private alpha: number = 1;
  private mounted: boolean = false;
  private selected: boolean = false;
  private timeout: number = -1;

  aboutToAppear(): void {
    this.mounted = true;
    const ui = this.getUIContext();
    // Lay out the small rectangle before starting the render-thread transform.
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (!this.mounted) { return; }
      // interpolatingSpring ignores duration and settles long after the
      // surface covers the page. 0.2 + 0.9 * progress reaches 1 at 8/9
      // (about 205 ms with our settings spring). Allow two more frames for
      // the bottom toolbar translation. Finish early if animations are off.
      this.timeout = setTimeout(() => this.selectWhenCovered(), 240);
      ui.animateTo({ curve: settingsPageSpring, onFinish: () => this.selectWhenCovered() },
        () => { this.expanded = true; });
    }));
  }

  private selectWhenCovered(): void {
    if (!this.mounted || this.selected) { return; }
    this.selected = true;
    clearTimeout(this.timeout);
    // A rejected tab request must never leave a blocking layer behind.
    this.timeout = setTimeout(() => this.dismiss(), 1500);
    this.select();
    this.reveal();
  }

  aboutToDisappear(): void {
    this.mounted = false;
    clearTimeout(this.timeout);
  }

  private dismiss(): void {
    if (!this.mounted) { return; }
    this.mounted = false;
    clearTimeout(this.timeout);
    this.finish();
  }

  private reveal(): void {
    if (!this.mounted || !this.selected || !this.ready || !this.alpha) { return; }
    this.getUIContext().animateTo({ curve: settingsPageSpring,
      onFinish: () => this.dismiss() }, () => { this.alpha = 0; });
  }

  // NewTabAnimationUtils uses 20% -> 110%, with a square origin corner.
  // Compensate for the transform so the initial visible radius is 10 vp.
  private radius(): number {
    return this.expanded ? 10 * 0.2 / (1.1 * 1.1) : 10 / 0.2;
  }

  build() {
    Stack() {
      Stack() {
        Column().width('100%').height('100%').backgroundColor(this.surface)
          .borderRadius({
            topLeft: !this.rtl && !this.page.bottomControls ? 0 : this.radius(),
            topRight: this.rtl && !this.page.bottomControls ? 0 : this.radius(),
            bottomLeft: !this.rtl && this.page.bottomControls > 0 ? 0 : this.radius(),
            bottomRight: this.rtl && this.page.bottomControls > 0 ? 0 : this.radius()
          })
          .scale({ x: this.expanded ? 1.1 : 0.2, y: this.expanded ? 1.1 : 0.2,
            centerX: this.rtl ? '100%' : '0%', centerY: this.page.bottomControls > 0 ? '100%' : '0%' })
          .translate({ y: this.expanded ? 0 : -this.page.bottomControls })
      }.width(this.page.width).height(this.page.height + this.page.bottomControls)
        .position({ x: this.page.x, y: this.page.y }).clip(true)
    }.id('phoneForegroundTab').width('100%').height('100%').opacity(this.alpha)
      .hitTestBehavior(this.alpha ? HitTestMode.Block : HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

export function resistedDrag(distance: number, limit: number): number {
  return Math.sign(distance) * limit * (1 - Math.exp(-Math.abs(distance) / limit));
}

export function fadeSurface(): TransitionEffect {
  return TransitionEffect.OPACITY.animation({ curve: settingsPageSpring });
}

// Android's settings search fades in the detail fragment. Only the
// single-column SlidingPaneLayout also slides the detail in from the end.
export function settingsSearchTransition(wide: boolean): TransitionEffect {
  if (wide) { return fadeSurface(); }
  return TransitionEffect.translate({ x: '100%' }).combine(TransitionEffect.OPACITY)
    .animation({ curve: settingsPageSpring });
}

export function menuTransition(bottom: boolean): TransitionEffect {
  const nearButton = bottom ? '98%' : '2%';
  return TransitionEffect.asymmetric(
    TransitionEffect.scale({ x: 0.94, y: 0.94, centerX: '98%', centerY: nearButton })
      .combine(TransitionEffect.OPACITY).animation({ curve: settingsPageSpring }),
    TransitionEffect.scale({ x: 0.985, y: 0.96, centerX: '98%', centerY: nearButton })
      .combine(TransitionEffect.OPACITY).animation({ curve: settingsPageSpring }));
}

export function popupTransition(x: string = '50%', y: string = '50%'): TransitionEffect {
  return TransitionEffect.scale({ x: 0.94, y: 0.94, centerX: x, centerY: y })
    .combine(TransitionEffect.OPACITY).animation({ curve: settingsPageSpring });
}

export function barTransition(from: number): TransitionEffect {
  return TransitionEffect.translate({ y: from }).combine(TransitionEffect.OPACITY)
    .animation({ curve: settingsPageSpring });
}

// The previewer needs a runtime-independent default for every BuilderParam.
// Call sites still supply their own builder, so this never renders.
@Builder
function EmptyContent(): void {}

@Builder
function EmptyPage(_name: string): void {}

// EdgeEffect.dampStretchVector uses the same normalized pull on both axes.
function edgeStretch(pull: number, extent: number): number {
  if (extent <= 0) { return 0; }
  const distance = Math.min(1, Math.abs(pull) / extent);
  return 0.016 * (distance + 1 - Math.exp(-distance * Math.E / 0.33));
}

// Stretch the whole home module, including its rounded background. The
// shortcut strip scrolls normally until it reaches an edge. A single
// resume card and a strip that fits have no scroll travel to subtract.
@Component
export struct PhoneHomeCard {
  @BuilderParam content: () => void = EmptyContent;
  scroller?: Scroller;
  @Prop overflow: boolean = false;
  private startOffset: number = 0;
  @State private stretch: number = 0;
  @State private rightEdge: boolean = false;
  private widthVp: number = 0;

  private drag(distance: number): void {
    if (this.overflow && this.scroller) {
      const offset = this.scroller.offset()?.xOffset;
      if (offset === undefined) { this.release(); return; }
      // Finger travel and content offset have opposite signs. Count only
      // the remaining pull, including a drag that started between edges.
      distance += offset - this.startOffset;
      if (distance > 0 ? offset > 0 : !this.scroller.isAtEnd()) { distance = 0; }
    }
    if (distance !== 0) { this.rightEdge = distance < 0; }
    this.stretch = edgeStretch(distance, this.widthVp);
  }

  private release(): void {
    if (!this.stretch) { return; }
    this.getUIContext().animateTo({ curve: settingsPageSpring }, () => { this.stretch = 0; });
  }

  build() {
    Stack() {
      Column() { this.content() }.width('100%')
        .scale({ x: 1 + this.stretch, y: 1, centerX: this.rightEdge ? '100%' : '0%' })
    }.width('100%')
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => { this.widthVp = Number(size.width); })
      .parallelGesture(PanGesture({ direction: PanDirection.Horizontal, fingers: 1, distance: 8 })
        .onActionStart((event: GestureEvent) => {
          this.startOffset = this.scroller?.offset()?.xOffset ?? 0;
          this.drag(event.offsetX);
        })
        .onActionUpdate((event: GestureEvent) => this.drag(event.offsetX))
        .onActionEnd(() => this.release())
        .onActionCancel(() => this.release()))
  }
}

// Stretch only the viewport's contents. A fixed header, footer or sheet
// handle stays outside this clip. No controller is needed for an empty state.
@Component
export struct PhoneEdgeStretch {
  @BuilderParam content: () => void = EmptyContent;
  scroller?: Scroller;
  @Prop fit: boolean = false;
  @Prop refreshEnabled: boolean = false;
  blocked: () => boolean = () => false;
  private viewport: number = 0;
  private lastY: number = 0;
  private excess: number = 0;
  @State private stretch: number = 0;
  @State private bottomEdge: boolean = false;

  private pull(y: number): void {
    const delta = y - this.lastY;
    this.lastY = y;
    if (!this.viewport || this.blocked()) { this.release(); return; }

    // Only accumulate travel at a real edge. List and Grid can change their
    // extent while dragging (pagination, filtering or recycled rows).
    const offset = this.scroller?.offset();
    const next = this.excess + delta;
    const atEdge = !this.scroller || (offset !== undefined &&
      (next > 0 ? offset.yOffset <= 0 : this.scroller.isAtEnd()));
    if (!atEdge || (next > 0 && this.refreshEnabled)) {
      this.excess = 0;
      this.stretch = 0;
      return;
    }

    this.excess = Math.max(-this.viewport, Math.min(this.viewport, next));
    if (this.excess !== 0) { this.bottomEdge = this.excess < 0; }
    this.stretch = edgeStretch(this.excess, this.viewport);
  }

  private release(): void {
    this.excess = 0;
    if (this.stretch > 0) {
      this.getUIContext().animateTo({ curve: settingsPageSpring }, () => { this.stretch = 0; });
    }
  }

  build() {
    Stack() {
      Column() { this.content() }
        .width('100%').height(this.fit ? 'auto' : '100%')
        .scale({ x: 1, y: 1 + this.stretch, centerY: this.bottomEdge ? '100%' : '0%' })
    }.width('100%').height(this.fit ? 'auto' : '100%').layoutWeight(this.fit ? 0 : 1).clip(true)
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => { this.viewport = Number(size.height); })
      .parallelGesture(PanGesture({ direction: PanDirection.Vertical })
        .onActionStart((event: GestureEvent) => {
          this.lastY = 0;
          this.excess = 0;
          this.pull(event.offsetY);
        })
        .onActionUpdate((event: GestureEvent) => this.pull(event.offsetY))
        .onActionEnd(() => this.release())
        .onActionCancel(() => this.release()))
  }
}

@Component
export struct PhonePageScroll {
  @Prop backToTop: boolean = true;
  @BuilderParam content: () => void = EmptyContent;
  scroller: Scroller = new Scroller();
  @Prop endInset: number = 0;
  @Prop bar: BarState = BarState.Auto;
  didScroll?: ScrollOnScrollCallback;
  @Prop alignment: Alignment = Alignment.Top;
  @Prop fit: boolean = false;
  @Prop refreshEnabled: boolean = false;
  @Prop refreshing: boolean = false;
  refresh: () => void = () => {};
  blocked: () => boolean = () => false;

  @Builder
  scrollContent() {
    Scroll(this.scroller) {
      this.content()
    }.width('100%').height(this.fit ? 'auto' : '100%').align(this.alignment)
      .contentEndOffset(this.endInset).scrollBar(this.bar).edgeEffect(EdgeEffect.None)
      .backToTop(this.backToTop)
      .onDidScroll(this.didScroll)
  }

  build() {
    PhoneEdgeStretch({ scroller: this.scroller, fit: this.fit, refreshEnabled: this.refreshEnabled,
      blocked: this.blocked }) {
      if (this.refreshEnabled) {
        Refresh({ refreshing: this.refreshing }) {
          this.scrollContent()
        }.width('100%').height('100%').onRefreshing(() => { phoneHaptic('light'); this.refresh(); })
      } else {
        this.scrollContent()
      }
    }
  }
}

// Animate the route's content without recreating its inputs, list or browser surface.
@Component
export struct PhonePaneMotion {
  @Prop @Watch('changed') route: string = '';
  @BuilderParam content: () => void = EmptyContent;
  @Prop fit: boolean = false;
  @Prop insetTop: number = 0;
  @Prop surface: ResourceColor = Color.Transparent;
  @State private dragOffset: number = 0;
  @State private alpha: number = 1;
  private previous: string = '';
  private routeRun: number = 0;

  aboutToAppear(): void { this.previous = this.route; }
  aboutToDisappear(): void { ++this.routeRun; }

  private changed(): void {
    if (this.route === this.previous) { return; }
    const back = this.previous.startsWith(this.route + '/');
    this.previous = this.route;
    this.dragOffset = back ? -32 : 48;
    this.alpha = 0.88;
    const ui = this.getUIContext();
    const run = ++this.routeRun;
    // A route change is delivered during layout. Present its initial offset
    // before animating, even if the destination list has already been built.
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.routeRun) { return; }
      ui.animateTo({curve:settingsPageSpring}, () => {
        this.dragOffset = 0;
        this.alpha = 1;
      });
    }));
  }

  build() {
    Column() { this.content() }
      .width('100%').height(this.fit ? 'auto' : '100%')
      .padding({top:this.insetTop}).backgroundColor(this.surface)
      .translate({ x: this.dragOffset }).opacity(this.alpha)
  }
}

// A fit-content sheet measures its active pane. Keep both panes mounted during
// the stack transition, but drive the container from the destination's own
// measured height so shrinking starts with the route change rather than after
// the outgoing pane is removed.
@Component
export struct PhoneSheetPages {
  @Prop @Watch('changed') route: string = '';
  @Prop fit: boolean = true;
  @Prop crossfade: boolean = false;
  @Prop surface: ResourceColor = Color.Transparent;
  @BuilderParam page: (name: string) => void = EmptyPage;
  @State private panes: string[] = [];
  @State private previous: string = '';
  @State private returning: boolean = false;
  @State private progress: number = 1;
  // Non-zero only while a measured height transition is in flight.
  @State private paneHeight: number = 0;
  private heights: Map<string, number> = new Map();
  private heightPending: string = '';
  private run: number = 0;

  aboutToAppear(): void { this.panes = [this.route]; }
  aboutToDisappear(): void { ++this.run; }

  private recordPaneHeight(path: string, area: Area): void {
    if (!this.fit || path !== this.route) { return; }
    const height = Number(area.height);
    if (height <= 0) { return; }
    // During an animated height the active pane is constrained by the
    // in-flight value. Only record natural heights while the sheet is auto-sized.
    if (this.paneHeight > 0) { return; }
    this.heights.set(path, height);
    if (this.heightPending !== path) { return; }
    this.heightPending = '';
    const run = this.run;
    this.getUIContext().postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.run || this.paneHeight > 0 || this.route !== path) { return; }
      this.getUIContext().animateTo({curve: settingsPageSpring}, () => { this.paneHeight = height; });
    }));
  }

  private paneHeightFor(path: string): Length {
    if (!this.fit) { return '100%'; }
    if (path === this.route) { return 'auto'; }
    const saved = this.heights.get(path);
    return saved !== undefined && saved > 0 ? saved : 'auto';
  }

  private changed(): void {
    const from = this.panes.find((pane: string) => pane !== this.previous) || this.panes[0];
    if (!from || from === this.route) { return; }
    this.previous = from;
    this.returning = from.startsWith(this.route + '/');
    this.panes = this.returning ? [this.route, from] : [from, this.route];
    this.progress = 0;
    this.heightPending = '';
    const target = this.fit ? this.heights.get(this.route) : undefined;
    if (this.fit) {
      if (target !== undefined && target > 0) {
        // Start from the currently visible height. The first frame renders
        // the new pane at its old position, then height and offset share a spring.
        if (this.paneHeight <= 0) {
          const current = this.heights.get(from);
          if (current !== undefined && current > 0) { this.paneHeight = current; }
        }
      } else {
        // A pane's first visit has no stored height. Let FIT_CONTENT measure
        // it once; recordPaneHeight then animates to that natural height.
        this.paneHeight = 0;
        this.heightPending = this.route;
      }
    }
    const run = ++this.run;
    const targetHeight = target ?? 0;
    const ui = this.getUIContext();
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.run) { return; }
      ui.animateTo({curve:settingsPageSpring, onFinish:() => {
        if (run !== this.run) { return; }
        this.panes = [this.route];
        this.previous = '';
        this.heightPending = '';
        this.paneHeight = 0;
      }}, () => {
        this.progress = 1;
        if (this.fit && targetHeight > 0) { this.paneHeight = targetHeight; }
      });
    }));
  }

  private paneOffset(pane: string): string {
    if (this.panes.length < 2) { return '0%'; }
    if (this.crossfade) {
      // Android's PrivacyGuidePageTransformer cancels 85% of the pager's travel.
      const distance = this.returning ? -15 : 15;
      return distance * (pane === this.previous ? -this.progress : 1 - this.progress) + '%';
    }
    if (this.returning) { return (pane === this.previous ? 100 * this.progress : -20 * (1 - this.progress)) + '%'; }
    return (pane === this.previous ? -20 * this.progress : 100 * (1 - this.progress)) + '%';
  }

  build() {
    Stack({alignContent:Alignment.TopStart}) {
      ForEach(this.panes, (path: string) => {
        Column() { this.page(path.slice(path.lastIndexOf('/') + 1)) }
          .width('100%').height(this.paneHeightFor(path)).backgroundColor(this.surface)
          .onAreaChange((_previous: Area, area: Area) => this.recordPaneHeight(path, area))
          .position(path === this.route ? undefined : {x:0,y:0})
          .translate({x:this.paneOffset(path)})
          .opacity(!this.crossfade || this.panes.length < 2 ? 1 :
            (path === this.previous ? 1 - this.progress : this.progress))
          .hitTestBehavior(path === this.route ? HitTestMode.Default : HitTestMode.None)
          .accessibilityLevel(path === this.route ? 'auto' : 'no-hide-descendants')
      }, (path: string) => path)
    }.width('100%').height(this.fit ? (this.paneHeight > 0 ? this.paneHeight : 'auto') : '100%').clip(true)
  }
}

@Component
export struct PhoneSwipeDismiss {
  @BuilderParam content: () => void = EmptyContent;
  @Prop enabledSwipe: boolean = true;
  dismiss: () => void = () => {};
  @State private dragOffset: number = 0;
  @State private fading: boolean = false;
  private widthVp: number = 1;
  private closing: boolean = false;
  private crossed: boolean = false;
  private closeTimer: number = -1;
  private restoreTimer: number = -1;
  private mounted: boolean = false;

  aboutToAppear(): void { this.mounted = true; }
  aboutToDisappear(): void {
    this.mounted = false;
    clearTimeout(this.closeTimer);
    clearTimeout(this.restoreTimer);
  }

  private commitDismiss(): void {
    if (!this.mounted || !this.closing || this.closeTimer === -1) { return; }
    clearTimeout(this.closeTimer);
    this.closeTimer = -1;
    // Only restore a card that survives an asynchronous close (e.g. a veto).
    this.restoreTimer = setTimeout(() => {
      if (!this.mounted) { return; }
      this.closing = false;
      this.getUIContext().animateTo({curve:settingsPageSpring}, () => {
        this.dragOffset = 0;
        this.fading = false;
      });
    }, 900);
    this.dismiss();
  }

  private release(dx: number, speed: number): void {
    if (this.closing) { return; }
    const distance = Math.abs(dx);
    const close = this.enabledSwipe && (distance >= 144 ||
      (distance >= 16 && Math.abs(speed) > 850 && dx * speed > 0));
    this.crossed = false;
    this.closing = close;
    const travel = Math.max(this.widthVp + 16, distance);
    // TabListItemAnimator gives a removal 200 ms. The spring settles much
    // later, so don't stall the next tile while the card is already gone.
    if (close) {
      this.closeTimer = setTimeout(() => this.commitDismiss(),
        Math.min(200, Math.ceil(1000 * (travel - distance) / Math.max(1, Math.abs(speed)))));
    }
    this.getUIContext().animateTo({ curve: settingsPageSpring,
      onFinish: () => { if (close) { this.commitDismiss(); } } }, () => {
      this.dragOffset = close ? Math.sign(dx) * travel : 0;
      this.fading = close;
    });
  }

  build() {
    Stack() { this.content() }.width('100%')
      .onAreaChange((_old: Area, area: Area) => { this.widthVp = Math.max(1, Number(area.width)); })
      .translate({ x: this.dragOffset }).opacity(this.fading ? 0 : Math.max(0.2, 1 - 0.8 * Math.abs(this.dragOffset) / 144))
      // Let the enclosing Grid win horizontal drags after a long press.
      .onGestureJudgeBegin((info: GestureInfo) => info.type === GestureControl.GestureType.PAN_GESTURE &&
        (!this.enabledSwipe || this.closing) ? GestureJudgeResult.REJECT : GestureJudgeResult.CONTINUE)
      .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionUpdate((e: GestureEvent) => {
          if (!this.enabledSwipe || this.closing) { return; }
          this.dragOffset = e.offsetX;
          const crossed = Math.abs(e.offsetX) >= 144;
          if (crossed && !this.crossed) { phoneHaptic('light'); }
          this.crossed = crossed;
        })
        .onActionEnd((e: GestureEvent) => this.release(e.offsetX, e.velocityX))
        .onActionCancel(() => { this.release(0, 0); }))
  }
}

@Component
export struct PhoneMessageBanner {
  @BuilderParam content: () => void = EmptyContent;
  @Prop @Watch('resetDrag') messageKey: string = '';
  // Zero pauses a top message. Bottom snackbars own their undo deadlines.
  @Prop @Watch('restartTimer') timeoutMs: number = 0;
  @Prop atBottom: boolean = false;
  @Prop horizontalOnly: boolean = false;
  dismiss: () => void = () => {};
  hold: (dragging: boolean) => void = () => {};
  @State private x: number = 0;
  @State private y: number = 0;
  @State private alpha: number = 1;
  private widthVp: number = 1;
  private heightVp: number = 1;
  private axis: string = '';
  private closing: boolean = false;
  private run: number = 0;
  private pressed: boolean = false;
  private timer: number = -1;

  aboutToAppear(): void {
    this.restartTimer();
  }

  aboutToDisappear(): void {
    ++this.run;
    this.stopTimer();
    if (this.axis || this.closing) { this.hold(false); }
  }

  private stopTimer(): void {
    if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; }
  }

  private restartTimer(): void {
    this.stopTimer();
    if (!this.timeoutMs) { this.pressed = false; return; }
    if (this.pressed || this.closing || this.axis) { return; }
    const run = this.run;
    this.timer = setTimeout(() => {
      if (run !== this.run || !this.timeoutMs || this.pressed || this.closing) { return; }
      this.timer = -1;
      this.animateRelease(false, -(this.heightVp + 12), true);
    }, this.timeoutMs);
  }

  private touchMessage(type: TouchType): void {
    if (!this.timeoutMs || this.closing) { return; }
    if (type === TouchType.Down) {
      this.pressed = true;
      this.stopTimer();
    } else if (type === TouchType.Up || type === TouchType.Cancel) {
      this.pressed = false;
      this.restartTimer();
    }
  }

  private resetDrag(): void {
    ++this.run;
    this.axis = '';
    this.closing = false;
    this.x = this.y = 0;
    this.alpha = 1;
    this.restartTimer();
  }

  private follow(event: GestureEvent): void {
    if (this.closing) { return; }
    if (!this.axis) {
      this.axis = this.horizontalOnly || Math.abs(event.offsetX) > Math.abs(event.offsetY) ? 'x' : 'y';
    }
    if (this.axis === 'x') {
      this.x = Math.max(-this.widthVp, Math.min(this.widthVp, event.offsetX));
      this.alpha = this.horizontalOnly ? 1 : 1 - Math.abs(this.x) / this.widthVp;
    } else {
      const outward = this.atBottom ? event.offsetY : -event.offsetY;
      this.y = Math.min(this.heightVp, Math.max(0, outward)) * (this.atBottom ? 1 : -1);
      this.alpha = 1 - 0.5 * Math.abs(this.y) / this.heightVp;
    }
  }

  private settle(speed: number, cancelled: boolean): void {
    if (this.closing) { return; }
    const horizontal = this.axis === 'x';
    const offset = horizontal ? this.x : this.y;
    const fling = Math.abs(speed) >= 650;
    const far = Math.abs(offset) >= (horizontal ? 10 : 16);
    const close = !cancelled && (this.horizontalOnly ? Math.abs(offset) >= 16 :
      (fling ? offset * speed > 0 && (!horizontal || far) : far));
    const extent = horizontal ? this.widthVp : this.heightVp;
    const target = close ? Math.sign(offset) * (extent + 12) : 0;
    this.animateRelease(horizontal, target, close);
  }

  private animateRelease(horizontal: boolean, target: number, close: boolean): void {
    const run = ++this.run;
    this.closing = close;
    this.axis = '';
    this.stopTimer();
    if (!close) { this.hold(false); this.restartTimer(); }
    this.getUIContext().animateTo({curve:settingsPageSpring, onFinish: () => {
      if (run !== this.run) { return; }
      if (close) { this.closing = false; this.dismiss(); }
    }}, () => {
      this.x = horizontal ? target : 0;
      this.y = horizontal ? 0 : target;
      this.alpha = close ? 0 : 1;
    });
  }

  build() {
    Stack() { this.content() }
      .width('100%')
      .onAreaChange((_old: Area, area: Area) => {
        this.widthVp = Math.max(1, Number(area.width));
        this.heightVp = Math.max(1, Number(area.height));
      })
      .translate({x:this.x, y:this.y}).opacity(this.alpha)
      .onTouch((event: TouchEvent) => this.touchMessage(event.type))
      .accessibilityCustomActions([{name:$r('app.string.phone_dismiss_message'), onAction:() => this.dismiss()}])
      .priorityGesture(PanGesture({fingers:1, direction:this.horizontalOnly ? PanDirection.Horizontal : PanDirection.All, distance:6})
        .onActionStart(() => {
          if (!this.closing) { ++this.run; this.axis = ''; this.stopTimer(); this.hold(true); }
        })
        .onActionUpdate((event: GestureEvent) => this.follow(event))
        .onActionEnd((event: GestureEvent) => {
          this.follow(event);
          this.settle(this.axis === 'x' ? event.velocityX : event.velocityY, false);
        })
        .onActionCancel(() => this.settle(0, true)))
  }
}
