import { display, window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { PhoneNativeWindowSlot } from './PhoneNativeWindowSlot';
import { PhonePipWindowBridge } from 'web_engine/src/main/ets/common/PhonePipWindowBridge';

const CORNER_RADIUS_VP = 16;
const DOCK_LONG_SIDE_VP = 160;
const DOCK_MARGIN_VP = 8;
const DOCK_OPACITY = 0.6;
const DOCK_TRIGGER = 2 / 3;
const EDGE_PEEK_VP = 30;
const MIN_LONG_SIDE_VP = 160;
const DOCK_ANIMATION_MS = 300;
const RELEASE_SETTLE_MS = 48;

interface PhoneFloatRect {
  left: number;
  top: number;
  width: number;
  height: number;
}

function copyRect(rect: PhoneFloatRect): PhoneFloatRect {
  return { left: rect.left, top: rect.top, width: rect.width, height: rect.height };
}

@Entry
@Component
struct PhonePipWindow {
  @StorageLink('phonePipWindowId') windowId: string = '';
  @StorageLink('phoneIncognitoPrivacy') @Watch('onIncognitoPrivacyChanged') private incognito: boolean = false;
  @State private dockedSide: string = '';
  @State private dockInteractive: boolean = false;
  @State private dockOpacity: number = 1;
  @State private widthVp: number = 0;
  @State private heightVp: number = 0;
  private floatWindow: window.Window | undefined = undefined;
  private bridge: PhonePipWindowBridge = PhonePipWindowBridge.getInstance();
  private density: number = 1;
  private screenWidth: number = 0;
  private screenHeight: number = 0;
  private pinchStart: PhoneFloatRect = { left: 0, top: 0, width: 0, height: 0 };
  private pinchSession: number = -1;
  private pinchReady: boolean = false;
  private manualPinching: boolean = false;
  private manualPinchDistance: number = 1;
  private pinchPendingScale: number = 1;
  private pinchUpdates: number = 0;
  private armedSide: string = '';
  private dockPending: boolean = false;
  private releaseTimer: number = -1;
  private expandedRect: PhoneFloatRect | undefined = undefined;
  private lastRect: PhoneFloatRect = { left: 0, top: 0, width: 0, height: 0 };
  private desiredRect: PhoneFloatRect | undefined = undefined;
  private applying: boolean = false;
  private animating: boolean = false;
  private animationTimer: number = -1;
  private animationGeneration: number = 0;
  private privacyRequest: number = 0;
  private dockedTarget: PhoneFloatRect | undefined = undefined;

  aboutToAppear(): void {
    try {
      const target = window.findWindow(this.windowId);
      this.floatWindow = target;
      this.applyWindowPrivacy(this.incognito);
      this.bridge.attach(this.windowId);
      const screen = display.getDefaultDisplaySync();
      this.density = screen.densityPixels > 0 ? screen.densityPixels : 1;
      this.screenWidth = screen.width;
      this.screenHeight = screen.height;
      this.rememberRect(target.getWindowProperties().windowRect);
      target.on('windowRectChange', (option: window.RectChangeOptions): void => {
        this.onNativeRectChange(option);
      });
      console.info('PhonePipWindow ready ' + JSON.stringify(this.lastRect));
    } catch (err) {
      console.error('PhonePipWindow init failed: ' + JSON.stringify(err));
    }
  }

  aboutToDisappear(): void {
    if (this.animationTimer >= 0) { clearInterval(this.animationTimer); this.animationTimer = -1; }
    if (this.releaseTimer >= 0) { clearTimeout(this.releaseTimer); this.releaseTimer = -1; }
    this.animationGeneration++;
    this.animating = false;
    this.bridge.detach(this.windowId);
    this.floatWindow = undefined;
    this.desiredRect = undefined;
  }

  private toPx(valueVp: number): number {
    return Math.round(valueVp * this.density);
  }

  private clamp(value: number, lower: number, upper: number): number {
    return Math.max(lower, Math.min(upper, value));
  }

  private rememberRect(rect: PhoneFloatRect): void {
    this.lastRect = copyRect(rect);
    this.widthVp = rect.width / this.density;
    this.heightVp = rect.height / this.density;
  }

  private liveRect(): PhoneFloatRect {
    try {
      const rect = this.floatWindow?.getWindowProperties().windowRect;
      if (rect) {
        this.rememberRect(rect);
        return copyRect(rect);
      }
    } catch (err) {
      console.warn('PhonePipWindow read rect failed: ' + JSON.stringify(err));
    }
    return copyRect(this.lastRect);
  }

  // One resize/move pair in flight; newer frames replace unsent values.
  private scheduleRect(rect: PhoneFloatRect): void {
    this.desiredRect = {
      left: Math.round(rect.left),
      top: Math.round(rect.top),
      width: Math.round(rect.width),
      height: Math.round(rect.height)
    };
    this.lastRect = copyRect(this.desiredRect);
    this.widthVp = this.lastRect.width / this.density;
    this.heightVp = this.lastRect.height / this.density;
    if (!this.applying) { this.flushRects(); }
  }

  private async flushRects(): Promise<void> {
    this.applying = true;
    try {
      while (this.desiredRect) {
        const next = this.desiredRect;
        this.desiredRect = undefined;
        const target = this.floatWindow;
        if (!target) { break; }
        try {
          await target.resize(next.width, next.height);
          await target.moveWindowTo(next.left, next.top);
        } catch (err) {
          console.warn('PhonePipWindow apply rect failed: ' + JSON.stringify(err));
        }
      }
    } finally {
      this.applying = false;
    }
  }

  private onIncognitoPrivacyChanged(): void {
    this.applyWindowPrivacy(this.incognito);
  }

  private applyWindowPrivacy(enabled: boolean): void {
    const target = this.floatWindow;
    if (!target) { return; }
    const request = ++this.privacyRequest;
    try {
      target.setWindowPrivacyMode(enabled).then(() => {
        if (request === this.privacyRequest) {
          console.info('PhonePipWindow privacy=' + enabled);
        }
      }).catch((err: BusinessError) => {
        if (request === this.privacyRequest) {
          console.warn('PhonePipWindow privacy mode failed: ' + err.code);
        }
      });
    } catch (err) {
      console.warn('PhonePipWindow privacy mode unavailable: ' + JSON.stringify(err));
    }
  }

  onPageShow(): void {
    this.applyWindowPrivacy(this.incognito);
  }

  private waitFrame(milliseconds: number): Promise<void> {
    return new Promise<void>((resolve: () => void): void => {
      setTimeout(() => { resolve(); }, milliseconds);
    });
  }

  private async drainGeometry(): Promise<void> {
    const deadline = Date.now() + 1500;
    while ((this.applying || this.desiredRect) && Date.now() < deadline) {
      await this.waitFrame(8);
    }
  }

  private rectsNear(actual: PhoneFloatRect, expected: PhoneFloatRect): boolean {
    const tolerance = Math.max(8, Math.round(this.density * 2));
    return Math.abs(actual.left - expected.left) <= tolerance &&
      Math.abs(actual.top - expected.top) <= tolerance &&
      Math.abs(actual.width - expected.width) <= tolerance &&
      Math.abs(actual.height - expected.height) <= tolerance;
  }

  private async verifyGeometry(expected: PhoneFloatRect): Promise<boolean> {
    for (let attempt = 0; attempt < 2; attempt++) {
      await this.drainGeometry();
      if (!this.floatWindow) { return false; }
      const actual = this.liveRect();
      if (this.rectsNear(actual, expected)) { return true; }
      console.warn('PhonePipWindow geometry mismatch attempt=' + (attempt + 1) +
        ' expected=' + JSON.stringify(expected) + ' actual=' + JSON.stringify(actual));
      if (attempt === 0) { this.scheduleRect(expected); }
    }
    return false;
  }

  private touchDistance(first: TouchObject, second: TouchObject): number {
    const dx = first.windowX - second.windowX;
    const dy = first.windowY - second.windowY;
    return Math.sqrt(dx * dx + dy * dy);
  }

  private startManualPinch(distance: number): void {
    this.manualPinching = true;
    this.pinchReady = false;
    this.manualPinchDistance = distance > 0 ? distance : 1;
    this.pinchPendingScale = 1;
    this.pinchUpdates = 0;
    const session = this.bridge.beginGesture(this.windowId, PhonePipWindowBridge.PINCH);
    this.pinchSession = session;
    if (session < 0) {
      this.manualPinching = false;
      return;
    }
    this.preparePinchAfterStop(session);
  }

  private async preparePinchAfterStop(session: number): Promise<void> {
    try {
      const target = this.floatWindow;
      if (target) { await target.stopMoving().catch((_err: Error): void => {}); }
    } catch (_err) {
      // No active native drag; ownership is already frozen for PINCH.
    }
    if (!this.manualPinching || !this.bridge.isActive(this.windowId, session)) { return; }
    this.pinchStart = this.liveRect();
    this.pinchReady = true;
    console.info('PhonePipWindow pinch begin ' + JSON.stringify(this.pinchStart) + ' session=' + session);
    this.updatePinch(this.pinchPendingScale);
  }

  private updatePinch(scale: number): void {
    if (scale <= 0) { return; }
    if (!this.pinchReady) {
      this.pinchPendingScale = scale;
      return;
    }
    const start = this.pinchStart;
    if (start.width <= 0 || start.height <= 0) { return; }
    const minLongSide = this.toPx(MIN_LONG_SIDE_VP);
    const minScale = minLongSide / Math.max(start.width, start.height);
    const maxScale = Math.max(minScale, Math.min(this.screenWidth / start.width, this.screenHeight / start.height));
    const applied = this.clamp(scale, minScale, maxScale);
    const width = Math.round(start.width * applied);
    const height = Math.round(start.height * applied);
    const centerX = start.left + start.width / 2;
    const centerY = start.top + start.height / 2;
    const left = this.clamp(Math.round(centerX - width / 2), 0, Math.max(0, this.screenWidth - width));
    const top = this.clamp(Math.round(centerY - height / 2), 0, Math.max(0, this.screenHeight - height));
    const next: PhoneFloatRect = { left: left, top: top, width: width, height: height };
    if (this.pinchUpdates++ % 5 === 0) {
      console.info('PhonePipWindow pinch scale=' + applied.toFixed(3) + ' -> ' + JSON.stringify(next));
    }
    this.scheduleRect(next);
  }

  private finishManualPinch(): void {
    if (!this.manualPinching) { return; }
    this.manualPinching = false;
    this.pinchReady = false;
    const session = this.pinchSession;
    this.pinchSession = -1;
    this.finishPinchSession(session);
  }

  private async finishPinchSession(session: number): Promise<void> {
    await this.drainGeometry();
    if (session < 0 || !this.bridge.isActive(this.windowId, session)) { return; }
    if (this.applying || this.desiredRect) {
      console.warn('PhonePipWindow pinch settle delayed session=' + session);
      setTimeout(() => { this.finishPinchSession(session); }, 16);
      return;
    }
    const rect = this.liveRect();
    this.bridge.finishGesture(this.windowId, session);
    console.info('PhonePipWindow pinch end ' + JSON.stringify(rect) + ' session=' + session);
  }

  private onOverlayTouch(event: TouchEvent): void {
    if (!event) { return; }
    const touches = event.touches;
    if (event.type === TouchType.Cancel) {
      this.finishManualPinch();
      this.releaseNativeDragByTouch();
      return;
    }
    if (event.type === TouchType.Up) {
      if (this.manualPinching && touches.length < 2) { this.finishManualPinch(); }
      if (touches.length > 1) { return; }
      this.releaseNativeDragByTouch();
      return;
    }
    if (!this.dockedSide && !this.armedSide && !this.dockPending &&
      this.bridge.currentOwner(this.windowId) !== PhonePipWindowBridge.RESTORE) {
      if (touches.length >= 2) {
        const distance = this.touchDistance(touches[0], touches[1]);
        if (!this.manualPinching) {
          this.startManualPinch(distance);
        } else if (distance > 0) {
          this.updatePinch(distance / this.manualPinchDistance);
        }
      } else if (this.manualPinching) {
        this.finishManualPinch();
      }
    }
  }

  private releaseNativeDragByTouch(): void {
    if (this.dockedSide || this.dockPending ||
      this.bridge.currentOwner(this.windowId) !== PhonePipWindowBridge.NATIVE_DRAG) { return; }
    const side = this.dragSide(this.liveRect());
    if (side) {
      this.commitArmedDock(side);
      return;
    }
    this.armedSide = '';
    this.dockOpacity = 1;
    this.bridge.finishNativeMove(this.windowId);
  }

  private dragSide(rect: PhoneFloatRect): string {
    const requiredOverflow = rect.width * DOCK_TRIGGER;
    const leftOverflow = Math.max(0, -rect.left);
    const rightOverflow = Math.max(0, rect.left + rect.width - this.screenWidth);
    if (leftOverflow >= requiredOverflow) { return 'left'; }
    if (rightOverflow >= requiredOverflow) { return 'right'; }
    return '';
  }

  // Only native drag rects can arm docking; programmatic echoes are ignored.
  private onNativeRectChange(option: window.RectChangeOptions): void {
    if (this.bridge.currentOwner(this.windowId) !== PhonePipWindowBridge.NATIVE_DRAG) { return; }
    const rect: PhoneFloatRect = {
      left: option.rect.left,
      top: option.rect.top,
      width: option.rect.width,
      height: option.rect.height
    };
    this.rememberRect(rect);
    if (option.reason !== window.RectChangeReason.DRAG && option.reason !== window.RectChangeReason.MOVE) { return; }
    const side = this.dragSide(rect);
    if (side) {
      if (this.armedSide !== side) {
        console.info('PhonePipWindow dock-armed ' + side + ' ' + JSON.stringify(rect));
      }
      this.armedSide = side;
      this.dockOpacity = DOCK_OPACITY;
    } else if (this.armedSide) {
      console.info('PhonePipWindow dock-disarmed ' + JSON.stringify(rect));
      this.armedSide = '';
      this.dockOpacity = 1;
    }
  }

  private commitArmedDock(side: string): void {
    if (this.dockPending || this.dockedSide) { return; }
    this.armedSide = '';
    this.dockPending = true;
    const session = this.bridge.beginGesture(this.windowId, PhonePipWindowBridge.DOCK);
    if (session < 0) {
      this.dockPending = false;
      return;
    }
    console.info('PhonePipWindow dock-release ' + side + ' session=' + session);
    if (this.releaseTimer >= 0) { clearTimeout(this.releaseTimer); }
    this.releaseTimer = setTimeout(() => {
      this.releaseTimer = -1;
      this.beginDockAfterRelease(side, session);
    }, RELEASE_SETTLE_MS);
  }

  private beginDockAfterRelease(side: string, session: number): void {
    if (!this.bridge.isActive(this.windowId, session)) {
      this.dockPending = false;
      return;
    }
    this.dockPending = false;
    this.dockedTarget = undefined;
    const stable = this.liveRect();
    const margin = this.toPx(DOCK_MARGIN_VP);
    const peek = this.toPx(EDGE_PEEK_VP);
    const aspect = stable.width / stable.height;
    const longSide = this.toPx(DOCK_LONG_SIDE_VP);
    let dockWidth = aspect >= 1 ? longSide : Math.round(longSide * aspect);
    let dockHeight = aspect >= 1 ? Math.round(longSide / aspect) : longSide;
    dockWidth = Math.max(1, Math.min(dockWidth, this.screenWidth - margin * 2));
    dockHeight = Math.max(1, Math.min(dockHeight, this.screenHeight - margin * 2));
    const maxSourceTop = Math.max(margin, this.screenHeight - stable.height - margin);
    this.expandedRect = {
      left: side === 'left' ? margin : Math.max(margin, this.screenWidth - stable.width - margin),
      top: this.clamp(stable.top, margin, maxSourceTop),
      width: stable.width,
      height: stable.height
    };
    const targetLeft = side === 'left' ? -(dockWidth - peek) : this.screenWidth - peek;
    const maxDockTop = Math.max(margin, this.screenHeight - dockHeight - margin);
    const targetTop = this.clamp(Math.round(stable.top + stable.height / 2 - dockHeight / 2), margin, maxDockTop);
    const target: PhoneFloatRect = { left: targetLeft, top: targetTop, width: dockWidth, height: dockHeight };
    this.dockedSide = side;
    this.dockInteractive = false;
    console.info('PhonePipWindow docking ' + side + ' stable=' + JSON.stringify(stable) + ' -> ' + JSON.stringify(target));
    this.animateRect(target, DOCK_OPACITY, (verified: boolean): void => {
      this.settleDockTransition(target, side, session, verified);
    });
  }

  private async settleDockTransition(target: PhoneFloatRect, side: string, session: number,
    verified: boolean): Promise<void> {
    if (!this.floatWindow || !this.bridge.isActive(this.windowId, session)) { return; }
    if (verified) {
      this.animating = false;
      this.dockedTarget = copyRect(this.liveRect());
      this.dockInteractive = true;
      console.info('PhonePipWindow docked ' + JSON.stringify(this.dockedTarget) + ' opacity=' + this.dockOpacity);
      return;
    }
    const margin = this.toPx(DOCK_MARGIN_VP);
    const fallback: PhoneFloatRect = {
      left: side === 'left' ? margin : Math.max(margin, this.screenWidth - target.width - margin),
      top: target.top,
      width: target.width,
      height: target.height
    };
    console.warn('PhonePipWindow dock fallback ' + JSON.stringify(fallback));
    this.scheduleRect(fallback);
    const fallbackVerified = await this.verifyGeometry(fallback);
    if (!this.floatWindow || !this.bridge.isActive(this.windowId, session)) { return; }
    if (fallbackVerified) {
      this.animating = false;
      this.dockedTarget = copyRect(this.liveRect());
      this.dockInteractive = true;
      console.warn('PhonePipWindow docked at fallback ' + JSON.stringify(this.dockedTarget));
      return;
    }
    const rollback = this.expandedRect ? copyRect(this.expandedRect) : fallback;
    console.error('PhonePipWindow dock rollback ' + JSON.stringify(rollback));
    this.scheduleRect(rollback);
    const rollbackVerified = await this.verifyGeometry(rollback);
    if (!this.floatWindow || !this.bridge.isActive(this.windowId, session)) { return; }
    this.animating = false;
    this.dockedSide = '';
    this.dockInteractive = false;
    this.dockOpacity = 1;
    this.expandedRect = undefined;
    this.dockedTarget = undefined;
    this.bridge.finishGesture(this.windowId, session);
    console.info('PhonePipWindow rollback complete verified=' + rollbackVerified + ' rect=' + JSON.stringify(this.liveRect()));
  }

  private easeOutQuint(progress: number): number {
    return 1 - Math.pow(1 - progress, 5);
  }

  private animateRect(target: PhoneFloatRect, targetOpacity: number,
    onSettled: (verified: boolean) => void): void {
    if (this.animationTimer >= 0) { clearInterval(this.animationTimer); this.animationTimer = -1; }
    const from = this.liveRect();
    const fromOpacity = this.dockOpacity;
    const started = Date.now();
    const generation = ++this.animationGeneration;
    this.animating = true;
    const tick = (): void => {
      if (!this.floatWindow) {
        if (this.animationTimer >= 0) { clearInterval(this.animationTimer); this.animationTimer = -1; }
        this.animating = false;
        return;
      }
      const progress = Math.min(1, (Date.now() - started) / DOCK_ANIMATION_MS);
      const eased = this.easeOutQuint(progress);
      this.dockOpacity = fromOpacity + (targetOpacity - fromOpacity) * eased;
      this.scheduleRect({
        left: from.left + (target.left - from.left) * eased,
        top: from.top + (target.top - from.top) * eased,
        width: from.width + (target.width - from.width) * eased,
        height: from.height + (target.height - from.height) * eased
      });
      if (progress >= 1) {
        if (this.animationTimer >= 0) { clearInterval(this.animationTimer); this.animationTimer = -1; }
        this.verifyGeometry(target).then((verified: boolean): void => {
          if (generation !== this.animationGeneration || !this.floatWindow) { return; }
          onSettled(verified);
        });
      }
    };
    this.animationTimer = setInterval(tick, 16);
    tick();
  }

  private revealFromDock(): void {
    if (!this.dockedSide || !this.dockInteractive || this.animating || !this.expandedRect) { return; }
    const side = this.dockedSide;
    const target = copyRect(this.expandedRect);
    const session = this.bridge.beginGesture(this.windowId, PhonePipWindowBridge.RESTORE);
    this.dockInteractive = false;
    console.info('PhonePipWindow revealing from ' + side + ' -> ' + JSON.stringify(target) + ' session=' + session);
    this.animateRect(target, 1, (verified: boolean): void => {
      this.settleRevealTransition(side, session, verified);
    });
  }

  private async settleRevealTransition(side: string, session: number, verified: boolean): Promise<void> {
    if (!this.floatWindow || !this.bridge.isActive(this.windowId, session)) { return; }
    if (verified) {
      this.animating = false;
      this.dockedSide = '';
      this.dockInteractive = false;
      this.dockOpacity = 1;
      this.expandedRect = undefined;
      this.dockedTarget = undefined;
      this.bridge.finishGesture(this.windowId, session);
      console.info('PhonePipWindow revealed ' + JSON.stringify(this.liveRect()));
      return;
    }
    console.warn('PhonePipWindow reveal geometry mismatch; returning to dock');
    const docked = this.dockedTarget;
    if (docked) {
      const back = copyRect(docked);
      this.scheduleRect(back);
      const backVerified = await this.verifyGeometry(back);
      if (!this.floatWindow || !this.bridge.isActive(this.windowId, session)) { return; }
      if (backVerified) {
        this.animating = false;
        this.dockedSide = side;
        this.dockInteractive = true;
        this.dockOpacity = DOCK_OPACITY;
        console.warn('PhonePipWindow reveal failed; redocked ' + JSON.stringify(this.liveRect()));
        return;
      }
    }
    this.animating = false;
    this.dockedSide = '';
    this.dockInteractive = false;
    this.dockOpacity = 1;
    this.expandedRect = undefined;
    this.dockedTarget = undefined;
    this.bridge.finishGesture(this.windowId, session);
    console.warn('PhonePipWindow reveal degraded; native controls restored ' + JSON.stringify(this.liveRect()));
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Stack() {
        PhoneNativeWindowSlot({ windowId: this.windowId })
          .width('100%').height('100%').opacity(this.dockOpacity)
      }
      .width('100%').height('100%')
      .borderRadius(CORNER_RADIUS_VP)
      .clip(true)
      .backgroundColor(Color.Transparent)

      Stack()
        .id('phonePipTouchLayer')
        .width('100%').height('100%')
        .backgroundColor('#01000000')
        .hitTestBehavior(HitTestMode.Transparent)
        .zIndex(40)
        .onTouch((event: TouchEvent) => this.onOverlayTouch(event))

      if (this.dockedSide && this.dockInteractive) {
        Stack()
          .id('phonePipDockHit')
          .width('100%').height('100%')
          .backgroundColor('#01000000')
          .zIndex(50)
          .onClick(() => this.revealFromDock())
      }
    }
    .width('100%').height('100%')
    .backgroundColor(Color.Transparent)
  }
}
