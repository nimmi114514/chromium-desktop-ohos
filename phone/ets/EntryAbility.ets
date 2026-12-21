import { consumeVaultRequest } from '../pages/PhoneVault';
import { Configuration } from '@ohos.app.ability.Configuration';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { ContinuationAbility } from './ContinuationAbility';
import { CommandType, ConfigData } from 'web_engine/src/main/ets/common/Constants';

export default class EntryAbility extends ContinuationAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const token = want.parameters?.phoneVaultNonce;
    const request = consumeVaultRequest(this.context.cacheDir, typeof token === 'string' ? token : '');
    AppStorage.setOrCreate('phoneVaultRequest', request);
    // A swipe away, upgrade or memory reclamation still restores the active
    // tab normally. After a crash keep the saved tabs dormant for this launch.
    const exit = launchParam.lastExitReason;
    AppStorage.setOrCreate('phoneRecoverAfterCrash', exit === AbilityConstant.LastExitReason.CPP_CRASH ||
      exit === AbilityConstant.LastExitReason.JS_ERROR || exit === AbilityConstant.LastExitReason.APP_FREEZE);
    super.onCreate(want, launchParam);
    // Reset a mission label retained from a previous version after an upgrade.
    super.setWindowTitle('Chromium');
  }

  // One phone mission hosts all tabs. Keep document titles inside the browser.
  setWindowTitle(_title: string): void {}

  protected usesMeasuredSurfaceBounds(): boolean {
    return true;
  }

  protected getContentPath(): string {
    return 'pages/PhoneBrowser';
  }

  onConfigurationUpdate(config: Configuration): void {
    super.onConfigurationUpdate(config);
    if (config.colorMode !== undefined) { AppStorage.setOrCreate('phoneEffectiveColorMode', config.colorMode); }
  }

  protected openContinuation(page: string): void {
    AppStorage.setOrCreate('phoneContinuationUrl', page);
  }

  protected handleNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    if (AppStorage.get<string>('phoneVaultRequest')) { return; }
    if (launchParam.launchReason === AbilityConstant.LaunchReason.CONTINUATION) {
      super.handleNewWant(want, launchParam);
      return;
    }
    if (want.parameters?.phoneDownloads === true) {
      AppStorage.setOrCreate('phoneOpenDownloads', true);
      return;
    }
    if (want.uri && /^https?:\/\//i.test(want.uri)) {
      const widget = this.xcomponentId.substring(ConfigData.WINDOW_PREFIX.length);
      this.nativeContext.ExecuteCommand(CommandType.kOpenURL, {
        url: want.uri, user_data: widget + '/new', is_webapp: false, is_sync: false
      });
    }
  }
}
