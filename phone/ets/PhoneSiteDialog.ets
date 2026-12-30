import { common } from '@kit.AbilityKit';
import { PhoneCable, CableState } from './PhoneCable';
import deviceInfo from '@ohos.deviceInfo';
import { PhoneColors } from './PhoneThemeColors';
import { LengthMetrics } from '@kit.ArkUI';
import { PHONE_IMAGE_PREVIEW_COMMAND, phoneImageContext } from './PhoneImagePreview';

export interface HttpWarningParagraph {
  before: string;
  link?: string;
  after?: string;
}

export interface PhoneMenuAction {
  operation?: string;
  paste?: boolean;
  key: string;
  label: string;
}

export interface PhoneFieldBounds {
  left: number;
  top: number;
  width: number;
  height: number;
}

export interface PhoneAutofillRow {
  google?: boolean;
  kind: string;
  title: string;
  subtitle: string;
}

export interface PhoneDeviceList {
  names: string[];
  revision: number;
  unavailable: boolean;
  readOnly: boolean;
  allowEmpty: boolean;
  rescan?: string;
  status: string;
}

export type SheetViewport = (room: number, keyboard: number, navigation: number) => void;

export interface SiteDialogModel {
  clipboardDialogClosed?: () => void;
  devices?: PhoneDeviceList;
  help?: string;
  updateDevices?: (devices: PhoneDeviceList) => void;
  defaultText?: string;
  userLabel?: string;
  passwordLabel?: string;
  savedUser?: string;
  updateSavedUser?: (username: string) => void;
  allowDisabled?: boolean;
  denyDisabled?: boolean;
  denyPrimary?: boolean;
  rows?: PhoneAutofillRow[];
  selectedText?: string;
  anchorWidth?: number;
  hasLoginForm?: boolean;
  accounts?: string[];
  passkeys?: string[];
  imageUrl?: string;
  imagePreviewData?: string;
  updateImagePreview?: (source: string) => void;
  qrImage?: string;
  // 0 is an alphanumeric PIN. Missing means this is not a PIN sheet.
  providerName?: string;
  passkeyDisplayName?: string;
  passkeyError?: string;
  pinDigits?: number;
  pinHint?: string;
  pinForgot?: string;
  offerBiometrics?: boolean;
  pinSwitch?: string;
  alternate?: string;
  privateLogin?: boolean;
  privateRepost?: DataResubmissionHandler;
  privateWidget?: number;
  username?: string;
  update?: boolean;
  multiple?: boolean;
  origin?: string;
  hasUsername?: boolean;
  passwordFocused?: boolean;
  usernameBounds?: PhoneFieldBounds;
  passwordBounds?: PhoneFieldBounds;
  actions?: PhoneMenuAction[];
  anchorX?: number;
  anchorTop?: number;
  anchorBottom?: number;
  id: number;
  tab: number;
  kind: string;
  title: string;
  body?: string;
  paragraphs?: HttpWarningParagraph[];
  positive: string;
  negative?: string;
  externalUrl?: string;
  paymentRedirect?: boolean;
  permission?: string;
  quiet?: boolean;
  upgrade?: boolean;
  inProgress?: boolean;
  accuracyLabel?: string;
  once?: string;
  precise?: boolean;
}

export interface SiteDialogAnswer {
  id: number;
  decision: string;
}

@CustomDialog
export struct PhoneSiteDialog {
  colors: PhoneColors = new PhoneColors();
  controller?: CustomDialogController;
  model: SiteDialogModel = { id: 0, tab: -1, kind: '', title: '', body: '', positive: '', negative: '' };
  mode: ThemeColorMode = ThemeColorMode.SYSTEM;
  answer: (choice: string) => void = () => {};
  submitPin: (value: string) => void = () => {};
  observeViewport?: (resize: SheetViewport) => () => void;
  private stopObservingViewport?: () => void;
  cableAdvert: (advert: string) => void = () => {};
  private cable?: PhoneCable;
  @State private cableState: CableState = 'starting';
  @State private thumbnailFailed: boolean = false;

  private startCable(ask: boolean): void {
    if (!this.cable) { this.cable = new PhoneCable(); }
    this.cable.start(this.getUIContext().getHostContext() as common.UIAbilityContext, ask,
      (state: CableState) => { this.cableState = state; }, this.cableAdvert);
  }

  @State private sheetRoom: number = 600;
  @State private pinBottom: number = 0;
  @State private passwordListInset: number = 0;
  @State private pinFocused: boolean = false;
  @State private hasPin: boolean = false;
  private pinValue: string = '';
  @State private pinReady: boolean = false;
  @State private pinSubmitted: boolean = false;
  @State precise: boolean = false;
  @State private editedUsername: string = '';
  @State private replacement: string = '';
  @State private inputText: string = '';
  @State private savedUser: string = '';
  @State private deviceList: PhoneDeviceList | undefined = undefined;
  @State private picked: number[] = [];
  @State private passwordQuery: string = '';
  @State private matches: number[] = [];
  @State private pageSize: number = 32;
  private passwordScroll: Scroller = new Scroller();
  private shown: number = 0;

  @State private previewSource: string = '';

  aboutToAppear(): void {
    if (this.model.kind === 'pageContext' && this.model.imageUrl) {
      this.previewSource = this.model.imagePreviewData ?? '';
      this.model.updateImagePreview = (source: string) => { this.previewSource = source; };
    }
    if (this.model.kind === 'passkeySheet' && this.model.qrImage) { this.startCable(false); }
    this.precise = this.model.precise === true;
    this.editedUsername = this.model.username ?? '';
    this.inputText = this.model.defaultText ?? '';
    if (this.model.kind === 'httpAuth') {
      this.savedUser = this.model.savedUser ?? '';
      this.model.updateSavedUser = (username: string) => { this.savedUser = username; };
    }
    if (this.model.devices) {
      this.deviceList = this.model.devices;
      this.model.updateDevices = (devices: PhoneDeviceList) => this.refreshDevices(devices);
    }
    if (this.model.kind === 'allPasswords') { this.filterPasswords(''); }
    if (this.model.pinDigits !== undefined || this.model.kind === 'allPasswords') {
      this.stopObservingViewport = this.observeViewport?.(
        (room: number, keyboard: number, navigation: number) => this.resizeSheet(room, keyboard, navigation));
    }
    this.shown = Date.now();
  }

