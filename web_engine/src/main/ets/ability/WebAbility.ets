// Copyright (c) 2024 Huawei Device Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
import { BrowserStartupRequest } from '../utils/BrowserStartupRequest';
import { openFile, expireFiles } from '../utils/FileOpen';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import CheckEmptyUtils from '../utils/CheckEmptyUtils';
import Inject from '../common/InjectModule';
import LogUtil from '../utils/LogUtil';
import window from '@ohos.window';
import Want from '@ohos.app.ability.Want';

import { AbilityManager } from '../common/AbilityManager';
import { AppLifecycleAdapter } from '../adapter/AppLifecycleAdapter';
import { BrowserCloseResponse, CaptionButtonRect, WindowBound, WinLimits, IWebAppInfo, WindowStatus } from '../interface/CommonInterface';
import { BusinessError, deviceInfo, settings } from '@kit.BasicServicesKit';
import { CommandType, ConfigData, kTitleBarHeightVP, WebStatus } from '../common/Constants';
import { Configuration } from '@ohos.app.ability.Configuration';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { DeviceInfoAdapter } from '../adapter/DeviceInfoAdapter';
import { DisplayAdapter } from  '../adapter/DisplayAdapter';
import { PermissionManagerAdapter } from '../adapter/PermissionManagerAdapter';
import { WebBaseAbility } from './WebBaseAbility';
import lazy { GlobalThisHelper } from '../utils/GlobalThisHelper';
import { promptAction } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { kvManager, KVStoreInterface } from '../utils/KVStore';

const TAG: string = 'WebAbility';

export class WebAbility extends WebBaseAbility {
  private captionWindow?: window.Window;
  private topInsetPx: number = 0;
  private appliedDecorHeightVp: number = kTitleBarHeightVP.kDefault;
  private closingBeforeStartup: boolean = false;
  private deferredWants: (() => void)[] = [];
  private wantTimer: number = -1;
  private static filesExpired: boolean = false;
  private files: Promise<void> = Promise.resolve();
  private filesClosed: boolean = false;

  private cancelWaitingStart(): boolean {
    if (!this.closingBeforeStartup && this.nativeContext.hasBrowserMainStarted()) {
      return false;
    }
    this.closingBeforeStartup = true;
    BrowserStartupRequest.cancelWindow(this.xcomponentId);
    this.clearDeferredWants();
    return true;
  }

  private clearDeferredWants(): void {
    if (this.wantTimer !== -1) {
      clearTimeout(this.wantTimer);
      this.wantTimer = -1;
    }
    this.deferredWants = [];
  }

  private deliverDeferredWants(): void {
    this.wantTimer = -1;
    if (this.closingBeforeStartup || this.deferredWants.length === 0) {
      return;
    }
    if (!this.canDeliverWant()) {
      this.wantTimer = setTimeout(() => this.deliverDeferredWants(), 400);
      return;
    }
    const pending = this.deferredWants;
    this.deferredWants = [];
    for (const deliver of pending) {
      deliver();
    }
  }

  private static WINDOW_CLOSE: number = 1000;
  private static SLEEP_INTERVAL_MS = 10;
  private static MAXIMUM_NUM_OF_SLEEP_CYCLES = 250;
  private abilityManager: AbilityManager | undefined = undefined;
  private displayAdapter : DisplayAdapter | undefined = undefined;
  private deviceInfoAdapter: DeviceInfoAdapter | undefined = undefined;
  private appLifecycleAdapter: AppLifecycleAdapter | undefined = undefined;
  private brightnessObserverContext: Context | undefined = undefined;

  private registerDisplayBrightnessObserver() {
    if (deviceInfo.sdkApiVersion < 22 ||
      typeof this.nativeContext.UpdateDisplayBrightnessCB !== 'function') {
      return;
    }
    const context: Context = getContext(this);
    try {
      const registered = settings.registerKeyObserver(context,
        settings.display.SCREEN_BRIGHTNESS_STATUS, settings.domainName.DEVICE_SHARED, () => {
          if (this.brightnessObserverContext !== context) {
            return;
          }
          const value = settings.getValueSync(context, settings.display.SCREEN_BRIGHTNESS_STATUS, '10');
          this.nativeContext.UpdateDisplayBrightnessCB?.(value);
        });
      if (registered) {
        this.brightnessObserverContext = context;
      }
    } catch (error) {
      LogUtil.error(TAG, 'Failed to register display brightness observer');
    }
  }

