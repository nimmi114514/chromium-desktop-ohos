import { FrameCallback, UIContext, curves } from '@kit.ArkUI';

export class PhoneMotionFrame extends FrameCallback {
  private start: () => void;

  constructor(start: () => void) {
    super();
    this.start = start;
  }

  onFrame(_time: number): void { this.start(); }
}

// Use distinct physical responses for navigation, direct manipulation and small surfaces.
export const settleMotion = curves.responsiveSpringMotion(0.42, 0.86);
// The velocity in an ArkUI interpolating spring is measured in target distances per second.
export function releaseSpring(velocity: number, remaining: number): ICurve {
  if (Math.abs(remaining) < 1) { return curves.responsiveSpringMotion(); }
  return curves.interpolatingSpring(Math.max(-12, Math.min(12, velocity / remaining)), 1, 290, 24);
}

export function resistedDrag(distance: number, limit: number): number {
  return Math.sign(distance) * limit * (1 - Math.exp(-Math.abs(distance) / limit));
}
// Android Hub uses FastOutExtraSlowIn for both directions. Its two cubic
// segments meet at 1/6 of the duration and 40% of the distance.
export const tabTravelDuration = 325;
export const tabToolbarFade = curves.cubicBezierCurve(0.4, 0, 1, 1);
const tabFirstSegment = curves.cubicBezierCurve(0.3, 0, 0.8, 0.15);
const tabLastSegment = curves.cubicBezierCurve(0.05, 0.7, 0.1, 1);
export function animateTabTravel(ui: UIContext, step: (progress: number) => void, finish: () => void): void {
  ui.keyframeAnimateTo({ onFinish: finish }, [
    { duration: 54, curve: tabFirstSegment, event: () => step(0.4) },
    { duration: tabTravelDuration - 54, curve: tabLastSegment, event: () => step(1) }
  ]);
}
const popupSpring = curves.springMotion(0.42, 0.86);

// ArkUI Navigation uses this interpolating spring for stack push and pop.
export const settingsPageSpring = curves.interpolatingSpring(0, 1, 342, 37);

export function pageSpring(opening: boolean): ICurve {
  return opening ? curves.springMotion(0.50, 0.88) : curves.springMotion(0.45, 0.92);
}

export function fadeSurface(): TransitionEffect {
  return TransitionEffect.OPACITY.animation({ duration: 190, curve: Curve.EaseOut });
}

export function menuTransition(bottom: boolean): TransitionEffect {
  const nearButton = bottom ? '98%' : '2%';
  return TransitionEffect.asymmetric(
    TransitionEffect.scale({ x: 0.94, y: 0.94, centerX: '98%', centerY: nearButton })
      .animation({ curve: popupSpring })
      .combine(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut })),
    TransitionEffect.scale({ x: 0.985, y: 0.96, centerX: '98%', centerY: nearButton })
      .combine(TransitionEffect.OPACITY).animation({ duration: 165, curve: Curve.EaseIn }));
}

export function popupTransition(x: string = '50%', y: string = '50%'): TransitionEffect {
  return TransitionEffect.asymmetric(
    TransitionEffect.scale({ x: 0.94, y: 0.94, centerX: x, centerY: y }).animation({ curve: popupSpring })
      .combine(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut })),
    TransitionEffect.scale({ x: 0.94, y: 0.94, centerX: x, centerY: y }).combine(TransitionEffect.OPACITY)
      .animation({ duration: 165, curve: Curve.EaseIn }));
}

export function barTransition(from: number): TransitionEffect {
  return TransitionEffect.translate({ y: from }).animation({ curve: settleMotion })
    .combine(TransitionEffect.OPACITY.animation({ duration: 175, curve: Curve.EaseOut }));
}

// Animate the route's content without recreating its inputs, list or browser surface.
@Component
export struct PhonePaneMotion {
  @Prop @Watch('changed') route: string = '';
  @BuilderParam content: () => void;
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
      ui.animateTo({curve:pageSpring(!back)}, () => {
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
// the stack transition so that the previous one can slide back into view.
@Component
export struct PhoneSheetPages {
  @Prop @Watch('changed') route: string = '';
  @Prop fit: boolean = true;
  @Prop surface: ResourceColor = Color.Transparent;
  @BuilderParam page: (name: string) => void;
  @State private panes: string[] = [];
  @State private previous: string = '';
  @State private returning: boolean = false;
  @State private progress: number = 1;
  private run: number = 0;

  aboutToAppear(): void { this.panes = [this.route]; }
  aboutToDisappear(): void { ++this.run; }

  private changed(): void {
    const from = this.panes.find((pane: string) => pane !== this.previous) || this.panes[0];
    if (!from || from === this.route) { return; }
    this.previous = from;
    this.returning = from.startsWith(this.route + '/');
    this.panes = this.returning ? [this.route, from] : [from, this.route];
    this.progress = 0;
    const run = ++this.run;
    const ui = this.getUIContext();
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (run !== this.run) { return; }
      ui.animateTo({curve:settingsPageSpring, onFinish:() => {
        if (run === this.run) { this.panes = [this.route]; this.previous = ''; }
      }}, () => { this.progress = 1; });
    }));
  }