  aboutToDisappear(): void {
    this.cable?.stop();
    this.cable = undefined;
    this.stopObservingViewport?.();
    this.stopObservingViewport = undefined;
    this.pinValue = '';
    this.pinReady = false;
    this.matches = [];
    this.passwordQuery = '';
    this.model.updateImagePreview = undefined;
    this.model.updateSavedUser = undefined;
    this.model.updateDevices = undefined;
    this.replacement = '';
    this.inputText = '';
  }

  private refreshDevices(devices: PhoneDeviceList): void {
    if (devices.revision !== this.deviceList?.revision || devices.unavailable) {
      this.picked = [];
    }
    this.deviceList = devices;
  }

  private pickDevice(index: number): void {
    const list = this.deviceList;
    if (!list || list.readOnly || list.unavailable || index < 0 || index >= list.names.length) { return; }
    if (!this.model.multiple) {
      this.picked = [index];
    } else if (this.picked.includes(index)) {
      this.picked = this.picked.filter((i: number) => i !== index);
    } else {
      this.picked = this.picked.concat([index]).sort((a: number, b: number) => a - b);
    }
  }

  private canSubmitDevices(): boolean {
    const list = this.deviceList;
    return !!list && !list.unavailable && (list.allowEmpty || this.picked.length > 0);
  }

  private choose(decision: string): void {
    if (Date.now() - this.shown < 500 || (decision === 'allow' && this.model.allowDisabled) ||
        (decision === 'deny' && this.model.denyDisabled)) { return; }
    if (decision === 'allow' && this.model.kind === 'devices') {
      if (this.canSubmitDevices() && this.deviceList) {
        this.answer(JSON.stringify({ revision: this.deviceList.revision, indices: this.picked }));
      }
      return;
    }
    if (decision === 'allow' && this.model.kind === 'prompt') {
      this.answer('input:' + this.inputText);
      return;
    }
    if (this.model.kind === 'httpAuth') {
      if (decision === 'saved' && this.savedUser) {
        this.answer(JSON.stringify({ saved: this.savedUser }));
      } else if (decision === 'allow') {
        this.answer(JSON.stringify({ user: this.editedUsername, password: this.replacement }));
      } else {
        this.answer('dismiss');
      }
      this.replacement = '';
      return;
    }
    this.answer(this.model.precise !== undefined && this.precise ? decision + ':precise' : decision);
  }

  private permissionText(): ResourceStr {
    switch (this.model.permission) {
      case 'camera': return $r('app.string.phone_site_camera', this.model.title);
      case 'media': return $r('app.string.phone_site_media', this.model.title);
      case 'microphone': return $r('app.string.phone_site_microphone', this.model.title);
      case 'clipboard': return $r('app.string.phone_site_clipboard', this.model.title);
      case 'notifications': return $r('app.string.phone_site_notifications', this.model.title);
      case 'location': return $r('app.string.phone_site_location', this.model.title);
      case 'approximate': return $r('app.string.phone_site_approximate', this.model.title);
      case 'upgrade': return $r('app.string.phone_site_upgrade', this.model.title);
      default: return this.model.title;
    }
  }

  private permissionIcon(): Resource {
    switch (this.model.permission) {
      case 'camera':
      case 'media': return $r('app.media.phone_permission_camera');
      case 'microphone': return $r('app.media.phone_permission_microphone');
      case 'clipboard': return $r('app.media.phone_permission_clipboard');
      case 'notifications': return $r('app.media.phone_permission_notifications');
      case 'location':
      case 'approximate':
      case 'upgrade': return $r('app.media.phone_permission_location');
      default: return $r('app.media.phone_tune');
    }
  }

  @Builder
  actionButton(label: ResourceStr, decision: string, full: boolean, filled: boolean) {
    Button({type:ButtonType.Capsule}) {
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
        .fontColor(filled ? this.colors.onSelected : this.colors.accent)
    }.width(full ? '100%' : 'auto').constraintSize({minHeight:44,maxWidth:'100%'})
      .padding({left:16,right:16,top:8,bottom:8})
      .backgroundColor(filled ? this.colors.accent : full ? this.colors.field : Color.Transparent)
      .enabled(decision === 'allow' && this.model.kind === 'devices' ? this.canSubmitDevices() :
        !(decision === 'allow' ? this.model.allowDisabled : this.model.denyDisabled))
      .onClick(() => this.choose(decision))
  }

  @Builder
  httpButton(label: ResourceStr, decision: string, primary: boolean) {
    Button({ type: ButtonType.Capsule }) {
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
        .fontColor(primary ? this.colors.onSelected : this.colors.accent)
    }.constraintSize({ minHeight: 40, maxWidth: '100%' })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .backgroundColor(primary ? this.colors.accent : Color.Transparent)
      .border({ width: primary ? 0 : 1, color: this.colors.outline, radius: 24 })
      .id(this.model.kind === 'repost' ? (primary ? 'phoneRepostContinue' : 'phoneRepostCancel') :
        (primary ? 'httpWarningBack' : 'httpWarningContinue'))
      .onClick(() => this.choose(decision))
  }