  private unregisterDisplayBrightnessObserver() {
    const context = this.brightnessObserverContext;
    this.brightnessObserverContext = undefined;
    if (context === undefined) {
      return;
    }
    try {
      settings.unregisterKeyObserver(context, settings.display.SCREEN_BRIGHTNESS_STATUS,
        settings.domainName.DEVICE_SHARED);
    } catch (error) {
      LogUtil.error(TAG, 'Failed to unregister display brightness observer');
    }
  }
 
  onConfigurationUpdate(config: Configuration) {
    this.displayAdapter?.onSystemFontSizeChange(config.fontSizeScale);
  }

  private async getWebappInfo() : Promise<IWebAppInfo | undefined> {
    const appIdPrefix = "--app-id=";
    let key = this.appId.startsWith(appIdPrefix) ? this.appId.substring(appIdPrefix.length) : this.appId;
    if (key.length === 0) {
      return undefined;
    }
    const kvStore: KVStoreInterface | undefined = await kvManager.getKVStore('webapp');
    const webappInfo: string | undefined = await kvStore?.getData(key);
    if (!webappInfo) {
      return Promise.resolve(undefined);
    }
    try {
      return JSON.parse(webappInfo);
    } catch (err) {
      LogUtil.warn(TAG, 'Ignoring invalid saved web app metadata');
      return undefined;
    }
  }
 
