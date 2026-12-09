import { BrowserStartupState } from '../utils/BrowserStartupRequest';

@Component
export struct BrowserStartupNotice {
  @Prop state: BrowserStartupState;
  retry: () => void = () => {};

  build() {
    Column({ space: 16 }) {
      if (this.state === BrowserStartupState.WaitingForOwner) {
        LoadingProgress().width(32).height(32)
        Text('另一个 Chromium 进程正在使用这份资料。资料释放后，此窗口会继续打开。')
      } else {
        Text('暂时无法打开浏览器资料。')
        Button('重试').onClick(() => this.retry())
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding(24)
    .backgroundColor($r('sys.color.ohos_id_color_background'))
  }
}
