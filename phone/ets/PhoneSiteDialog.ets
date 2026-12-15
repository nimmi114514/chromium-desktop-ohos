import { PhoneColors } from './PhoneThemeColors';
import { LengthMetrics } from '@kit.ArkUI';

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

export interface SiteDialogModel {
  selectedText?: string;
  anchorWidth?: number;
  hasLoginForm?: boolean;
  accounts?: string[];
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
  permission?: string;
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
  @State precise: boolean = false;
  @State private editedUsername: string = '';
  @State private replacement: string = '';
  private shown: number = 0;

  aboutToAppear(): void {
    this.precise = this.model.precise === true;
    this.editedUsername = this.model.username ?? '';
    this.shown = Date.now();
  }

  private choose(decision: string): void {
    if (Date.now() - this.shown < 500) { return; }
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
      .onClick(() => this.choose(decision))
  }

  @Builder
  httpButton(label: string, decision: string, primary: boolean) {
    Button({ type: ButtonType.Capsule }) {
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
        .fontColor(primary ? this.colors.onSelected : this.colors.accent)
    }.constraintSize({ minHeight: 40, maxWidth: '100%' })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .backgroundColor(primary ? this.colors.accent : Color.Transparent)
      .border({ width: primary ? 0 : 1, color: this.colors.outline, radius: 24 })
      .id(primary ? 'httpWarningBack' : 'httpWarningContinue')
      .onClick(() => this.choose(decision))
  }

  @Builder
  httpWarning() {
    Flex({ direction: FlexDirection.Column }) {
      Scroll() {
        Column({ space: 12 }) {
          Text(this.model.title).width('100%').fontSize(22).lineHeight(28)
            .fontColor(this.colors.ink).wordBreak(WordBreak.BREAK_WORD)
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
        this.httpButton(this.model.positive, 'back', true)
        this.httpButton(this.model.negative || '', 'continueHttp', false)
      }.width('100%').flexShrink(0).padding({ left: 24, right: 24, top: 12, bottom: 24 })
    }.width('calc(100% - 32vp)').height('auto')
      .constraintSize({ maxWidth: 480, maxHeight: '90%' }).borderRadius(28)
      .clip(true).backgroundColor(this.colors.module).id('httpWarningDialog')
  }

  @Builder
  pageContext() {
    Column() {
      if (this.model.title || this.model.body) {
        Column({ space: 4 }) {
          if (this.model.title) {
            Text(this.model.title).width('100%').fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor(this.colors.ink).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          if (this.model.body) {
            Text(this.model.body).width('100%').fontSize(14).fontColor(this.colors.subtle)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.width('100%').padding({ left: 24, right: 24, top: 20, bottom: 12 })
        Divider().color(this.colors.outline)
      }
      Scroll() {
        Column() {
          ForEach(this.model.actions || [], (action: PhoneMenuAction) => {
            Button({ type: ButtonType.Normal }) {
              Text(action.key === 'shareLink' ? $r('app.string.phone_context_share_link') :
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
      if (this.model.kind === 'passwordSave') {
        this.passwordEditor()
      } else if (this.model.kind === 'pageContext') {
        this.pageContext()
      } else if (this.model.kind === 'httpWarning') {
        this.httpWarning()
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
            if (this.model.kind === 'permission' && this.model.permission === 'clipboard') {
              Row({space:8}) {
                if (this.model.negative) { this.actionButton(this.model.negative, 'deny', false, false) }
                PasteButton({ text: PasteDescription.PASTE, buttonType: ButtonType.Capsule })
                  .height(44).onClick((_event: ClickEvent, result: PasteButtonOnClickResult) => {
                    if (result === PasteButtonOnClickResult.SUCCESS) { this.answer(this.model.once ? 'once' : 'allow'); }
                  })
              }.width('100%').justifyContent(FlexAlign.End)
            } else if (this.model.kind === 'permission' && this.model.once) {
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
