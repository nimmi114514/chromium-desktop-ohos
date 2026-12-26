import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import systemDateTime from '@ohos.systemDateTime';
import { hidebug } from '@kit.PerformanceAnalysisKit';

// The Android MemoryPressureMonitor revisits pressure every minute while
// foregrounded. OHOS reports pressure but exposes no matching "normal" level.
// Only a real notification can arm this gate, never a RAM percentage.
const pollMs: number = 60000;

export class PhonePreviewMemory {
  private notifiedAt: number = -1;
  private availableAtNotice: number = 0;
  private foreground: boolean = false;
  private timer: number = -1;

  private availableKb(): number {
    try {
      return Number(hidebug.getSystemMemInfo().availableMem);
    } catch {
      return 0;
    }
  }

  notify(level: AbilityConstant.MemoryLevel): void {
    // UI_HIDDEN and background LRU changes are not system RAM warnings.
    if (level !== AbilityConstant.MemoryLevel.MEMORY_LEVEL_MODERATE &&
        level !== AbilityConstant.MemoryLevel.MEMORY_LEVEL_LOW &&
        level !== AbilityConstant.MemoryLevel.MEMORY_LEVEL_CRITICAL) { return; }
    this.notifiedAt = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
    this.availableAtNotice = this.availableKb();
    this.schedule();
  }

  setForeground(visible: boolean): void {
    this.foreground = visible;
    if (!visible) {
      this.cancel();
    } else if (this.blocksCapture()) {
      this.schedule();
    }
  }

  blocksCapture(): boolean {
    if (this.notifiedAt < 0) { return false; }
    const age = systemDateTime.getUptime(systemDateTime.TimeType.STARTUP) - this.notifiedAt;
    const current = this.availableKb();
    // MemAvailable is only a proxy for recovery. Ignore small fluctuations,
    // and never hold an unconfirmed event past two polling intervals.
    const measured = this.availableAtNotice > 0 && current > 0;
    if (age < 0 || age >= (measured ? 2 : 1) * pollMs ||
        (measured && current > this.availableAtNotice * 1.05)) {
      this.reset();
      return false;
    }
    return true;
  }

  reset(): void {
    this.cancel();
    this.notifiedAt = -1;
    this.availableAtNotice = 0;
  }

  private cancel(): void {
    clearTimeout(this.timer);
    this.timer = -1;
  }

  private schedule(): void {
    if (!this.foreground || this.timer !== -1) { return; }
    this.timer = setTimeout(() => {
      this.timer = -1;
      if (this.blocksCapture()) { this.schedule(); }
    }, pollMs);
  }
}

export const previewMemory = new PhonePreviewMemory();
