// Chromium 158 cc/input/browser_controls_offset_manager.cc (ScrollBySnap,
// SetupSnapAnimation and ScrollEnd). Distances are in screen vp, independent
// of page zoom. Both the trigger threshold and duration use the same velocity.
interface ScrollSample {
  time: number;
  delta: number;
}

export class PhoneBrowserControls {
  private samples: ScrollSample[] = [];
  private distance: number = 0;
  private hid: boolean = false;
  private tracking: boolean = false;
  private top: number = 0;
  private bottom: number = 0;
  private max: number = 0;
  private y: number = 0;
  hidden: boolean = false;
  animating: boolean = false;
  durationMs: number = 200;

  begin(top: number, bottom: number): void {
    // ScrollBegin skips ResetBaseline while a snap is in progress.
    if (!this.animating) { this.cancel(); }
    this.top = top;
    this.bottom = bottom;
    this.hid = this.animating && this.hidden;
    this.tracking = true;
  }

  cancel(): void {
    this.samples = [];
    this.distance = 0;
    this.hid = false;
    this.tracking = false;
  }

  reset(): void {
    this.cancel();
    this.hidden = false;
    this.animating = false;
    this.y = 0;
  }

  // Unlike the distance since ScrollBegin, velocity loses its history on
  // reversal. ScrollVelocityTracker coalesces samples from the same tick.
  private velocity(): number {
    const n = this.samples.length;
    if (!n) { return 0; }
    const elapsed = n > 1 ? this.samples[n - 1].time - this.samples[0].time : 200;
    let dy = 0;
    for (const sample of this.samples) { dy += sample.delta; }
    return dy / elapsed;
  }

  update(y: number, max: number, delta: number, time: number, inertial: boolean): boolean {
    if (!this.tracking || !Number.isFinite(y) || !Number.isFinite(max) ||
        !Number.isFinite(delta) || !Number.isFinite(time) || max < 0) { return false; }
    this.y = Math.max(0, Math.min(max, y + delta));
    this.max = max;
    // Viewport::ShouldBrowserControlsConsumeScroll.
    if (!delta || (delta > 0 && y + 0.1 >= max)) { return false; }
    this.distance += delta;
    if (this.velocity() * delta < 0) { this.samples = []; }
    while (this.samples.length && time - this.samples[0].time > 200) { this.samples.shift(); }
    const last = this.samples[this.samples.length - 1];
    if (last && last.time >= time) { last.delta += delta; }
    else { this.samples.push({ time, delta }); }
    if (this.samples.length < 2 || (this.hid && delta > 0 && !inertial)) { return false; }
    return this.snap(delta > 0, y, delta, inertial);
  }

  end(y: number, max: number): boolean {
    if (!this.tracking) { return false; }
    this.y = y;
    this.max = max;
    const changed = this.samples.length > 0 && this.snap(this.velocity() >= 0, y, 0, true);
    this.samples = [];
    this.hid = false;
    this.tracking = false;
    return changed;
  }

  private snap(hide: boolean, y: number, delta: number, minimumGap: boolean): boolean {
    if (this.animating || this.hidden === hide || !(this.top || this.bottom)) { return false; }
    const slow = this.slowness();
    const threshold = 6 + 24 * slow;
    if (hide) {
      const gap = minimumGap ? 1.5 : 1.5 + 1.5 * slow;
      if (y <= this.top * gap || y >= this.max - this.bottom * gap || this.distance < threshold) {
        return false;
      }
      this.hid = true;
    } else if (y + delta > this.top / 2 && this.distance > -threshold) {
      return false;
    }
    this.hidden = hide;
    this.durationMs = this.snapDuration(slow);
    this.animating = true;
    return true;
  }

  private slowness(): number {
    const speed = Math.abs(this.velocity());
    return speed ? Math.min(1, (this.top || this.bottom) / (200 * speed)) : 1;
  }

  private snapDuration(slow: number): number {
    // gfx::Tween::IntValueBetween uses 126 buckets with exact boundaries
    // assigned to the lower bucket (nextafter towards zero).
    return 75 + Math.max(0, Math.ceil(Math.fround(slow) * 126) - 1);
  }

  // A fling can reach the top while the hide animation is running.
  finish(): boolean {
    this.animating = false;
    if (!this.hidden || this.y > this.top / 2) { return false; }
    this.hidden = false;
    this.durationMs = this.snapDuration(this.slowness());
    this.animating = true;
    return true;
  }
}
