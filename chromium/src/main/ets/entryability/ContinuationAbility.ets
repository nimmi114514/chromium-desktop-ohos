import window from '@ohos.window';
import url from '@ohos.url';
import Want from '@ohos.app.ability.Want';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import wantConstant from '@ohos.app.ability.wantConstant';
import { WebAbility } from 'web_engine';
import { CommandType, ConfigData } from 'web_engine/src/main/ets/common/Constants';

// The two products share only this versioned URL field. Never transfer a
// Router stack, profile state, cookies or a command line from the other device.
const PAGE_KEY = 'chromiumPageV1';
const windows = new Map<number, ContinuationAbility>();

export function continuationPage(value: string): string {
  if (!value || value.length > 8192 || !/^https?:\/\/[^/?#]/i.test(value) || /[\s\\\x00-\x1f\x7f]/.test(value)) {
    return '';
  }
  try {
    const page = url.URL.parseURL(value);
    if (!page.hostname || page.username || page.password ||
      /^(localhost|.*\.localhost|127\..*|0\.0\.0\.0|\[::1\])$/i.test(page.hostname) ||
      /^(accounts\.google\.com|login\.microsoftonline\.com)$/i.test(page.hostname)) {
      return '';
    }
    // Reject common sign-in and one-time links, including fragment responses.
    const path = decodeURIComponent(page.pathname + page.search + page.hash);
    if (/(^|\/)(oauth2?|authorize|login|signin|sign-in|reset-password)([/?#]|$)/i.test(path) ||
      /[?#&;](?:code|(?:[a-z_]+_)?token|password|passwd|session(?:id)?|secret|signature|api_key)=/i.test(path)) {
      return '';
    }
    return value;
  } catch {
    return '';
  }
}

export function setContinuationUrl(widget: number, value: string, switching: boolean = false): void {
  windows.get(widget)?.updateContinuation(value, switching);
}

export class ContinuationAbility extends WebAbility {
  private continuationWidget: number = 0;
  private page: string = '';
  private foreground: boolean = false;
  private focused: boolean = false;
  private observedStage?: window.WindowStage;
  private active: boolean = false;
  private published?: boolean;
  private publishing: boolean = false;
  private revision: number = 0;
  private retryTimer: number = -1;
  private destroyed: boolean = false;

  onCreate(want: Want, launch: AbilityConstant.LaunchParam): void {
    const incoming = launch.launchReason === AbilityConstant.LaunchReason.CONTINUATION;
    const empty: Want = {};
    super.onCreate(incoming ? empty : want, launch);
    this.continuationWidget = Number(this.xcomponentId.substring(ConfigData.WINDOW_PREFIX.length));
    windows.set(this.continuationWidget, this);
    this.refreshContinuation(true);
    // Use WebAbility's deferred queue on cold start too. The web surface and
    // Chromium's browser window must exist before we can create a tab.
    if (incoming) { super.onNewWant(want, launch); }
  }

  onWindowStageCreate(stage: window.WindowStage): void {
    super.onWindowStageCreate(stage);
    this.observeStage(stage);
  }

  onWindowStageRestore(stage: window.WindowStage): void {
    // A cold continuation skips onWindowStageCreate. A warm one must keep
    // the existing XComponent and its tabs.
    if (!this.windowStage) {
      this.onWindowStageCreate(stage);
    } else {
      this.observeStage(stage);
    }
  }

  private stageEvent = (event: window.WindowStageEventType): void => {
    if (event === window.WindowStageEventType.ACTIVE) {
      this.focused = true;
      this.refreshContinuation(true);
    } else if (event === window.WindowStageEventType.INACTIVE || event === window.WindowStageEventType.HIDDEN) {
      this.focused = false;
      this.refreshContinuation();
    }
  };

  private observeStage(stage: window.WindowStage): void {
    if (stage !== this.observedStage) {
      this.detachStage();
      try {
        stage.on('windowStageEvent', this.stageEvent);
        this.observedStage = stage;
      } catch {
        // When the listener is unavailable, the system still gates broadcasts on focus.
      }
    }
    this.refreshFocus();
  }

  private detachStage(): void {
    try {
      this.observedStage?.off('windowStageEvent', this.stageEvent);
    } catch {
      // The stage may already have been destroyed.
    }
    this.observedStage = undefined;
    this.focused = false;
  }

  private refreshFocus(): void {
    // ACTIVE can precede onForeground, particularly when restoring a warm window.
    try {
      this.focused = this.observedStage ? this.observedStage.getMainWindowSync().isFocused() : !!this.windowStage;
    } catch {
      // Keep the last stage event while the main window is being created.
    }
    this.refreshContinuation(true);
  }

  onForeground(): void {
    super.onForeground();
    this.foreground = true;
    this.refreshFocus();
  }

  onBackground(): void {
    this.foreground = false;
    this.focused = false;
    this.refreshContinuation();
    super.onBackground();
  }

  onWindowStageDestroy(): void {
    this.detachStage();
    this.updateContinuation('');
    super.onWindowStageDestroy();
  }

  updateContinuation(value: string, switching: boolean = false): void {
    // Tab selection is asynchronous. Invalidate the payload immediately but
    // keep an existing offer while waiting for the selected tab's snapshot.
    this.page = switching ? '' : continuationPage(value);
    if (switching) { return; }
    this.refreshContinuation();
  }

  private refreshContinuation(force: boolean = false): void {
    const active = this.foreground && this.focused && !!this.page;
    if (this.destroyed || (!force && this.active === active)) { return; }
    this.active = active;
    this.revision++;
    clearTimeout(this.retryTimer);
    if (force) { this.published = undefined; }
    this.publishContinuation();
  }

  // Only one OS request may be in flight. A late result cannot acknowledge
  // a newer focus epoch, even if both requested the same state.
  private async publishContinuation(attempt: number = 0): Promise<void> {
    if (this.destroyed || this.publishing || this.published === this.active) { return; }
    const revision = this.revision;
    const active = this.active;
    this.publishing = true;
    try {
      await this.context.setMissionContinueState(active ?
        AbilityConstant.ContinueState.ACTIVE : AbilityConstant.ContinueState.INACTIVE);
      this.published = revision === this.revision ? active : undefined;
    } catch {
      this.published = undefined;
      if (!this.destroyed && revision === this.revision && attempt < 2) {
        this.retryTimer = setTimeout(() => {
          if (revision === this.revision) { this.publishContinuation(attempt + 1); }
        }, attempt === 0 ? 150 : 500);
      }
    }
    this.publishing = false;
    if (revision !== this.revision) { this.publishContinuation(); }
  }

  onContinue(params: Record<string, Object>): AbilityConstant.OnContinueResult {
    if (!this.active || !this.page) { return AbilityConstant.OnContinueResult.REJECT; }
    params[wantConstant.Params.SUPPORT_CONTINUE_PAGE_STACK_KEY] = false;
    // Let HarmonyOS handle normal source exit only after a successful handoff.
    params[wantConstant.Params.SUPPORT_CONTINUE_SOURCE_EXIT_KEY] = true;
    params[PAGE_KEY] = this.page;
    return AbilityConstant.OnContinueResult.AGREE;
  }

  protected handleNewWant(want: Want, launch: AbilityConstant.LaunchParam): void {
    if (launch.launchReason !== AbilityConstant.LaunchReason.CONTINUATION) {
      super.handleNewWant(want, launch);
      return;
    }
    const value = want.parameters?.[PAGE_KEY];
    const page = typeof value === 'string' ? continuationPage(value) : '';
    if (page) {
      // A warm receiver may already be focused. Re-enable only from a local
      // page update after the new tab request, never from the inbound URL.
      this.updateContinuation('');
      this.openContinuation(page);
    }
  }

  protected openContinuation(page: string): void {
    this.nativeContext.ExecuteCommand(CommandType.kOpenURL, {
      url: page, user_data: String(this.continuationWidget), is_webapp: false, is_sync: false
    });
  }

  async onDestroy(): Promise<void> {
    this.destroyed = true;
    this.active = false;
    clearTimeout(this.retryTimer);
    this.detachStage();
    windows.delete(this.continuationWidget);
    this.page = '';
    await super.onDestroy();
  }
}
