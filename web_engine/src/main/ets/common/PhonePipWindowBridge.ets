// Single geometry owner for a phone PiP floating window.
export class PhonePipWindowBridge {
  static readonly IDLE: string = 'idle';
  static readonly NATIVE_DRAG: string = 'native_drag';
  static readonly PINCH: string = 'pinch';
  static readonly DOCK: string = 'dock';
  static readonly RESTORE: string = 'restore';

  private static readonly instance: PhonePipWindowBridge = new PhonePipWindowBridge();
  private windowId: string = '';
  private owner: string = PhonePipWindowBridge.IDLE;
  private session: number = 0;

  static getInstance(): PhonePipWindowBridge {
    return PhonePipWindowBridge.instance;
  }

  attach(windowId: string): void {
    this.session++;
    this.windowId = windowId;
    this.owner = PhonePipWindowBridge.IDLE;
  }

  detach(windowId: string): void {
    if (this.windowId === windowId) {
      this.session++;
      this.windowId = '';
      this.owner = PhonePipWindowBridge.IDLE;
    }
  }

  currentOwner(windowId: string): string {
    return this.windowId === windowId ? this.owner : PhonePipWindowBridge.IDLE;
  }

  isActive(windowId: string, session: number): boolean {
    return this.windowId === windowId && this.session === session;
  }

  beginGesture(windowId: string, owner: string): number {
    if (this.windowId !== windowId) { return -1; }
    this.session++;
    this.owner = owner;
    return this.session;
  }

  finishGesture(windowId: string, session: number): void {
    if (this.isActive(windowId, session)) {
      this.owner = PhonePipWindowBridge.IDLE;
    }
  }

  // Native drag is allowed only when Chromium already owns it or nobody does.
  allowNativeMove(windowId: string): boolean {
    return this.windowId === windowId &&
      (this.owner === PhonePipWindowBridge.IDLE || this.owner === PhonePipWindowBridge.NATIVE_DRAG);
  }

  finishNativeMove(windowId: string): void {
    if (this.windowId === windowId && this.owner === PhonePipWindowBridge.NATIVE_DRAG) {
      this.owner = PhonePipWindowBridge.IDLE;
    }
  }

  noteNativeMove(windowId: string): boolean {
    if (!this.allowNativeMove(windowId)) { return false; }
    if (this.owner === PhonePipWindowBridge.IDLE) {
      this.owner = PhonePipWindowBridge.NATIVE_DRAG;
    }
    return true;
  }
}
