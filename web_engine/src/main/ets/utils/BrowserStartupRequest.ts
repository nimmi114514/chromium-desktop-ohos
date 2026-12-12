// One launch request belongs to one window. Keep its original arguments in
// memory until it starts or the user closes the window.
export enum BrowserStartupState {
  Ready,
  WaitingForOwner,
  Failed,
}

export class BrowserStartupRequest {
  private static waiting: Map<string, BrowserStartupRequest> = new Map();
  private timer: number = -1;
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
    if (!this.attempt) {
      return;
    }
    let result = -1;
    try {
      result = this.attempt();
    } catch {
      // A failed native call must leave the original request available to retry.
    }
    if (result === 0) {
      this.notify?.(BrowserStartupState.Ready);
      this.cancel();
    } else if (result > 0 || result === -11) {
      this.notify?.(BrowserStartupState.WaitingForOwner);
      this.timer = setTimeout(() => this.retry(), 400);
    } else {
      this.notify?.(BrowserStartupState.Failed);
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
    this.attempt = undefined;
    this.notify = undefined;
  }

  static cancelWindow(widget: string): void {
    BrowserStartupRequest.waiting.get(widget)?.cancel();
  }
}
