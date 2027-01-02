import { NodeContent } from '@kit.ArkUI';
import { WebWindow } from 'web_engine';
import { ConfigData, ContextType } from 'web_engine/src/main/ets/common/Constants';
import Inject from 'web_engine/src/main/ets/common/InjectModule';
import { NodeHandleManager } from 'web_engine/src/main/ets/common/NodeHandleManager';
import JsBindingUtils from 'web_engine/src/main/ets/utils/JsBindingUtils';

export function allocatePrivateWidget(): number {
  return JsBindingUtils.getNativeContext(ContextType.kMainProcess).AllocatePhonePrivateWidget();
}

// Both surfaces stay in the same task. A second WebWindow must not run
// Chromium again or replace the regular Ability's xcomponentId.
@Component
export struct PhonePrivateSurface {
  widget: number = 0;
  useNodes: boolean = false;
  onReady: (widget: number) => void = () => {};
  @Prop @Watch('updateFocus') focusTarget: string = '';
  @LocalStorageLink('xcomponentId') regularWindow: string = '';
  @State private content: NodeContent = new NodeContent();
  private nodes = Inject.get(NodeHandleManager);
  private windowId: string = '';
  private attached: boolean = false;
  private ready: boolean = false;
  private focusTimer: number = -1;

  aboutToAppear(): void {
    this.attached = true;
    this.windowId = ConfigData.WINDOW_PREFIX + this.widget;
    if (this.useNodes) {
      this.nodes.addNodeContent(this.windowId, this.content, true);
      this.surfaceReady();
    }
  }

  aboutToDisappear(): void {
    this.attached = false;
    clearTimeout(this.focusTimer);
    if (this.useNodes) { this.nodes.removeNodeContent(this.windowId); }
    JsBindingUtils.getNativeContext(ContextType.kMainProcess).ReleasePhonePrivateWidget(this.widget);
  }

  private surfaceReady(): void {
    if (!this.attached || this.ready) { return; }
    this.ready = true;
    this.onReady(this.widget);
  }

  private updateFocus(): void {
    // Wait for the panel visibility change before asking ArkUI for focus.
    clearTimeout(this.focusTimer);
    // Hiding or locking the private page does not reveal the regular one.
    // In recents neither surface is eligible for focus.
    if (!this.focusTarget) { return; }
    this.focusTimer = setTimeout(() => {
      if (!this.attached || !this.focusTarget) { return; }
      const regular = this.useNodes ? this.regularWindow : 'xcomponent';
      const target = this.focusTarget === 'private' ? this.windowId : regular;
      if (!target) { return; }
      try {
        this.getUIContext().getFocusController().requestFocus(target);
      } catch (_) {
        // ArkUI can invalidate a focus target before the next lifecycle event.
      }
    }, 0);
  }

  build() {
    Stack() {
      if (this.useNodes) {
        ContentSlot(this.content)
      } else {
        WebWindow({ phoneUi: true, phoneSurfaceId: this.windowId,
          onPhoneSurfaceReady: () => this.surfaceReady() })
      }
    }.width('100%').height('100%')
  }
}
