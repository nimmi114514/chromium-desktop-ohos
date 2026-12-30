import { FrameCallback } from '@kit.ArkUI';
import { pdfViewManager } from '@kit.PDFKit';

// AndroidX PdfView passes vertical motion straight to OverScroller. Work in
// vp so the density in its physical coefficient cancels out of the velocity.
const pdfFriction = 0.015 * 9.80665 * 39.37 * 160 * 0.84;
const pdfExponent = 1 / (Math.log(0.78) / Math.log(0.9) - 1);

// Android OverScroller.SplineOverScroller and Chromium ui/events/mobile_scroller.cc.
// Sample cubic-bezier(.175,.5,.35,1) at equal time intervals.
function makePdfSpline(): number[] {
  const steps: number[] = [0];
  for (let i = 1; i < 100; i++) {
    let low = 0;
    let high = 1;
    for (let j = 0; j < 16; j++) {
      const t = (low + high) / 2;
      const x = 3 * t * (1 - t) * (0.175 + 0.175 * t) + t * t * t;
      if (x < i / 100) { low = t; } else { high = t; }
    }
    const t = (low + high) / 2;
    steps.push(3 * t * (1 - t) * (0.5 + 0.5 * t) + t * t * t);
  }
  steps.push(1);
  return steps;
}

const pdfSpline = makePdfSpline();

class PdfFling extends FrameCallback {
  private tick: (time: number) => void;

  constructor(tick: (time: number) => void) {
    super();
    this.tick = tick;
  }

  onFrame(time: number): void { this.tick(time / 1e6); }
}

interface PdfMotion {
  time: number;
  y: number;
}

// Fit the recent single-axis touch trace, similarly to Chromium's
// ui/events/velocity_tracker. Never derive speed from a duplicate UP point.
function pdfReleaseSpeed(points: PdfMotion[], now: number): number {
  if (points.length < 2) { return 0; }
  const last = points[points.length - 1];
  if (now - last.time >= 80) { return 0; }
  const dy = points[0].y - last.y;
  const duration = last.time - points[0].time;
  if (duration <= 0) { return 0; }
  let velocity = dy / duration;
  if (points.length >= 3) {
    // Derivative at t=0 of the least-squares quadratic. Center the data on
    // the last sample to avoid using large absolute event timestamps.
    let t1 = 0, t2 = 0, t3 = 0, t4 = 0, y = 0, ty = 0, tty = 0;
    for (const point of points) {
      const t = point.time - last.time;
      const d = last.y - point.y;
      t1 += t;
      t2 += t * t;
      t3 += t * t * t;
      t4 += t * t * t * t;
      y += d;
      ty += t * d;
      tty += t * t * d;
    }
    const n = points.length;
    const a = t2 - t1 * t1 / n;
    const b = t3 - t1 * t2 / n;
    const c = t4 - t2 * t2 / n;
    const det = a * c - b * b;
    if (det > 0) { velocity = ((ty - t1 * y / n) * c - (tty - t2 * y / n) * b) / det; }
  }
  // Coalesced samples can give a very short stroke an extreme terminal
  // speed. Bound the estimate by the observed travel over one 40 ms window.
  if (velocity * dy <= 0) { return 0; }
  return Math.sign(dy) * Math.min(8000, Math.abs(velocity) * 1000, Math.abs(dy) * 1000 / 40);
}

export class PhonePdfScroll {
  private controller: pdfViewManager.PdfController;
  private ui: UIContext;
  private last?: pdfViewManager.ScrollParam;
  private ownsDrag: boolean = false;
  private finger: number = -1;
  private downTime: number = 0;
  private lastY: number = 0;
  private dragging: boolean = false;
  private samples: PdfMotion[] = [];
  private position: number = 0;
  private frame?: PdfFling;

  constructor(controller: pdfViewManager.PdfController, ui: UIContext) {
    this.controller = controller;
    this.ui = ui;
  }

  get tracking(): boolean { return this.ownsDrag && this.finger >= 0; }

  get metrics(): pdfViewManager.ScrollParam | undefined { return this.last; }

  update(scroll: pdfViewManager.ScrollParam): void {
    if (!(scroll.viewWidth > 0 && scroll.viewHeight > 0 && scroll.pdfWidth > 0 &&
      scroll.pdfHeight > 0 && Number.isFinite(scroll.offsetX) && Number.isFinite(scroll.offsetY))) {
      this.cancel(true);
      return;
    }
    const old = this.last;
    if (old && (old.pdfHeight !== scroll.pdfHeight || old.pdfWidth !== scroll.pdfWidth ||
      old.viewWidth !== scroll.viewWidth || old.viewHeight !== scroll.viewHeight)) {
      this.cancel();
    }
    this.last = scroll;
    // A delayed PDFKit callback must not undo movement from a newer frame.
    if (!this.ownsDrag) { this.position = scroll.offsetY * (scroll.pdfHeight - scroll.viewHeight); }
  }

