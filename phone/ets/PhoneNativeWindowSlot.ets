import { NodeContent } from '@kit.ArkUI';
import { NodeHandleManager } from 'web_engine/src/main/ets/common/NodeHandleManager';
import Inject from 'web_engine/src/main/ets/common/InjectModule';
import JsBindingUtils from 'web_engine/src/main/ets/utils/JsBindingUtils';
import { ContextType } from 'web_engine/src/main/ets/common/Constants';
import { NativeContext } from 'web_engine/src/main/ets/interface/CommonInterface';

// Mounts the native-created PiP XComponent in this floating window.
@Component
export struct PhoneNativeWindowSlot {
  @Prop windowId: string = '';
  private nativeContext: NativeContext = JsBindingUtils.getNativeContext(ContextType.kMainProcess);
  private nodeHandleManager: NodeHandleManager = Inject.get(NodeHandleManager);
  private nodeContent: NodeContent = new NodeContent();

  aboutToAppear(): void {
    console.info('PhoneNativeWindowSlot attach ' + this.windowId);
    this.nodeHandleManager.addNodeContent(this.windowId, this.nodeContent);
    this.nativeContext.OnAbilityStartedCB(this.windowId);
  }

  aboutToDisappear(): void {
    console.info('PhoneNativeWindowSlot detach ' + this.windowId);
    this.nodeHandleManager.removeNodeContent(this.windowId);
  }

  build() {
    Stack() {
      ContentSlot(this.nodeContent)
    }.width('100%').height('100%').backgroundColor(Color.Black)
  }
}