  private async updateWebAppIcon() {
    const webAppInfo = await this.getWebappInfo();
    const icon = webAppInfo?.icon;
    const label = webAppInfo?.label;
    const openAsWindow = webAppInfo?.openAsWindow;
 
    if (icon && label && openAsWindow) {
      const imageSource = image.createImageSource(icon);
      if (!imageSource) {
        LogUtil.error(TAG, 'imageSource invaild');
        return;
      }
 
      try {
        const pixelMap: image.PixelMap = await imageSource.createPixelMap();
        await this.context.setAbilityInstanceInfo(label, pixelMap);
      } catch (err) {
        LogUtil.error(TAG, `setAbilityInstanceInfo failed, code is ${err.code}, message is ${err.message}`);
      }
    }
  }
 
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam) {
    LogUtil.info(TAG, '[ohoswindow] in WebAbility onCreate.');    
    // Never let an external file URI or its parameters reach startup flags.
    const file = !!want.uri && /^\s*file:/i.test(want.uri);
    const empty: Want = {};
    super.onCreate(file ? empty : want, launchParam);
    kvManager.init(this.context);
    this.updateWebAppIcon();

    this.abilityManager = Inject.get(AbilityManager);
    this.displayAdapter = Inject.get(DisplayAdapter);
    Inject.get(PermissionManagerAdapter).initPermissions();
    this.deviceInfoAdapter = Inject.get(DeviceInfoAdapter);
    this.appLifecycleAdapter = Inject.get(AppLifecycleAdapter);
    if (this.appLifecycleAdapter?.getWebStatus() === WebStatus.kDestroy) {
      LogUtil.warn(TAG, 'app already exit and close this window widget_id:' + this.xcomponentId);
      this.closeWindow();
      return;
    }
    if (!WebAbility.filesExpired) {
      WebAbility.filesExpired = true;
      expireFiles(this.context.getApplicationContext().tempDir, true);
    }
    if (file) { this.onNewWant(want, launchParam); }
  }

  onWindowStageCreate(windowStage: window.WindowStage) {
    LogUtil.info(TAG, '[ohoswindow] in WebAbility onWindowStageCreate.');
    super.onWindowStageCreate(windowStage);

    if (this.checkSingleInstance()) {
      LogUtil.warn(TAG, 'repeat launch from desktop, need terminate');
      return;
    }

    this.abilityManager?.addProxy(this);

    if (deviceInfo.sdkApiVersion >= 14) {
      windowStage.setWindowRectAutoSave(true);
    }
    windowStage.getMainWindow((err, data) => {
      if (err.code) {
        LogUtil.error(TAG, 'Failed to obtain the main window: ' + JSON.stringify(err));
        return;
      }
      
      try {
        if (deviceInfo.sdkApiVersion >= 20) {
          data.on('windowStatusDidChange', (status) => {
            this.notifyWindowStatusChange(status)
            this.syncSystemBarWithWindowStatus();
          })
        } else {
          data.on('windowStatusChange', (status) => {
            this.notifyWindowStatusChange(status)
            this.syncSystemBarWithWindowStatus();
          })
        }
      } catch (exception) {
        LogUtil.error(TAG,'Failed to listener for window status changes: ' + JSON.stringify(exception));
      }

      try {
        data.on('windowSizeChange', (size) => {
          const prop = data.getWindowProperties();
          const top = this.windowContentTop(data, prop.drawableRect.top);
          let windowBound: WindowBound = {
            left: prop.windowRect.left + prop.drawableRect.left,
            top: prop.windowRect.top + top,
            width: size.width - prop.drawableRect.left - prop.drawableRect.left,
            height: size.height - prop.drawableRect.left - top,
          };
          this.nativeContext.OnWindowSizeChange(this.xcomponentId, windowBound);
        });
      } catch (exception) {
        LogUtil.error(TAG,'Failed to listener for window size changes: ' + JSON.stringify(exception));
      }

      try {
        data.on("windowRectChange", (option) => {
          const prop = data.getWindowProperties();
          const rect = option.rect;
          const top = this.windowContentTop(data, prop.drawableRect.top);
          let windowBound: window.Rect = {
            left: rect.left + prop.drawableRect.left,
            top: rect.top + top,
            width: rect.width - prop.drawableRect.left - prop.drawableRect.left,
            height: rect.height - prop.drawableRect.left - top,
          };
          this.nativeContext.OnWindowRectChange(this.xcomponentId,
            windowBound,
            option.reason.valueOf());
        });
      } catch (exception) {
        LogUtil.error(TAG,'Failed to listener for window rect changes: ' + JSON.stringify(exception));
      }

      try {
        data.on('windowEvent', (type) => {
          this.nativeContext.OnWindowEvent(this.xcomponentId, type.valueOf());
        });
      } catch (exception) {
        LogUtil.error(TAG, 'Failed to register callback: ' + JSON.stringify(exception));
      }

      try {
        data.on("windowVisibilityChange", (visible) => {
          this.nativeContext.OnWindowVisibilityChange(this.xcomponentId, visible);
        });
      } catch (exception) {
        LogUtil.error(TAG, 'Failed to register callback: ' + JSON.stringify(exception));
      }
      
      try {
        data.on('keyboardHeightChange', (height) => {
          this.nativeContext.OnKeyboardHeightChange(this.xcomponentId, height);
        });
      } catch (exception) {
        LogUtil.error(TAG, 'Failed to listener for keyboard height changes: ' + JSON.stringify(exception));
      }

      try {
        data.on('displayIdChange', (displayId) => {
          this.nativeContext.OnWindowDisplayIdChange(this.xcomponentId, displayId);
        });
      } catch (exception) {
        LogUtil.error(TAG, `register displayIdChange listener fail, xcomponentId:${this.xcomponentId},
                      exception: ${JSON.stringify(exception)}`);
      }

      const currentStatus = data.getWindowStatus();
      // A saved desktop maximize state must not override a system-assigned
      // split or tablet floating window during launch.
      const isTabletSystemWindow = deviceInfo.deviceType === 'tablet' &&
        settings.getValueSync(this.context, 'isSystemModePc', '', settings.domainName.USER_PROPERTY) !== 'true' &&
        currentStatus === window.WindowStatusType.FLOATING;
      if (this.initStatus === WindowStatus.MAXIMIZE &&
        currentStatus !== window.WindowStatusType.MAXIMIZE &&
        currentStatus !== window.WindowStatusType.SPLIT_SCREEN &&
        !isTabletSystemWindow) {
        data.maximize(window.MaximizePresentation.EXIT_IMMERSIVE).then(() => {
          LogUtil.warn(TAG,
            `[ohoswindow] Window starts maximized.`);
        }).catch((err: BusinessError) => {
          LogUtil.error(TAG,
            `[ohoswindow] Window fails to start from {${data.getWindowStatus()}} to maximized. Cause:` +
            JSON.stringify(err));
        });
      }
    });

    try {
        windowStage.on("windowStageEvent", (event) => {
          if (event === window.WindowStageEventType.ACTIVE) {
            if (!GlobalThisHelper.isWebappWindow(this.xcomponentId)) {
              GlobalThisHelper.pushActiveBrowserId(this.xcomponentId);
            }
          }
        });
    } catch (exception) {
        LogUtil.error(TAG, 'Failed to register windowStageEvent callback: ' + JSON.stringify(exception));
    }
 
    this.getWebappInfo()
    .then((info) => {
      if (info?.openAsWindow) {
        GlobalThisHelper.addWindowTypeRec(this.xcomponentId, this.appId);
      }
    });

    const para: Record<string, Object> = {
      'xcomponentId': this.xcomponentId,
      'startUri': this.startUri,
      'appId': this.appId,
      'window': windowStage.getMainWindowSync(),
      'useDarkMode': this.needDarkMode(),
      'statusBarBackground': this.needDarkMode() ? '#202124' : '#E8EAED',
      'statusBarHeight': 0,
      'cmdArgs': this.cmdArgs,
    };
    let storage: LocalStorage = new LocalStorage(para);
    windowStage.loadContent(this.getContentPath(), storage, (err, data) => {
      if (err.code) {
        LogUtil.error(TAG, 'Failed to load the content: ' + JSON.stringify(err));
        return;
      }

      let window: window.Window = windowStage.getMainWindowSync();

      let isPCStatus = settings.getValueSync(this.context, 'isSystemModePc', '', settings.domainName.USER_PROPERTY);
      if (deviceInfo.deviceType === 'tablet' && isPCStatus !== 'true') {
        this.onPadWindowStageCreate(window, storage);
      }

      // hide title bar
      window.setWindowDecorVisible(!this.hideTitleBar);
      if (!this.titleButtonVisible && !this.deviceInfoAdapter?.isNormalWindowMode()) {
        window.setWindowTitleButtonVisible(false, false, false);
      } else if (this.useDarkMode) {
        this.setDarkModeButton(window);
      }

      // window title button rect change callback must registered after loadContent/setUIContent
      try {
        window.on("windowTitleButtonRectChange", (titleButtonRect) => {
          let uiContext = window.getUIContext();
          let rect: CaptionButtonRect = {
          right: uiContext.vp2px(titleButtonRect.right),
          top: uiContext.vp2px(titleButtonRect.top),
          width: uiContext.vp2px(titleButtonRect.width),
          height: uiContext.vp2px(titleButtonRect.height)
          };
          this.nativeContext.OnCaptionButtonRectChange(this.xcomponentId, rect);
        });
      } catch (exception) {
        LogUtil.error(TAG, 'Failed to register window title button change callback: ' + JSON.stringify(exception));
      }

      if (this.hideTitleBar && this.titleButtonVisible) {
        this.captionWindow = window;
        this.refreshCaptionHeight();
      }

      if (deviceInfo.sdkApiVersion >= 15) {
        this.nativeContext.RegisterWindowEventFilter(window.getWindowProperties().id);
      }

      this.registerDisplayBrightnessObserver();

      try {
        if (this.xcomponentId === ConfigData.DEFAULT_WINDOW_ID) {
          let windowLimits = this.getWindow()?.getWindowLimits();
          let uiContext = window.getUIContext();
          let limits: WinLimits = {
            max_height: Math.ceil(uiContext.px2vp(windowLimits?.maxHeight ?? 0)),
            max_width: Math.ceil(uiContext.px2vp(windowLimits?.maxWidth ?? 0)),
            min_height: Math.ceil(uiContext.px2vp(windowLimits?.minHeight ?? 0)),
            min_width: Math.ceil(uiContext.px2vp(windowLimits?.minWidth ?? 0))
          }
          this.nativeContext.SetSystemWindowLimits(limits);
        }
      } catch (exception) {
        LogUtil.error(TAG, 'Failed to get window limits or get ui context:' + JSON.stringify(exception));
      }
    });
  }

  onWindowStageDestroy() {
    this.captionWindow = undefined;
    this.statusBarStorage = undefined;
    this.topInsetPx = 0;
    this.appliedDecorHeightVp = kTitleBarHeightVP.kDefault;
    this.unregisterDisplayBrightnessObserver();
    LogUtil.info(TAG, '[ohoswindow] in WebAbility onWindowStageDestroy.');    
    if (CheckEmptyUtils.isEmpty(this.xcomponentId)) {
      LogUtil.warn(TAG, 'onWindowStageDestroy component is not instantiated');
      return;
    }
    if (deviceInfo.sdkApiVersion >= 15) {
      let originWindowId = this.abilityManager?.getOriginWindowId(this.xcomponentId);
      this.nativeContext.ClearWindowEventFilter(originWindowId);
    }
    // Main window is destroyed, release UI related resources
    this.abilityManager?.removeProxy(this.xcomponentId);
    GlobalThisHelper.delWindowTypeRec(this.xcomponentId);
    GlobalThisHelper.delActiveBrowserId(this.xcomponentId);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    LogUtil.info(TAG, '[ohoswindow] WebAbility received a launch request');
    if (this.closingBeforeStartup) {
      return;
    }
    if (this.deferredWants.length === 0 && this.canDeliverWant()) {
      this.handleNewWant(want, launchParam);
      return;
    }
    this.deferredWants.push(() => this.handleNewWant(want, launchParam));
    if (this.wantTimer === -1) {
      this.deliverDeferredWants();
    }
  }

  private canDeliverWant(): boolean {
    return this.nativeContext.hasBrowserMainStarted() && this.nativeContext.GetLastActiveWidgetId() !== 0;
  }

  private async receiveFile(uri: string, type: string): Promise<void> {
    if (this.filesClosed) { return; }
    try {
      const path = await openFile(uri, type, this.context.abilityInfo.bundleName,
        this.context.getApplicationContext().tempDir, true);
      if (this.filesClosed) { return; }
      if (path) {
        // Preserve the receiving window even if focus changed during a copy.
        const widget = this.xcomponentId.substring(ConfigData.WINDOW_PREFIX.length);
        this.nativeContext.ExecuteCommand(CommandType.kOpenURL, {
          url: path, user_data: widget + '/openFile', is_webapp: false, is_sync: false
        });
        return;
      }
    } catch {
      // A provider can revoke the transient grant during a read.
    }
    if (!this.filesClosed) {
      try {
        this.getWindow()?.getUIContext().getPromptAction().showToast({ message: $r('app.string.file_open_failed') });
      } catch {}
    }
  }

  protected handleNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const uri = want.uri || '';
    if (/^\s*file:/i.test(uri)) {
      if (want.action === 'ohos.want.action.viewData' &&
          launchParam.launchReason !== AbilityConstant.LaunchReason.CONTINUATION) {
        const type = want.type || '';
        this.files = this.files.then(() => this.receiveFile(uri, type));
      }
      return;
    }
    const params = want.parameters;
    if (uri) {
      this.openNewWindow(uri, false);
    } else if (params !== undefined && params["appId"] !== undefined) {
      LogUtil.info(TAG, 'else if params !== undefined');
      let appId = params["appId"] as string;
      LogUtil.info(TAG, 'let appId: ' + appId);
      let xcomponentId = GlobalThisHelper.getWebappWindow(appId);
      LogUtil.info(TAG, 'get xcomponentId: ' + xcomponentId);
      if (xcomponentId !== '') {
        LogUtil.info(TAG, 'xcomponentId !== \'\'');
        return;
      } else {
        LogUtil.info(TAG, 'xcomponentId is empty');
        let windowClass = this.abilityManager?.getProxy(this.xcomponentId)?.getWindow();
        let show = windowClass?.isWindowShowing();
        LogUtil.info(TAG, `${this.xcomponentId} isWindowShowing: ${show}`);
        if (!show) {
          windowClass?.minimize()
          .catch((err: BusinessError) => {
            LogUtil.error(TAG, 'Failed to minimize the window. Cause: ' + JSON.stringify(err));
          });
        }
        this.openNewWindow(appId, true);
        LogUtil.info(TAG, 'this.openNewWindow(appId, true), appId: ' + appId);
      }
    } else if(GlobalThisHelper.getLastActiveBrowserId() === undefined) {
      LogUtil.info(TAG, 'GlobalThisHelper.getLastActiveBrowserId() begin');
      this.openNewWindow(this.startUri, false);
      LogUtil.info(TAG, 'GlobalThisHelper.getLastActiveBrowserId() end, this.startUri: ' + this.startUri);
    }
    LogUtil.info(TAG, 'end call onNewWant func');
  }

  onPrepareToTerminate(): boolean {
    if (this.cancelWaitingStart()) {
      return false;
    }
    this.nativeContext.OnWindowEvent(this.xcomponentId, WebAbility.WINDOW_CLOSE);
    return true;
  }

  async onPrepareToTerminateAsync(): Promise<boolean> {
    if (this.cancelWaitingStart()) {
      return false;
    }
    let id: number = Number(this.xcomponentId.substring(ConfigData.WINDOW_PREFIX.length));
    let response: BrowserCloseResponse = BrowserCloseResponse.kUndetermined;
    this.nativeContext.OnWindowEvent(this.xcomponentId, WebAbility.WINDOW_CLOSE);
    for (let i = 0; i < WebAbility.MAXIMUM_NUM_OF_SLEEP_CYCLES; i++) {
      await this.sleep(WebAbility.SLEEP_INTERVAL_MS);
      response = this.nativeContext.GetBrowserCloseResponse(id);
      if (response !== BrowserCloseResponse.kUndetermined) {
        break;
      }
    }
    if (response === BrowserCloseResponse.kClosingContinue || response === BrowserCloseResponse.kClosed) {
      return false;
    }
    return true;
  }

  sleep(delay: number) {
    return new Promise<void>((resolve) => setTimeout(resolve, delay));
  }

  async onDestroy(): Promise<void> {
    this.filesClosed = true;
    this.unregisterDisplayBrightnessObserver();
    this.clearDeferredWants();
    if (this.cancelWaitingStart()) {
      return;
    }
    let id: number = Number(this.xcomponentId.substring(ConfigData.WINDOW_PREFIX.length));
    while (true) {
      await this.sleep(WebAbility.SLEEP_INTERVAL_MS);
      let response = this.nativeContext.GetBrowserCloseResponse(id);
      if (this.appLifecycleAdapter?.getWebStatus() === WebStatus.kDestroy || 
        response === BrowserCloseResponse.kClosed || response === BrowserCloseResponse.kClosedAnyway) {
        break;
      }
    }
    if (this.abilityManager?.getProxyCount() === 0) {
      while (true) {
        await this.sleep(WebAbility.SLEEP_INTERVAL_MS);
        let destroyed = this.nativeContext.BrowserDestroyed();
        if (this.appLifecycleAdapter?.getWebStatus() === WebStatus.kDestroy || destroyed) {
          break;
        }
      }
    }
    return;
  }

  private checkSingleInstance(): boolean {
    if (!CheckEmptyUtils.isEmpty(this.xcomponentId)) {
      return false;
    }
    this.openNewWindow(this.startUri, false);
    this.closeWindow();
    return true;
  }

  protected usesTabletLayout(): boolean {
    return this.deviceInfoAdapter?.isNormalWindowMode() ?? false;
  }

  private windowContentTop(win: window.Window, drawableTop: number): number {
    // drawableRect can still reflect the previous window mode. Never add
    // WindowKit's top avoidance to the same inset already reserved in ArkUI.
    if (this.usesTabletLayout()) {
      const state = win.getWindowStatus();
      if (state === window.WindowStatusType.FULL_SCREEN || state === window.WindowStatusType.MAXIMIZE) {
        return this.topInsetPx;
      }
    }
    return drawableTop;
  }

  protected refreshStatusInset(): void {
    const win = this.getWindow();
    if (!win || !this.statusBarStorage) { return; }
    try {
      this.applyStatusInset(win, this.tabletStatusInset ?
        win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM).topRect.height : 0);
    } catch (err) {
      LogUtil.error(TAG, 'Failed to refresh status bar inset: ' + JSON.stringify(err));
    }
  }

  private applyStatusInset(win: window.Window, height: number): void {
    const top = this.tabletStatusInset ? height : 0;
    if (this.topInsetPx === top) { return; }
    this.topInsetPx = top;
    this.statusBarStorage?.setOrCreate('statusBarHeight', top);
    this.displayAdapter?.setStatusBarHeight(top);
    if (deviceInfo.sdkApiVersion >= 20) {
      this.nativeContext.OnAvoidAreaChangeCallback(top);
    }
    if (!this.usesTabletLayout()) { return; }
    this.displayAdapter?.availableAreaUpdateByStatusBar();
    const prop = win.getWindowProperties();
    const rect = prop.windowRect;
    const offset = this.windowContentTop(win, prop.drawableRect.top);
    const bounds: window.Rect = {
      left: rect.left + prop.drawableRect.left,
      top: rect.top + offset,
      width: rect.width - 2 * prop.drawableRect.left,
      height: rect.height - prop.drawableRect.left - offset
    };
    this.nativeContext.OnWindowRectChange(this.xcomponentId, bounds, 0);
  }

  private onPadWindowStageCreate(windowClass: window.Window, storage: LocalStorage) {
    this.statusBarStorage = storage;
    this.statusBarLightIcons = this.needDarkMode();
    this.deviceInfoAdapter?.registerDeviceModeChange(getContext(this));
    windowClass.on('avoidAreaChange', (data) => {
      if (data.type === window.AvoidAreaType.TYPE_SYSTEM && this.statusBarStorage === storage) {
        this.applyStatusInset(windowClass, data.area.topRect.height);
      }
    });
    this.syncSystemBarWithWindowStatus();
  }

  private openNewWindow(open_url: string, is_webapp: boolean) {
    this.nativeContext.ExecuteCommand(CommandType.kNewWindow, { url: open_url, is_webapp: is_webapp });
  }

  private needDarkMode(): boolean {
    let context = this.getWindowContext() as common.UIAbilityContext;
    let currentColorMode: ConfigurationConstant.ColorMode | undefined = context.config.colorMode;
    if (!currentColorMode) {
      LogUtil.warn(TAG, 'Can not get current color mode from window: ' + this.xcomponentId);
    }
    return this.useDarkMode || currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
  }

  private setDarkModeButton(window: window.Window) {
    let isPadDarkButtonSupported = deviceInfo.deviceType === 'tablet' && deviceInfo.sdkApiVersion >= 18;
    if (deviceInfo.deviceType !== '2in1' && !isPadDarkButtonSupported) {
      return;
    }
    try {
      let buttonStyle: window.DecorButtonStyle = {
        colorMode: ConfigurationConstant.ColorMode.COLOR_MODE_DARK
      };
      window.setDecorButtonStyle(buttonStyle);
    } catch (exception) {
      LogUtil.error(TAG, 'Failed to set the style of button: ' + JSON.stringify(exception));
    }
  }

  private refreshCaptionHeight(): void {
    const heightPx = this.abilityManager?.getCaptionHeight(this.xcomponentId);
    if (heightPx !== undefined) {
      this.updateCaptionHeight(heightPx);
    }
  }

  updateCaptionHeight(heightPx: number): void {
    const win = this.captionWindow;
    if (!win) {
      return;
    }
    try {
      const heightVp = this.canManageSystemBar() ? kTitleBarHeightVP.kDefault :
        Math.max(kTitleBarHeightVP.kMinimum, Math.min(kTitleBarHeightVP.kMaximum,
          Math.round(win.getUIContext().px2vp(heightPx))));
      if (heightVp !== this.appliedDecorHeightVp) {
        win.setWindowDecorHeight(heightVp);
        this.appliedDecorHeightVp = heightVp;
      }
    } catch (err) {
      LogUtil.error(TAG, 'Failed to align window caption buttons: ' + JSON.stringify(err));
    }
  }

  private notifyWindowStatusChange(status: window.WindowStatusType) {
    this.refreshCaptionHeight();
    this.nativeContext.OnWindowStatusChange(this.xcomponentId, status);

    if (status === window.WindowStatusType.MINIMIZE || this.deviceModeChangeEvent === undefined) {
      return;
    }
    LogUtil.info(TAG, 'Send device mode change event, xcomponentId: ' +
      this.xcomponentId + ', deviceModeChangeEvent: ' +
      this.deviceModeChangeEvent + ', status: ' + status);
    this.nativeContext.OnDeviceModeChange(this.xcomponentId, this.deviceModeChangeEvent, status);
    this.setDeviceModeChangeEvent(undefined);
  }
};