  @Builder
  navigationWarning() {
    Flex({ direction: FlexDirection.Column }) {
      Scroll() {
        Column({ space: 12 }) {
          Text(this.model.kind === 'repost' ? $r('app.string.phone_repost_title') : this.model.title)
            .width('100%').fontSize(22).lineHeight(28)
            .fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
          if (this.model.kind === 'repost') {
            Text($r('app.string.phone_repost_message')).width('100%').fontSize(14).lineHeight(20)
              .fontColor(this.colors.subtle).wordBreak(WordBreak.BREAK_WORD)
          }
          ForEach(this.model.paragraphs || [], (paragraph: HttpWarningParagraph) => {
            Text() {
              Span(paragraph.before)
              if (paragraph.link) {
                Span(paragraph.link).fontColor(this.colors.accent)
                  .onClick(() => this.choose('help'))
              }
              if (paragraph.after) { Span(paragraph.after) }
            }.width('100%').fontSize(14).lineHeight(20).fontColor(this.colors.subtle)
              .wordBreak(WordBreak.BREAK_WORD)
          })
        }.width('100%').alignItems(HorizontalAlign.Start)
          .padding({ left: 24, right: 24, top: 24, bottom: 8 })
      }.width('100%').scrollBar(BarState.Auto).flexShrink(1)
      Flex({ direction: FlexDirection.RowReverse, wrap: FlexWrap.Wrap,
        justifyContent: FlexAlign.Start, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
        if (this.model.kind === 'repost') {
          this.httpButton($r('app.string.phone_repost_continue'), 'resend', true)
          this.httpButton($r('app.string.phone_repost_cancel'), 'dismiss', false)
        } else {
          this.httpButton(this.model.positive, 'back', true)
          this.httpButton(this.model.negative || '', 'continueHttp', false)
        }
      }.width('100%').flexShrink(0).padding({ left: 24, right: 24, top: 12, bottom: 24 })
    }.width('calc(100% - 32vp)').height('auto')
      .constraintSize({ maxWidth: 480, maxHeight: '90%' }).borderRadius(28)
      .clip(true).backgroundColor(this.colors.module).id(this.model.kind === 'repost' ? 'phoneRepostDialog' : 'httpWarningDialog')
  }

  private pageActions(): PhoneMenuAction[] {
    const actions = this.model.actions ?? [];
    if (this.thumbnailFailed || !phoneImageContext(this.model.imageUrl, this.previewSource)) { return actions; }
    const preview: PhoneMenuAction = { key: PHONE_IMAGE_PREVIEW_COMMAND, label: '预览图片' };
    // A linked image has two sections. Keep the link actions together,
    // even when the image preview arrives after the dialog is visible.
    const image = actions.findIndex((action: PhoneMenuAction) => action.key === 'newImage');
    const at = image < 0 ? Math.min(1, actions.length) : image + 1;
    return actions.slice(0, at).concat([preview], actions.slice(at));
  }

  @Builder
  contextThumbnail() {
    Stack() {
      if (!this.thumbnailFailed) {
        Image(this.previewSource).width('100%').height('100%').objectFit(ImageFit.Cover).draggable(false)
          .onError(() => { this.thumbnailFailed = true; })
      } else {
        Image($r('app.media.phone_dl_image')).width(24).height(24).fillColor(this.colors.subtle)
          .accessibilityLevel('no')
      }
    }.width(48).height(48).borderRadius(10).clip(true).backgroundColor(this.colors.field)
      .accessibilityText('图片缩略图')
  }

  @Builder
  pageContext() {
    Column() {
      if (this.model.title || this.model.body) {
        Row({ space: 12 }) {
          if (this.previewSource) {
            this.contextThumbnail()
          }
          Column({ space: 4 }) {
            if (this.model.title) {
              Text(this.model.title).width('100%').fontSize(16).fontWeight(FontWeight.Medium)
                .fontColor(this.colors.ink).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            if (this.model.body) {
              Text(this.model.body).width('100%').fontSize(14).fontColor(this.colors.subtle)
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').alignItems(VerticalAlign.Center).padding({ left: 24, right: 24, top: 20, bottom: 12 })
        Divider().color(this.colors.outline)
      }
      Scroll() {
        Column() {
          ForEach(this.pageActions(), (action: PhoneMenuAction) => {
            Button({ type: ButtonType.Normal }) {
              Text(action.key === 'newLink' ? $r('app.string.phone_context_new_tab') :
                action.key === 'groupLink' ? $r('app.string.phone_context_group_tab') :
                action.key === 'newImage' ? $r('app.string.phone_context_new_image') :
                action.key === 'shareLink' ? $r('app.string.phone_context_share_link') :
                action.key === 'privateLink' ? $r('app.string.phone_context_private_tab') : action.label)
                .width('100%').fontSize(16).fontColor(this.colors.ink)
            }.width('100%').constraintSize({ minHeight: 48 }).padding({ left: 24, right: 24 })
              .backgroundColor(Color.Transparent).onClick(() => this.answer(action.key))
          }, (action: PhoneMenuAction) => action.key)
        }.width('100%')
      }.width('100%').flexShrink(1).scrollBar(BarState.Auto)
    }.width('calc(100% - 32vp)').constraintSize({ maxWidth: 480, maxHeight: '85%' }).padding({ top: 6, bottom: 8 })
      .borderRadius(20).clip(true).backgroundColor(this.colors.module)
  }

  @Builder
  inputFields() {
    if (this.model.kind === 'prompt') {
      TextInput({ text: this.inputText }).id('phoneSitePromptInput')
        .defaultFocus(true).enableAutoFill(false).fontSize(16).fontColor(this.colors.ink)
        .backgroundColor(this.colors.field).width('100%')
        .onChange((value: string) => { this.inputText = value; })
        .onSubmit(() => this.choose('allow'))
    } else if (this.model.kind === 'httpAuth') {
      TextInput({ text: this.editedUsername, placeholder: this.model.userLabel || '' })
        .id('phoneHttpUsername').enableAutoFill(false).fontColor(this.colors.ink)
        .backgroundColor(this.colors.field).width('100%')
        .onChange((value: string) => { this.editedUsername = value; })
      TextInput({ text: this.replacement, placeholder: this.model.passwordLabel || '' })
        .id('phoneHttpPassword').type(InputType.Password).enableAutoFill(false).fontColor(this.colors.ink)
        .backgroundColor(this.colors.field).width('100%')
        .onChange((value: string) => { this.replacement = value; })
        .onSubmit(() => this.choose('allow'))
      if (this.savedUser && !this.editedUsername && !this.replacement) {
        Button({ type: ButtonType.Capsule }) {
          Row({space: 8}) {
            Image($r('app.media.phone_password_key')).width(20).height(20).fillColor(this.colors.accent)
            Text(this.model.positive + ' · ' + this.savedUser).layoutWeight(1)
              .fontSize(14).fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_ALL)
          }.width('100%')
        }.width('100%').constraintSize({minHeight: 48}).backgroundColor(this.colors.field)
          .onClick(() => this.choose('saved'))
      }
    } else if (this.model.kind === 'devices') {
      if (this.deviceList?.status) {
        Text(this.deviceList.status).width('100%').fontSize(14).fontColor(this.colors.subtle)
          .wordBreak(WordBreak.BREAK_WORD)
      }
      ForEach(this.deviceList?.names ?? [], (name: string, index: number) => {
        Button({type:ButtonType.Normal}) {
          Row({space:10}) {
            Text(name).fontSize(16).fontColor(this.colors.ink).layoutWeight(1)
              .wordBreak(WordBreak.BREAK_ALL)
            if (this.picked.includes(index)) {
              Text('✓').fontSize(18).fontColor(this.colors.accent)
            }
          }.width('100%').padding(12)
        }.constraintSize({minHeight:48}).width('100%').borderRadius(16)
          .backgroundColor(this.picked.includes(index) ? this.colors.field : Color.Transparent)
          .accessibilitySelected(this.picked.includes(index))
          .enabled(!this.deviceList?.readOnly && !this.deviceList?.unavailable)
          .onClick(() => this.pickDevice(index))
      }, (name: string, index: number) => String(this.deviceList?.revision) + ':' + index + ':' + name)
      if (this.model.help || this.deviceList?.rescan) {
        Flex({ wrap: FlexWrap.Wrap }) {
          if (this.model.help) { this.actionButton(this.model.help, 'help', false, false) }
          if (this.deviceList?.rescan) { this.actionButton(this.deviceList.rescan, 'rescan', false, false) }
        }.width('100%')
      }
    } else if (this.model.kind === 'chooseAccount') {
      ForEach(this.model.rows || [], (row: PhoneAutofillRow, index: number) => {
        Button({ type: ButtonType.Normal }) {
          Row({space: 12}) {
            Image($r('app.media.phone_password_key')).width(24).height(24).fillColor(this.colors.accent)
            Column({space: 2}) {
              Text(row.title || this.model.positive).fontSize(16).fontColor(this.colors.ink)
                .wordBreak(WordBreak.BREAK_ALL)
              if (row.subtitle) {
                Text(row.subtitle).fontSize(14).fontColor(this.colors.subtle).wordBreak(WordBreak.BREAK_ALL)
              }
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%').padding(12)
        }.width('100%').constraintSize({minHeight:52}).borderRadius(16)
          .backgroundColor(this.colors.field).onClick(() => this.choose(String(index)))
      })
    }
  }

  // Keep actions reachable when the IME, a long site message or a small
  // split-screen window leaves only a few lines for the body.
  @Builder
  confirmation() {
    Flex({direction:FlexDirection.Column}) {
      Scroll() {
        Column({space:12}) {
          if (this.model.kind === 'progress') {
            LoadingProgress().width(28).height(28).color(this.colors.accent)
          } else if (this.model.kind === 'completed') {
            Text('✓').fontSize(24).fontColor(this.colors.accent).accessibilityLevel('no')
          }
          if (this.model.title) {
            Text(this.model.title).width('100%').fontSize(22).lineHeight(28)
              .fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
          }
          if (this.model.body) {
            Text(this.model.body).width('100%').fontSize(14).lineHeight(20)
              .fontColor(this.colors.subtle).wordBreak(WordBreak.BREAK_WORD)
          }
          this.inputFields()
        }.width('100%').alignItems(HorizontalAlign.Start)
          .padding({ left:24, right:24, top:24, bottom:8 })
      }.width('100%').scrollBar(BarState.Auto).flexShrink(1)
      Flex({direction:FlexDirection.RowReverse,wrap:FlexWrap.Wrap,justifyContent:FlexAlign.Start,
        space:{main:LengthMetrics.vp(8),cross:LengthMetrics.vp(8)}}) {
        if (this.model.kind !== 'chooseAccount' && this.model.kind !== 'completed') {
          this.actionButton(this.model.positive, 'allow', false, !this.model.denyPrimary)
        }
        if (this.model.negative) {
          this.actionButton(this.model.negative, 'deny', false, this.model.denyPrimary === true)
        }
      }.width('100%').flexShrink(0).padding({ left:24, right:24, top:12, bottom:24 })
    }.width('calc(100% - 32vp)').height('auto').constraintSize({maxWidth:440,maxHeight:'90%'})
      .borderRadius(28).clip(true).backgroundColor(this.colors.module).id('phoneConfirmation')
  }

  // Keep indices into the native offer, even after filtering or paging.
  private filterPasswords(query: string): void {
    const needle = query.trim().toLowerCase();
    const hits: number[] = [];
    (this.model.rows ?? []).forEach((row: PhoneAutofillRow, index: number) => {
      if (!needle || row.title.toLowerCase().includes(needle) || row.subtitle.toLowerCase().includes(needle)) {
        hits.push(index);
      }
    });
    this.passwordQuery = query;
    this.matches = hits;
    this.pageSize = 32;
  }

  @Builder
  passwordAction(icon: Resource, label: string, action: string, id: string) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 16 }) {
        Image(icon).width(22).height(22).fillColor(this.colors.subtle)
        Text(label).layoutWeight(1).fontSize(16).fontColor(this.colors.ink)
        Image($r('app.media.phone_theme_chevron')).width(20).height(20).fillColor(this.colors.subtle)
      }.width('100%').padding({ left: 12, right: 12, top: 12, bottom: 12 })
    }.id(id).width('100%').constraintSize({ minHeight: 52 }).backgroundColor(Color.Transparent)
      .borderRadius(16).onClick(() => this.choose(action))
  }

  @Builder
  passwordSources() {
    if (this.model.accounts?.length) {
      Text('此网站的密码').fontSize(14).fontColor(this.colors.accent)
        .margin({ left: 12, top: 8, bottom: 4 })
      ForEach(this.model.accounts, (name: string, index: number) => {
        Button({type: ButtonType.Normal}) {
          Row({ space: 16 }) {
            Image($r('app.media.phone_password_key')).width(22).height(22).fillColor(this.colors.accent)
            Column({space: 2}) {
              Text(name).fontSize(16).fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
              Text('••••••••').fontSize(14).fontColor(this.colors.subtle).accessibilityLevel('no')
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%').padding(12)
        }.id('phoneSiteLogin' + index).width('100%').borderRadius(16)
          .backgroundColor(this.colors.field).onClick(() => this.choose(String(index)))
      }, (_name: string, index: number) => 'site:' + index)
      Divider().color(this.colors.outline).margin({ top: 12, bottom: 6 })
    }
    if (this.model.origin?.startsWith('https://')) {
      this.passwordAction($r('app.media.phone_password_key'),
        this.model.accounts?.length ? '使用其他密码…' : '使用 Chromium 保存的密码…', 'all', 'phoneOtherPasswords')
    }
    if (deviceInfo.sdkApiVersion >= 26) {
      this.passwordAction($r('app.media.phone_safety_lock'), '使用鸿蒙密码保险箱…', 'vault', 'phoneSystemVault')
    }
    if (!this.model.privateLogin) {
      this.passwordAction($r('app.media.phone_settings'), '管理密码', 'manage', 'phoneManagePasswords')
    }
  }

  @Builder
  savedPassword(row: PhoneAutofillRow, index: number) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 12 }) {
        Image($r('app.media.phone_password_key')).width(22).height(22).fillColor(this.colors.subtle)
        Column({ space: 4 }) {
          Text(row.title).fontSize(16).fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
          Text(row.subtitle || '无用户名').fontSize(14).fontColor(this.colors.subtle)
            .wordBreak(WordBreak.BREAK_WORD)
          Text(row.kind === 'account' ? 'Google 账号' : '此设备').fontSize(12).fontColor(this.colors.accent)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').padding(12)
    }.id('phoneOtherLogin' + index).width('100%').borderRadius(16).backgroundColor(Color.Transparent)
      .onClick(() => this.choose(String(index)))
  }

  private resizeSheet(room: number, keyboard: number, navigation: number): void {
    if (this.model.kind === 'allPasswords') {
      // Android's AllPasswordsBottomSheet uses a full sheet with a keyboard
      // curtain. Keep the surface behind the IME even between animation frames.
      // Extra scroll range lets the last result clear the keyboard.
      this.sheetRoom = Math.max(0, room - 8);
      this.passwordListInset = Math.max(0, keyboard, navigation);
      return;
    }
    // DialogAlignment.Bottom in the edge-to-edge window uses the physical
    // bottom. The IME height already spans the gesture area.
    this.pinBottom = Math.max(0, keyboard);
    this.sheetRoom = Math.max(0, room - Math.max(this.pinBottom, navigation) - 8);
  }

  private compactPasswordHeader(): boolean {
    return this.model.kind === 'allPasswords' && this.sheetRoom - this.passwordListInset < 240;
  }

  private editPin(value: string): void {
    if (this.pinSubmitted || this.model.pinDigits === undefined) { return; }
    this.pinValue = value;
    this.hasPin = value.length > 0;
    const digits = this.model.pinDigits;
    // Chromium's AuthenticatorGpmArbitraryPinSheetModel requires at least four
    // UTF-16 code units. The original sheet model also checks before accepting.
    this.pinReady = digits > 0 ? value.length === digits && /^[0-9]+$/.test(value) : value.length >= 4;
  }

  private confirmPin(): void {
    if (this.pinSubmitted || !this.pinReady || this.model.allowDisabled || Date.now() - this.shown < 500) { return; }
    this.pinSubmitted = true;
    this.pinReady = false;
    const value = this.pinValue;
    this.pinValue = '';
    this.submitPin(value);
  }

  @Builder
  passkeyPinField() {
    Column({space: 6}) {
      TextInput({ placeholder: this.model.pinDigits ? this.model.pinDigits + ' 位数字 PIN 码' : 'PIN 码' })
        .id('phonePasskeyPin').type(this.model.pinDigits ? InputType.NUMBER_PASSWORD : InputType.Password)
        .maxLength(this.model.pinDigits || undefined)
        .showPasswordIcon(false).showPassword(false).enableAutoFill(false)
        .copyOption(CopyOptions.None).enablePreviewText(false)
        .defaultFocus(true).enableKeyboardOnFocus(true).enterKeyType(EnterKeyType.Done)
        .enabled(!this.model.allowDisabled && !this.pinSubmitted)
        .width('100%').height(54).borderRadius(6).fontSize(20).placeholderFont({size:16})
        .textAlign(TextAlign.Center).letterSpacing(this.model.pinDigits && this.hasPin ? 9 : 0)
        .backgroundColor(Color.Transparent).fontColor(this.colors.ink)
        .border({color: this.pinFocused ? this.colors.accent : this.colors.outline, width: this.pinFocused ? 2 : 1})
        .placeholderColor(this.colors.subtle).caretColor(this.colors.accent)
        .accessibilityText('Google 密码管理工具 PIN 码')
        .onFocus(() => { this.pinFocused = true; }).onBlur(() => { this.pinFocused = false; })
        .onChange((value: string) => this.editPin(value))
        .onSubmit(() => this.confirmPin())
      if (this.model.passkeyError || this.model.pinHint) {
        Text(this.model.passkeyError || this.model.pinHint || '').width('100%').fontSize(13)
          .fontColor(this.model.passkeyError ? $r('sys.color.ohos_id_color_warning') : this.colors.subtle)
      }
    }.width('100%').constraintSize({maxWidth:360}).padding({left:24,right:24,top:8}).flexShrink(0)
  }

  @Builder
  passkeyHeading() {
    if (this.model.providerName && this.sheetRoom >= 280) {
      Image($r('app.media.phone_gpm_key')).width(32).height(16).draggable(false)
      Text(this.model.providerName).fontSize(14).lineHeight(20).fontColor(this.colors.ink)
        .textAlign(TextAlign.Center).margin({top:8})
    }
    Text(this.model.title).fontSize(this.sheetRoom < 280 ? 18 : 24)
      .lineHeight(this.sheetRoom < 280 ? 24 : 32).fontWeight(FontWeight.Normal)
      .textAlign(TextAlign.Center).width('100%').fontColor(this.colors.ink)
      .margin({top:this.model.providerName && this.sheetRoom >= 280 ? 16 : 0})
    if (this.model.origin && !this.model.title.includes(this.model.origin) &&
        !this.model.body?.includes(this.model.origin)) {
      Text(this.model.origin).id('phonePasskeyOrigin').textAlign(TextAlign.Center).fontSize(15)
        .fontWeight(FontWeight.Medium).fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_ALL)
        .width('100%').margin({top:8})
    }
    if (this.model.inProgress) {
      LoadingProgress().width(32).height(32).color(this.colors.accent).margin({top:12})
    }
    if (this.model.body) {
      Text(this.model.body).width('100%').fontSize(15).lineHeight(21)
        .textAlign(this.model.pinDigits !== undefined ? TextAlign.Center : TextAlign.Start)
        .fontColor(this.colors.subtle).margin({top:14}).privacySensitive(!!this.model.providerName)
    }
    if (this.model.passkeyError && this.model.pinDigits === undefined) {
      Text(this.model.passkeyError).fontSize(14).margin({top:12}).fontColor($r('sys.color.ohos_id_color_warning'))
    }
  }

  @Builder
  passkeyAccount() {
    Row({space:14}) {
      Image($r('app.media.phone_passkey')).width(24).height(24).fillColor(this.colors.ink)
      Column({space:2}) {
        Text(this.model.passkeyDisplayName || this.model.username || '').fontSize(16)
          .fontColor(this.colors.ink).maxLines(2).textOverflow({overflow:TextOverflow.Ellipsis})
          .wordBreak(WordBreak.BREAK_ALL).privacySensitive(true)
        if (this.model.username && this.model.passkeyDisplayName && this.model.passkeyDisplayName !== this.model.username) {
          Text(this.model.username).fontSize(14).fontColor(this.colors.subtle)
            .maxLines(2).textOverflow({overflow:TextOverflow.Ellipsis}).wordBreak(WordBreak.BREAK_ALL).privacySensitive(true)
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding(16).constraintSize({minHeight:64}).borderRadius(24)
      .backgroundColor(this.colors.field).margin({top:20})
  }

  @Builder
  passkeyChoices() {
    Column({space:2}) {
      ForEach(this.model.rows || [], (row: PhoneAutofillRow, index: number) => {
        Button({type:ButtonType.Normal}) {
          Row({space:14}) {
            if (row.google || row.kind === 'google') {
              Image($r('app.media.phone_gpm_key')).width(24).height(12)
            } else {
              Image($r('app.media.phone_passkey')).width(24).height(24).fillColor(this.colors.ink)
            }
            Column({space: 2}) {
              Text(row.title).fontSize(16).fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
              if (row.subtitle) {
                Text(row.subtitle).fontSize(14).fontColor(this.colors.subtle).wordBreak(WordBreak.BREAK_WORD)
              }
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%').constraintSize({minHeight:56}).padding({top:14,bottom:14,left:18,right:18})
        }.id('phonePasskeyOption' + index).width('100%').borderRadius(0)
          .backgroundColor(this.colors.field).enabled(!!row.kind && !this.model.allowDisabled)
          .onClick(() => this.choose(row.kind))
      })
    }.width('100%').borderRadius(24).clip(true).margin({top:20})
  }

  @Builder
  passkeyActions() {
    Column() {
      if (this.model.pinForgot || this.model.pinSwitch) {
        Row({space: 4}) {
          if (this.model.offerBiometrics) {
            Button('启用生物验证').id('phonePinBiometrics').fontSize(14).fontColor(this.colors.accent)
              .backgroundColor(Color.Transparent).height(40).layoutWeight(1)
              .enabled(!this.pinSubmitted && !this.model.allowDisabled)
              .onClick(() => this.choose('enableBiometrics'))
          }
          Button(this.model.pinForgot || this.model.pinSwitch || '')
            .id('phonePasskeyPinOption').fontSize(14).fontColor(this.colors.accent)
            .backgroundColor(Color.Transparent).height(40).layoutWeight(1)
            .enabled(!this.pinSubmitted && !this.model.allowDisabled)
            .onClick(() => this.choose(this.model.pinForgot ? 'forgotPin' : 'switchPin'))
        }.width('100%')
      }
      Row({space:8}) {
        if (this.model.alternate) {
          Button(this.model.alternate).id('phonePasskeyAlternate').fontSize(14)
            .constraintSize({maxWidth:'60%'}).height(44).padding({left:10,right:10})
            .backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .enabled(!this.model.allowDisabled).onClick(() => this.choose('other'))
        } else if (this.model.negative || this.model.pinDigits !== undefined) {
          Button(this.model.negative || '取消').id('phonePasskeyCancel').fontSize(14)
            .constraintSize({maxWidth:'50%'}).height(44).padding({left:12,right:12})
            .backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .enabled(!this.pinSubmitted).onClick(() => this.choose('dismiss'))
        }
        Blank()
        if (this.model.positive) {
          Button(this.model.positive).id('phonePasskeyContinue').fontSize(14).fontWeight(FontWeight.Medium)
            .height(42).constraintSize({minWidth:88,maxWidth:'52%'}).padding({left:20,right:20})
            .backgroundColor(this.colors.accent).fontColor(this.colors.onSelected)
            .enabled(!this.model.allowDisabled && !this.pinSubmitted &&
              (this.model.pinDigits === undefined || this.pinReady))
            .onClick(() => {
              if (this.model.pinDigits !== undefined) { this.confirmPin(); }
              else { this.choose('allow'); }
            })
        }
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({left:14,right:24,top:8,bottom:this.pinBottom > 0 ? 8 : 22}).flexShrink(0)
  }

  @Builder
  passkeySheet() {
    Flex({direction:FlexDirection.Column,alignItems:ItemAlign.Center}) {
      Scroll() {
        Column() {
          this.passkeyHeading()
          if (this.model.username || this.model.passkeyDisplayName) {
            this.passkeyAccount()
          }
          if (this.model.qrImage && this.cableState === 'scanning') {
            Image(this.model.qrImage).id('phonePasskeyQR').width(224).constraintSize({maxWidth:'100%'})
              .aspectRatio(1).objectFit(ImageFit.Contain).borderRadius(12).backgroundColor(Color.White)
              .draggable(false).privacySensitive(true).accessibilityText($r('app.string.phone_passkey'))
              .margin({top:16})
          } else if (this.model.qrImage && this.cableState === 'starting') {
            LoadingProgress().height(40).width(40).margin({top:16})
          } else if (this.model.qrImage) {
            Text(this.cableState === 'off' ? $r('app.string.phone_cable_off') :
              this.cableState === 'permission' ? $r('app.string.phone_cable_explain') :
              this.cableState === 'denied' ? $r('app.string.phone_cable_denied') :
              this.cableState === 'expired' ? $r('app.string.phone_cable_expired') :
              $r('app.string.phone_cable_failed')).id('phoneCableState').fontSize(14).lineHeight(20)
              .fontColor(this.colors.subtle).width('100%').margin({top:16})
            Button(this.cableState === 'permission' ? $r('app.string.phone_cable_allow') :
              $r('app.string.phone_cable_retry')).id('phoneCableStart')
              .backgroundColor(this.colors.accent).fontColor(this.colors.onSelected)
              .height(44).margin({top:16}).onClick(() => this.startCable(true))
          }
          if (this.model.help) {
            Text(this.model.help).width('100%').fontSize(14).lineHeight(20)
              .fontColor(this.colors.subtle).margin({top:12})
          }
          if (this.model.rows?.length) {
            this.passkeyChoices()
          }
        }.width('100%').padding({left:24,right:24,top:this.sheetRoom < 280 ? 10 : 28,bottom:12})
      }.width('100%').scrollBar(BarState.Auto).flexShrink(1)
      if (this.model.pinDigits !== undefined) {
        this.passkeyPinField()
      }
      this.passkeyActions()
    }.id('phonePasskeySheet').width('100%').height('auto')
      .constraintSize({maxWidth:560,maxHeight:this.model.pinDigits === undefined ? '88%' : this.sheetRoom})
      .margin({bottom:this.pinBottom}).borderRadius({topLeft:28,topRight:28}).clip(true).backgroundColor(this.colors.module)
  }

  @Builder
  passwordSheet() {
    Flex({direction: FlexDirection.Column}) {
      Column({space: this.compactPasswordHeader() ? 2 : 8}) {
        Row() {
          Text(this.compactPasswordHeader() ? this.model.origin ?? '' : this.model.title)
            .layoutWeight(1).fontSize(this.compactPasswordHeader() ? 14 : 22).fontColor(this.colors.ink)
            .wordBreak(WordBreak.BREAK_WORD)
          Button({type: ButtonType.Circle}) {
            Image($r('app.media.phone_close')).width(22).height(22).fillColor(this.colors.subtle)
          }.id('phoneClosePasswords').width(44).height(44).backgroundColor(Color.Transparent)
            .accessibilityText('关闭').onClick(() => this.answer('dismiss'))
        }.width('100%')
        if (!this.compactPasswordHeader()) {
          Text(this.model.origin ?? '').width('100%').fontSize(14).fontColor(this.colors.subtle)
            .wordBreak(WordBreak.BREAK_WORD)
        }
        if (this.model.kind === 'allPasswords') {
          TextInput({ text: this.passwordQuery, placeholder: '搜索网站或用户名' })
            .id('phonePasswordSearch').width('100%').height(48).borderRadius(24)
            .backgroundColor(this.colors.field).fontColor(this.colors.ink).placeholderColor(this.colors.subtle)
            .enableAutoFill(false).onChange((query: string) => {
              this.filterPasswords(query);
              this.passwordScroll.scrollEdge(Edge.Top);
            })
        }
      }.width('100%').padding({ left: 20, right: 16, top: this.compactPasswordHeader() ? 0 : 12,
        bottom: this.compactPasswordHeader() ? 4 : 12 }).flexShrink(0)
      Scroll(this.passwordScroll) {
        Column({space: 4}) {
          if (this.model.kind === 'passwordSources') {
            this.passwordSources()
          } else {
            if (this.model.body) {
              Text(this.model.body).fontColor(this.colors.subtle).fontSize(14).padding(12)
            }
            if (!this.matches.length && (!this.model.body || this.passwordQuery.trim())) {
              Text(this.passwordQuery.trim() ? '没有匹配的密码' : '没有已保存的网站密码')
                .fontColor(this.colors.subtle).fontSize(15).textAlign(TextAlign.Center).width('100%')
                .padding({ top: 24, bottom: 24 })
            }
            ForEach(this.matches.slice(0, this.pageSize), (index: number) => {
              if (this.model.rows) { this.savedPassword(this.model.rows[index], index) }
            }, (index: number) => 'saved:' + index)
            if (this.matches.length > this.pageSize) {
              Button('显示更多').fontColor(this.colors.accent).backgroundColor(Color.Transparent)
                .width('100%').height(48).onClick(() => { this.pageSize += 32; })
            }
          }
        }.width('100%').alignItems(HorizontalAlign.Start)
          .padding({ left: 12, right: 12, bottom: 24 + this.passwordListInset })
      }.width('100%').align(Alignment.TopStart).scrollBar(BarState.Auto)
        .flexShrink(1).flexGrow(this.model.kind === 'allPasswords' ? 1 : 0)
    }.id('phonePasswordSheet').width('100%').height(this.model.kind === 'allPasswords' ? this.sheetRoom : 'auto')
      .constraintSize({maxWidth: 560, maxHeight: this.model.kind === 'allPasswords' ? this.sheetRoom : '88%'})
      .borderRadius({ topLeft: 28, topRight: 28 }).clip(true).backgroundColor(this.colors.module)
  }

  @Builder
  passwordEditor() {
    Scroll() {
      Column({ space: 12 }) {
        Image($r('app.media.phone_password_key')).width(24).height(24).fillColor(this.colors.accent)
        Text('修改密码').fontSize(22).fontColor(this.colors.ink)
        Text(this.model.origin ?? '').fontSize(14).fontColor(this.colors.subtle)
          .width('100%').textAlign(TextAlign.Center).wordBreak(WordBreak.BREAK_WORD)
        TextInput({ text: this.editedUsername, placeholder: '用户名' }).id('phonePasswordUsername')
          .enableAutoFill(false).onChange((value: string) => { this.editedUsername = value; })
        // Keep the originally submitted password in Chromium. Only an explicit
        // replacement is sent from this editor.
        TextInput({ text: this.replacement, placeholder: '••••••••' }).id('phonePasswordReplacement')
          .type(InputType.Password).enableAutoFill(false).accessibilityText('密码')
          .onChange((value: string) => { this.replacement = value; })
        Row({space:8}) {
          Button('取消').height(40).fontSize(14).fontColor(this.colors.accent)
            .backgroundColor(Color.Transparent).onClick(() => this.choose('dismiss'))
          Button(this.model.positive).height(40).fontSize(14).backgroundColor(this.colors.accent)
            .fontColor(this.colors.onSelected).onClick(() => {
              this.choose(JSON.stringify({username: this.editedUsername, replacement: this.replacement}));
              this.replacement = '';
            })
        }.width('100%').justifyContent(FlexAlign.End)
      }.padding(24).width('100%')
    }.width('90%').constraintSize({maxWidth: 400, maxHeight: '85%'})
      .borderRadius(28).clip(true).backgroundColor(this.colors.module)
  }

  build() {
    WithTheme({colorMode:this.mode,theme:this.colors.arkTheme}) {
      if (this.model.kind === 'passkeySheet') {
        this.passkeySheet()
      } else if (this.model.kind === 'passwordSources' || this.model.kind === 'allPasswords') {
        this.passwordSheet()
      } else if (this.model.kind === 'passwordSave') {
        this.passwordEditor()
      } else if (this.model.kind === 'prompt' || this.model.kind === 'notice' ||
          this.model.kind === 'confirmation' || this.model.kind === 'httpAuth' ||
          this.model.kind === 'progress' || this.model.kind === 'completed' ||
          this.model.kind === 'chooseAccount' || this.model.kind === 'saveAddress' ||
          this.model.kind === 'saveCard' || this.model.kind === 'saveIban' || this.model.kind === 'devices') {
        this.confirmation()
      } else if (this.model.kind === 'pageContext') {
        this.pageContext()
      } else if (this.model.kind === 'httpWarning' || this.model.kind === 'repost') {
        this.navigationWarning()
      } else {
        Scroll() {
          Column({space:12}) {
            if (this.model.kind === 'permission') {
              Row({space:12}) {
                Stack() {
                  Image(this.permissionIcon()).width(24).height(24).fillColor(this.colors.accent)
                    .accessibilityLevel('no')
                }.width(this.model.once ? 40 : 24).height(this.model.once ? 40 : 24)
                  .borderRadius(20).backgroundColor(this.model.once ? this.colors.field : Color.Transparent)
                Text(this.permissionText()).fontSize(this.model.once ? 20 : 16).lineHeight(this.model.once ? 28 : 24)
                  .fontColor(this.colors.ink).layoutWeight(1).wordBreak(WordBreak.BREAK_WORD)
              }.width('100%').alignItems(VerticalAlign.Top)
              if (!this.model.permission) {
                Text(this.model.body || '').width('100%').fontSize(16).lineHeight(24).fontColor(this.colors.ink)
              }
            } else {
              Text(this.model.kind === 'external' ? $r('app.string.phone_external_title') : this.model.title).fontSize(22).lineHeight(28).fontWeight(FontWeight.Medium)
                .fontColor(this.colors.ink).width('100%').wordBreak(WordBreak.BREAK_WORD)
              if (this.model.kind === 'duplicateDownload') {
                Text() {
                  Span(this.model.inProgress ? '要重新开始下载 ' : '要重新下载“')
                  Span(this.model.body || '').fontColor(this.colors.accent).onClick(() => this.answer('view'))
                  Span(this.model.inProgress ? ' 吗？' : '”吗？')
                }.fontSize(16).lineHeight(24).width('100%').fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
              } else {
                Text(this.model.body || '').fontSize(16).lineHeight(24).width('100%')
                  .fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
              }
            }
            if (this.model.precise !== undefined) {
              Row({space:12}) {
                Checkbox().selectedColor(this.colors.accent).select(this.precise).onChange((value: boolean) => { this.precise = value; })
                Text(this.model.accuracyLabel || '').fontSize(16).fontColor(this.colors.ink)
                  .onClick(() => { this.precise = !this.precise; })
              }.width('100%')
            }
            if (this.model.kind === 'permission' && this.model.once) {
              Column({space:6}) {
                this.actionButton(this.model.upgrade ? $r('app.string.phone_site_upgrade_action') : this.model.positive, 'allow', true, false)
                if (this.model.once) { this.actionButton(this.model.once, 'once', true, false) }
                this.actionButton(this.model.upgrade ? $r('app.string.phone_site_keep_action') : this.model.negative || '', 'deny', true, false)
              }.width('100%').margin({top:8})
            } else {
              Flex({wrap:FlexWrap.Wrap,justifyContent:FlexAlign.End,alignItems:ItemAlign.Center}) {
                if (this.model.negative) { this.actionButton(this.model.negative, 'deny', false, false) }
                this.actionButton(this.model.kind === 'external' ? $r('app.string.phone_external_open') : this.model.positive, 'allow', false, true)
              }.width('100%').margin({top:8})
            }
          }.width('100%').padding(24)
        }.width('90%').constraintSize({maxWidth:440,maxHeight:'85%'})
          .scrollBar(BarState.Auto).borderRadius(28).clip(true).backgroundColor(this.colors.module)
      }
    }
  }
}
