import { CommandType, ConfigData } from '../common/Constants';
import { NativeContext } from '../interface/CommonInterface';

export function scrollWebToTop(context: NativeContext, windowId: string, tabId?: number): void {
  if (!windowId.startsWith(ConfigData.WINDOW_PREFIX)) { return; }
  const widget = windowId.substring(ConfigData.WINDOW_PREFIX.length);
  context.ExecuteCommand(CommandType.kScrollToTop, {
    user_data: tabId === undefined ? widget : widget + '/' + tabId,
    url: '', is_sync: false, is_webapp: false
  });
}

// XComponent has no backToTop attribute. Let ArkUI handle the system gesture
// and window focus on a non-interactive Scroll, without covering the status
// bar or intercepting taps, swipes or keys meant for the browser.
@Component
export struct StatusBarBackToTop {
  onBackToTop: () => void = () => {};
  private scroller: Scroller = new Scroller();
  private returning: boolean = false;

  build() {
    // ArkUI only starts a return animation when the offset is nonzero.
    Scroll(this.scroller) {
      Column().width(1).height(16)
    }.width(1).height(8).position({ x: 0, y: 0 })
      .initialOffset({ yOffset: 8 }).backToTop(true)
      .scrollBar(BarState.Off).enableScrollInteraction(false)
      .focusable(false).hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no-hide-descendants')
      .onWillScroll((_x: number, y: number, _state: ScrollState, source: ScrollSource) => {
        if (!this.returning && y < 0 && source === ScrollSource.OTHER_USER_INPUT) {
          this.returning = true;
          this.onBackToTop();
        }
      })
      .onScrollStop(() => {
        if (!this.returning) { return; }
        this.returning = false;
        this.scroller.scrollTo({ xOffset: 0, yOffset: 8, animation: false });
      })
  }
}
