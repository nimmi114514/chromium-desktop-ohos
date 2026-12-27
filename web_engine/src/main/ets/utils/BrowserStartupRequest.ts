import systemDateTime from '@ohos.systemDateTime';

// During a rapid restart the previous browser can still be shutting down.
// Probe the non-blocking native lock more frequently only during handoff.
const HANDOFF_MS: number = 1200;
const OWNER_RETRY_MS: number = 400;

// One launch request belongs to one window. Keep its original arguments in
// memory until it starts or the user closes the window.
export enum BrowserStartupState {
  Ready,
  WaitingForOwner,
  Failed,
}

export class BrowserStartupRequest {
  // Only the desktop EntryAbility opts into manual starting-window removal.
  // The first ArkUI frame contains an empty host, not the browser surface.
  private static startingWindows: Map<string, () => void> = new Map();

  static onFirstFrame(widget: string, reveal: () => void): () => void {
    BrowserStartupRequest.startingWindows.set(widget, reveal);
    return () => {
      if (BrowserStartupRequest.startingWindows.get(widget) === reveal) {
        BrowserStartupRequest.startingWindows.delete(widget);
      }
    };
  }

  static revealWindow(widget: string): void {
    const reveal = BrowserStartupRequest.startingWindows.get(widget);
    BrowserStartupRequest.startingWindows.delete(widget);
    reveal?.();
  }

  private static waiting: Map<string, BrowserStartupRequest> = new Map();
  private timer: number = -1;
  private busySince: number = -1;
  private waitingShown: boolean = false;
  private attempt?: () => number;
  private notify?: (state: BrowserStartupState) => void;
  private widget: string = '';

  start(widget: string, attempt: () => number, notify: (state: BrowserStartupState) => void): void {
    this.cancel();
    BrowserStartupRequest.cancelWindow(widget);
    this.widget = widget;
    this.attempt = attempt;
    this.notify = notify;
    BrowserStartupRequest.waiting.set(widget, this);
    this.retry();
  }

  retry(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    const attempt = this.attempt;
    if (!attempt) { return; }
    let result = -1;
    try {
      result = attempt();
    } catch {
      // Keep the original arguments available for a manual retry.
    }
    if (attempt !== this.attempt) { return; }
    if (result === 0) {
      const notify = this.notify;
      this.cancel();
      notify?.(BrowserStartupState.Ready);
      return;
    }
    // A positive owner PID or -EAGAIN means the directory is still busy.
    // Other failures must always expose the retry UI, even before a frame.
    if (!(result > 0 || result === -11)) {
      this.busySince = -1;
      this.waitingShown = false;
      this.notify?.(BrowserStartupState.Failed);
      BrowserStartupRequest.revealWindow(this.widget);
      return;
    }
    const now = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    if (this.busySince < 0) { this.busySince = now; }
    const elapsed = now - this.busySince;
    const delay = elapsed < HANDOFF_MS ?
      Math.min(elapsed < 400 ? 50 : 100, HANDOFF_MS - elapsed) : OWNER_RETRY_MS;
    const timer: number = setTimeout(() => {
      if (this.timer !== timer) { return; }
      this.timer = -1;
      this.retry();
    }, delay);
    this.timer = timer;
    if (elapsed >= HANDOFF_MS && !this.waitingShown) {
      this.waitingShown = true;
      this.notify?.(BrowserStartupState.WaitingForOwner);
      BrowserStartupRequest.revealWindow(this.widget);
    }
  }

  cancel(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    if (BrowserStartupRequest.waiting.get(this.widget) === this) {
      BrowserStartupRequest.waiting.delete(this.widget);
    }
    this.busySince = -1;
    this.waitingShown = false;
    this.attempt = undefined;
    this.notify = undefined;
  }

  static cancelWindow(widget: string): void {
    BrowserStartupRequest.waiting.get(widget)?.cancel();
  }
}