  private paneOffset(pane: string): string {
    if (this.panes.length < 2) { return '0%'; }
    if (this.returning) { return (pane === this.previous ? 100 * this.progress : -20 * (1 - this.progress)) + '%'; }
    return (pane === this.previous ? -20 * this.progress : 100 * (1 - this.progress)) + '%';
  }

  build() {
    Stack({alignContent:Alignment.TopStart}) {
      ForEach(this.panes, (path: string) => {
        Column() { this.page(path.slice(path.lastIndexOf('/') + 1)) }
          .width('100%').height(this.fit ? 'auto' : '100%').backgroundColor(this.surface)
          .position(path === this.route ? undefined : {x:0,y:0})
          .translate({x:this.paneOffset(path)})
          .hitTestBehavior(path === this.route ? HitTestMode.Default : HitTestMode.None)
          .accessibilityLevel(path === this.route ? 'auto' : 'no-hide-descendants')
      }, (path: string) => path)
    }.width('100%').height(this.fit ? 'auto' : '100%').clip(true)
  }
}

@Component
export struct PhoneSwipeDismiss {
  @BuilderParam content: () => void;
  @Prop enabledSwipe: boolean = true;
  dismiss: () => void = () => {};
  @State private dragOffset: number = 0;
  private widthVp: number = 1;
  private closing: boolean = false;
  private restoreTimer: number = -1;
  private mounted: boolean = false;

  aboutToAppear(): void { this.mounted = true; }
  aboutToDisappear(): void { this.mounted = false; clearTimeout(this.restoreTimer); }

  private release(dx: number, speed: number): void {
    if (this.closing) { return; }
    const distance = Math.abs(dx);
    const close = this.enabledSwipe && (distance >= 144 ||
      (distance >= 16 && Math.abs(speed) > 850 && dx * speed > 0));
    this.closing = close;
    const target = close ? Math.sign(dx) * (this.widthVp + 16) : 0;
    this.getUIContext().animateTo({ curve: releaseSpring(speed, target - this.dragOffset), onFinish: () => {
      if (close && this.closing && this.mounted) {
        this.dismiss();
        // The native close is asynchronous. A removed card must stay offscreen.
        // Restore it only if the same card survives (e.g. a canceled beforeunload).
        this.restoreTimer = setTimeout(() => {
          if (this.mounted) {
            this.closing = false;
            this.getUIContext().animateTo({ curve: settleMotion }, () => { this.dragOffset = 0; });
          }
        }, 900);
      }
    } }, () => { this.dragOffset = target; });
  }

  build() {
    Stack() { this.content() }.width('100%')
      .onAreaChange((_old: Area, area: Area) => { this.widthVp = Math.max(1, Number(area.width)); })
      .translate({ x: this.dragOffset }).opacity(Math.max(0.2, 1 - 0.8 * Math.abs(this.dragOffset) / 144))
      .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 12 })
        .onActionUpdate((e: GestureEvent) => {
          if (this.enabledSwipe && !this.closing) { this.dragOffset = e.offsetX; }
        })
        .onActionEnd((e: GestureEvent) => { if (this.enabledSwipe) { this.release(e.offsetX, e.velocityX); } })
        .onActionCancel(() => { this.release(0, 0); }))
  }
}

@Component
export struct PhoneMessageBanner {
  @BuilderParam content: () => void;
  @Prop @Watch('resetDrag') messageKey: string = '';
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

  aboutToDisappear(): void {
    ++this.run;
    if (this.axis || this.closing) { this.hold(false); }
  }

  private resetDrag(): void {
    ++this.run;
    this.axis = '';
    this.closing = false;
    this.x = this.y = 0;
    this.alpha = 1;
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
    const run = ++this.run;
    this.closing = close;
    this.axis = '';
    if (!close) { this.hold(false); }
    this.getUIContext().animateTo({curve:releaseSpring(speed, target - offset), onFinish: () => {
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
      .accessibilityCustomActions([{name:$r('app.string.phone_dismiss_message'), onAction:() => this.dismiss()}])
      .priorityGesture(PanGesture({fingers:1, direction:this.horizontalOnly ? PanDirection.Horizontal : PanDirection.All, distance:6})
        .onActionStart(() => {
          if (!this.closing) { ++this.run; this.axis = ''; this.hold(true); }
        })
        .onActionUpdate((event: GestureEvent) => this.follow(event))
        .onActionEnd((event: GestureEvent) => {
          this.follow(event);
          this.settle(this.axis === 'x' ? event.velocityX : event.velocityY, false);
        })
        .onActionCancel(() => this.settle(0, true)))
  }
}
