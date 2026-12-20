export interface PhoneDoodle {
  light?: string;
  dark?: string;
  title?: string;
  url?: string;
  animated?: string;
  darkAnimated?: string;
  expires?: number;
}

export interface DoodleReply extends PhoneDoodle {
  request: number;
  status: string;
}

// Match Android LoadingView: skip fast cache hits and avoid flashing a spinner
// for just one frame when the provider finishes just after the delay.
const showDelayMs = 500;
const minVisibleMs = 500;

export class LogoProgress {
  private timer: number = -1;
  private visibleUntil: number = 0;
  private display: (visible: boolean) => void;

  constructor(display: (visible: boolean) => void) {
    this.display = display;
  }

  start(): void {
    this.cancel();
    this.timer = setTimeout(() => {
      this.visibleUntil = Date.now() + minVisibleMs;
      this.display(true);
    }, showDelayMs);
  }

  finish(): void {
    const remaining = this.visibleUntil - Date.now();
    if (remaining <= 0) {
      this.cancel();
      return;
    }
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.cancel(), remaining);
  }

  cancel(): void {
    clearTimeout(this.timer);
    this.timer = -1;
    if (this.visibleUntil) {
      this.visibleUntil = 0;
      this.display(false);
    }
  }
}
