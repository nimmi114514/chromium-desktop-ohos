import { previewMemory } from '../pages/PhonePreviewMemory';
import { consumeVaultRequest } from '../pages/PhoneVault';
import { Configuration } from '@ohos.app.ability.Configuration';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { ContinuationAbility } from './ContinuationAbility';
import { expireFiles as expirePhoneFiles, openFile as openPhoneFile } from 'web_engine/src/main/ets/utils/FileOpen';
import { CommandType, ConfigData } from 'web_engine/src/main/ets/common/Constants';
import application from '@ohos.app.ability.application';
import window from '@ohos.window';
import hilog from '@ohos.hilog';

export default class EntryAbility extends ContinuationAbility {
  private files: Promise<void> = Promise.resolve();

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const preloadType = application.getAppPreloadType();
    // windowStageCreated preload starts the UIAbility with launchReason CALL.
    const preloadStart = launchParam.launchReason === AbilityConstant.LaunchReason.CALL;
    hilog.info(0x0000, 'PhonePreload', '%{public}s', 'onCreate launchReason=' + launchParam.launchReason +
      ' preloadType=' + preloadType + ' preloadStart=' + preloadStart);
    const token = want.parameters?.phoneVaultNonce;
    const request = consumeVaultRequest(this.context.cacheDir, typeof token === 'string' ? token : '');
    AppStorage.setOrCreate('phoneVaultRequest', request);
    // A swipe away, upgrade or memory reclamation still restores the active
    // tab normally. After a crash keep the saved tabs dormant for this launch.
    const exit = launchParam.lastExitReason;
    const recover = exit === AbilityConstant.LastExitReason.CPP_CRASH ||
      exit === AbilityConstant.LastExitReason.JS_ERROR || exit === AbilityConstant.LastExitReason.APP_FREEZE;
    AppStorage.setOrCreate('phoneRecoverAfterCrash', recover);
    this.allowEarlyPhoneRestore = !recover && !request && !want.uri && want.parameters?.phoneDownloads !== true &&
      launchParam.launchReason !== AbilityConstant.LaunchReason.CONTINUATION;
    // Never pass an external file URI through the shared shell's command
    // line. Queue it just like a warm launch, after the window is ready.
    const file = launchParam.launchReason !== AbilityConstant.LaunchReason.CONTINUATION &&
      !!want.uri && /^\s*file:/i.test(want.uri);
    const empty: Want = {};
    super.onCreate(file ? empty : want, launchParam);
    if (!request) {
      expirePhoneFiles(this.context.getApplicationContext().tempDir);
      if (file) { super.onNewWant(want, launchParam); }
    }
    // Reset a mission label retained from a previous version after an upgrade.
    super.setWindowTitle('Chromium');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0000, 'PhonePreload', '%{public}s',
      'onWindowStageCreate preloadType=' + application.getAppPreloadType());
    super.onWindowStageCreate(windowStage);
  }

  // One phone mission hosts all tabs. Keep document titles inside the browser.
  setWindowTitle(_title: string): void {}

  protected usesMeasuredSurfaceBounds(): boolean {
    return true;
  }

  protected getContentPath(): string {
    return 'pages/PhoneBrowser';
  }

  // Use the mission lifecycle, not individual pages, tab switches or
  // transient loss of window focus. The native index writes asynchronously.
  private notifyCacheVisibility(visibility: string): void {
    if (!this.xcomponentId.startsWith(ConfigData.WINDOW_PREFIX)) { return; }
    const widget = this.xcomponentId.substring(ConfigData.WINDOW_PREFIX.length);
    this.nativeContext.ExecuteCommand(CommandType.kOpenURL, {
      url: visibility, user_data: widget + '/phoneCacheVisibility', is_webapp: false, is_sync: false
    });
  }

  onMemoryLevel(level: AbilityConstant.MemoryLevel): void {
    previewMemory.notify(level);
  }

  async onDestroy(): Promise<void> {
    previewMemory.setForeground(false);
    previewMemory.reset();
    await super.onDestroy();
  }

  onBackground(): void {
    hilog.info(0x0000, 'PhonePreload', '%{public}s', 'onBackground');
    previewMemory.setForeground(false);
    this.notifyCacheVisibility('background');
    super.onBackground();
  }

  onForeground(): void {
    hilog.info(0x0000, 'PhonePreload', '%{public}s', 'onForeground');
    super.onForeground();
    this.notifyCacheVisibility('foreground');
    previewMemory.setForeground(true);
  }

  onConfigurationUpdate(config: Configuration): void {
    super.onConfigurationUpdate(config);
    if (config.colorMode !== undefined) { AppStorage.setOrCreate('phoneEffectiveColorMode', config.colorMode); }
  }

  protected openContinuation(page: string): void {
    AppStorage.setOrCreate('phoneContinuationUrl', page);
  }

  private async receiveFile(uri: string, type: string): Promise<void> {
    let path = '';
    try {
      path = await openPhoneFile(uri, type, this.context.abilityInfo.bundleName,
        this.context.getApplicationContext().tempDir);
    } catch {
      // The sender can revoke the grant, including while opening the file.
    }
    const pending = AppStorage.get<string[]>('phoneOpenFiles') || [];
    AppStorage.setOrCreate('phoneOpenFiles', pending.concat([path]));
  }

  protected handleNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    if (AppStorage.get<string>('phoneVaultRequest')) { return; }
    if (launchParam.launchReason === AbilityConstant.LaunchReason.CONTINUATION) {
      super.handleNewWant(want, launchParam);
      return;
    }
    if (want.uri && /^file:/i.test(want.uri)) {
      if (want.action === 'ohos.want.action.viewData') {
        const uri = want.uri;
        this.files = this.files.then(() => this.receiveFile(uri, want.type || ''));
      }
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
