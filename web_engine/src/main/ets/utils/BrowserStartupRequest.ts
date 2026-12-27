import systemDateTime from '@ohos.systemDateTime';
import { fileIo } from '@kit.CoreFileKit';
import LogUtil from './LogUtil';

// During a rapid restart the previous browser can still be shutting down.
// Probe the non-blocking native lock more frequently only during handoff.
const HANDOFF_MS: number = 1200;
const OWNER_RETRY_MS: number = 400;
// Default sandbox only. Native code remains responsible for resolving
// command-line overrides and acquiring the actual directory lock.
const PROFILE_LOCK: string = '/data/storage/el2/base/files/OHOSBrowserProfile.lock';
const IN_CLOSE_WRITE: number = 0x8;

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
  private static watcher?: fileIo.Watcher;

  // Closing the owner's writable fd is a hint, never proof of ownership.
  // Watch by path only. Opening and closing a second fd after acquisition
  // could release our process's POSIX lock.
  private static watchOwner(): void {
    if (BrowserStartupRequest.watcher) { return; }
    try {
      const watcher: fileIo.Watcher = fileIo.createWatcher(PROFILE_LOCK, IN_CLOSE_WRITE, () => {
        if (BrowserStartupRequest.watcher !== watcher) { return; }
        BrowserStartupRequest.waiting.forEach((request: BrowserStartupRequest) => {
          if (request.timer !== -1 && request.allowWake) {
            request.allowWake = false;
            request.probe(true);
          }
        });
      });
      BrowserStartupRequest.watcher = watcher;
      watcher.start();
    } catch {
      // A missing file, unavailable watcher or missed close leaves the timer intact.
      BrowserStartupRequest.stopWatching();
    }
  }

  private static stopWatching(): void {
    const watcher = BrowserStartupRequest.watcher;
    BrowserStartupRequest.watcher = undefined;
    try { watcher?.stop(); } catch {}
  }

  private static stopIfIdle(): void {
    if (!BrowserStartupRequest.watcher) { return; }
    for (const request of BrowserStartupRequest.waiting.values()) {
      if (request.timer !== -1) { return; }
    }
    BrowserStartupRequest.stopWatching();
  }

  private timer: number = -1;
  private allowWake: boolean = false;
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
    this.probe(false);
  }

  private clearTimer(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  private probe(fromClose: boolean): void {
    if (!fromClose) { this.clearTimer(); }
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
      if (this.busySince >= 0) {
        const elapsed = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP) - this.busySince;
        LogUtil.info('ProfileHandoff', `acquired after ${elapsed} ms, file event=${fromClose}`);
      }
      const notify = this.notify;
      this.cancel();
      notify?.(BrowserStartupState.Ready);
      return;
    }
    // A positive owner PID or -EAGAIN means the directory is still busy.
    // Other failures must always expose the retry UI, even before a frame.
    if (!(result > 0 || result === -11)) {
      this.clearTimer();
      BrowserStartupRequest.stopIfIdle();
      this.busySince = -1;
      this.waitingShown = false;
      this.notify?.(BrowserStartupState.Failed);
      BrowserStartupRequest.revealWindow(this.widget);
      return;
    }
    // A different contender can also close a writable descriptor. Allow
    // just one extra probe per interval and never postpone the next timer.
    if (fromClose) { return; }
    const now = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    if (this.busySince < 0) {
      this.busySince = now;
      BrowserStartupRequest.watchOwner();
      // Close the race between the first failed lock and installing the
      // watch. busySince is already set, so this recheck runs only once.
      if (BrowserStartupRequest.watcher) {
        this.retry();
        return;
      }
    }
    this.allowWake = true;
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
    this.clearTimer();
    if (BrowserStartupRequest.waiting.get(this.widget) === this) {
      BrowserStartupRequest.waiting.delete(this.widget);
    }
    BrowserStartupRequest.stopIfIdle();
    this.busySince = -1;
    this.waitingShown = false;
    this.attempt = undefined;
    this.notify = undefined;
  }

  static cancelWindow(widget: string): void {
    BrowserStartupRequest.waiting.get(widget)?.cancel();
  }
}