  cancel(clearMetrics: boolean = false): void {
    this.finger = -1;
    this.frame = undefined;
    this.samples = [];
    if (clearMetrics) { this.last = undefined; }
    if (this.ownsDrag) {
      this.ownsDrag = false;
      try { this.controller.enablePageDrag(true, true); } catch (_) {}
    }
  }

  touch(event: TouchEvent, selecting: boolean): void {
    if (event.type === TouchType.Cancel || event.touches.length > 1 || selecting) {
      this.cancel();
      return;
    }
    const now = event.timestamp / 1e6;
    const touch = event.changedTouches[0] || event.touches[0];
    if (event.type === TouchType.Down) {
      this.cancel();
      const s = this.last;
      if (!touch || !s || (event.sourceTool !== SourceTool.Finger && event.sourceTool !== SourceTool.Unknown) ||
        s.pdfHeight <= s.viewHeight || s.pdfWidth > s.viewWidth + 2) { return; }

      // Preserve the right-edge thumb, not the entire rightmost strip.
      const height = this.ui.px2vp(s.viewHeight);
      const fraction = Math.max(0, Math.min(1, this.position / (s.pdfHeight - s.viewHeight)));
      const top = 2 + (height - 52) * fraction;
      if (height > 52 && touch.x >= this.ui.px2vp(s.viewWidth) - 36 &&
        touch.y >= top && touch.y <= top + 48) { return; }
      try { this.controller.enablePageDrag(false, false); } catch (_) { return; }
      this.ownsDrag = true;
      this.finger = touch.id;
      this.downTime = now;
      this.lastY = touch.y;
      this.dragging = false;
      this.sample(now, touch.y);
      return;
    }
    if (this.finger < 0) { return; }
    if (touch && this.finger !== touch.id) { this.cancel(); return; }
    if (event.type === TouchType.Up) {
      this.finger = -1;
      const velocity = this.dragging ? pdfReleaseSpeed(this.samples, now) : 0;
      if (Math.abs(velocity) > 50) { this.fling(now, velocity); } else { this.cancel(); }
      return;
    }
    if (event.type !== TouchType.Move || !touch) { return; }
    if (!this.dragging) {
      // Android GestureDetector leaves long presses to text selection.
      if (now - this.downTime >= 400) { this.cancel(); return; }
      if (Math.abs(this.lastY - touch.y) > 8) { this.dragging = true; }
    }
    this.sample(now, touch.y);
    if (!this.dragging) { return; }
    const dy = this.lastY - touch.y;
    this.lastY = touch.y;
    this.move(this.position + this.ui.vp2px(dy));
  }

  private sample(time: number, y: number): void {
    const last = this.samples[this.samples.length - 1];
    if (last && time - last.time >= 40) { this.samples = []; }
    if (last && time <= last.time) { return; }
    while (this.samples.length && (this.samples.length >= 20 || time - this.samples[0].time > 100)) {
      this.samples.shift();
    }
    this.samples.push({ time, y });
  }

  private move(px: number): boolean {
    const s = this.last;
    if (!s || !this.ownsDrag) { return false; }
    const clamped = Math.max(0, Math.min(px, s.pdfHeight - s.viewHeight));
    if (clamped !== this.position) {
      this.position = clamped;
      try { this.controller.setViewOffset(s.offsetX, clamped / (s.pdfHeight - s.viewHeight), true); }
      catch (_) { this.cancel(true); return false; }
    }
    return px === clamped;
  }

  private fling(start: number, speed: number): void {
    const seconds = Math.pow(0.35 * Math.abs(speed) / pdfFriction, pdfExponent);
    const distance = this.ui.vp2px(0.35 * speed * seconds);
    const origin = this.position;
    const frame: PdfFling = new PdfFling((time: number) => {
      if (this.frame !== frame) { return; }
      const t = Math.max(0, (time - start) / (1000 * seconds));
      const i = Math.floor(100 * t);
      const fraction = i >= 100 ? 1 :
        pdfSpline[i] + (pdfSpline[i + 1] - pdfSpline[i]) * (100 * t - i);
      if (!this.move(origin + distance * fraction) || t >= 1) { this.cancel(); return; }
      if (this.frame === frame) { this.ui.postFrameCallback(frame); }
    });
    this.frame = frame;
    this.ui.postFrameCallback(frame);
  }
}
