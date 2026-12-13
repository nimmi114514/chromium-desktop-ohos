import { PhonePageScroll } from './PhoneMotion';
// Layouts and strings follow Chromium's Android fullscreen_signin, account_picker and history_sync views.
export interface PhoneSigninAccount {
  key: string;
  email: string;
  name?: string;
  given?: string;
}

@CustomDialog
export struct PhoneNotificationDialog {
  controller?: CustomDialogController;
  mode: ThemeColorMode = ThemeColorMode.SYSTEM;
  answer: (enable: boolean) => void = () => {};

  private finish(enable: boolean): void {
    this.controller?.close();
    this.answer(enable);
  }

  build() {
    WithTheme({ colorMode: this.mode }) {
      Column() {
        Scroll() {
          Column() {
            Image($r('app.media.phone_notification_illustration')).width(224).height(245)
              .objectFit(ImageFit.Contain).margin({top:20,bottom:20}).accessibilityLevel('no')
            Text($r('app.string.phone_notification_dialog_title')).width('100%')
              .fontSize(24).lineHeight(32).fontColor($r('app.color.phone_ink'))
            Text($r('app.string.phone_notification_dialog_message')).width('100%')
              .fontSize(16).lineHeight(24).fontColor($r('app.color.phone_ink')).margin({top:12})
          }.width('100%').padding({left:24,right:24})
        }.layoutWeight(1).scrollBar(BarState.Auto)
        Flex({ justifyContent: FlexAlign.End, alignItems: ItemAlign.Center, wrap: FlexWrap.Wrap }) {
          Button($r('app.string.phone_notification_reject_button_text')).fontSize(14)
            .backgroundColor(Color.Transparent).fontColor($r('app.color.phone_accent'))
            .border({width:1,color:$r('app.color.phone_outline')}).margin({right:8})
            .onClick(() => this.finish(false))
          Button($r('app.string.phone_notification_accept_button_text')).fontSize(14)
            .backgroundColor($r('app.color.phone_accent')).fontColor($r('app.color.phone_on_selected'))
            .onClick(() => this.finish(true))
        }.width('100%').padding({left:16,right:16,top:16,bottom:16})
      }.id('phoneNotificationRationale').width('90%').height(476)
        .constraintSize({maxWidth:400,maxHeight:'90%'}).borderRadius(28)
        .backgroundColor($r('app.color.phone_module')).clip(true)
    }
  }
}

@Component
export struct PhoneSigninRow {
  @Prop account: PhoneSigninAccount;
  @Prop expandable: boolean = false;
  select: () => void = () => {};

  build() {
    Button({type: ButtonType.Normal}) {
      Row({space: 16}) {
        Image($r('app.media.phone_account')).width(40).height(40).fillColor($r('app.color.phone_subtle'))
        Column({space: 2}) {
          Text(this.account.name || this.account.email).fontSize(16).maxLines(1)
            .textOverflow({overflow: TextOverflow.Ellipsis}).fontColor($r('app.color.phone_ink'))
          if (this.account.name) {
            Text(this.account.email).fontSize(14).maxLines(1).textOverflow({overflow: TextOverflow.Ellipsis})
              .fontColor($r('app.color.phone_subtle'))
          }
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.expandable) {
          Image($r('app.media.phone_down')).width(24).height(24).fillColor($r('app.color.phone_subtle'))
        }
      }.width('100%')
    }.width('100%').constraintSize({minHeight: 64}).padding(16).borderRadius(16)
      .backgroundColor($r('app.color.phone_tile')).onClick(this.select)
  }
}

@Component
export struct PhoneSigninPage {
  @Prop history: boolean = false;
  @Prop ready: boolean = false;
  @Prop allowed: boolean = false;
  @Prop busy: boolean = false;
  @Prop signedIn: boolean = false;
  @Prop portrait: string = '';
  @Prop account: PhoneSigninAccount = {key: '', email: ''};
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @State private wide: boolean = false;
  choose: () => void = () => {};
  primary: () => void = () => {};
  secondary: () => void = () => {};
  terms: () => void = () => {};

  @Builder
  artwork() {
    if (this.history) {
      Stack() {
        Image($r('app.media.phone_history_sync')).width(267).height(137).objectFit(ImageFit.Contain)
        if (this.portrait) {
          Image(this.portrait).width(48).height(48).borderRadius(24)
        } else {
          Image($r('app.media.phone_account')).width(48).height(48).fillColor($r('app.color.phone_subtle'))
        }
      }
    } else {
      Image($r('app.media.phone_fre_logo')).width(110).height(110).objectFit(ImageFit.Contain)
    }
  }

  @Builder
  heading() {
    Text(this.history ? $r('app.string.phone_history_sync_title') :
      (!this.ready || this.allowed ? $r('app.string.phone_signin_fre_title') : $r('app.string.phone_fre_welcome')))
      .fontSize(24).lineHeight(32).textAlign(TextAlign.Center).fontColor($r('app.color.phone_ink'))
    if (this.history || this.allowed) {
      Text(this.history ? $r('app.string.phone_history_sync_subtitle') : $r('app.string.phone_signin_fre_subtitle'))
        .fontSize(14).lineHeight(20).textAlign(TextAlign.Center).fontColor($r('app.color.phone_subtle')).margin({top:8})
    }
  }

  @Builder
  actions() {
    if (!this.ready || this.busy) {
      LoadingProgress().width(32).height(32).color($r('app.color.phone_accent'))
      if (this.busy) {
        Text($r('app.string.phone_fre_signing_in')).fontSize(14).margin({top:12}).fontColor($r('app.color.phone_subtle'))
      }
    } else if (this.history) {
      Flex({justifyContent:FlexAlign.End, alignItems:ItemAlign.Center, wrap:FlexWrap.Wrap}) {
        Button($r('app.string.phone_history_sync_secondary_action')).backgroundColor(Color.Transparent)
          .fontColor($r('app.color.phone_accent')).onClick(this.secondary)
        Button($r('app.string.phone_history_sync_primary_action')).backgroundColor($r('app.color.phone_accent'))
          .fontColor($r('app.color.phone_on_selected')).onClick(this.primary)
      }.width('100%')
    } else {
      if (this.allowed && this.account.key) {
        PhoneSigninRow({account:this.account, expandable:!this.signedIn,
          select:() => { if (!this.signedIn) { this.choose(); } }}).margin({bottom:16})
      }
      Button(!this.allowed ? $r('app.string.phone_sync_promo_continue') : this.account.key ?
        $r('app.string.phone_sync_promo_continue_as',this.account.given || this.account.name || this.account.email) :
        $r('app.string.phone_signin_add_account_to_device'))
        .width('100%').height(48).fontSize(14).fontWeight(FontWeight.Medium)
        .backgroundColor($r('app.color.phone_accent')).fontColor($r('app.color.phone_on_selected')).onClick(this.primary)
      if (this.allowed && !this.signedIn) {
        Button($r('app.string.phone_signin_fre_stay_signed_out_button')).width('100%').height(48).fontSize(14)
          .backgroundColor(Color.Transparent).fontColor($r('app.color.phone_accent')).onClick(this.secondary)
      }
    }
  }

  @Builder
  footer() {
    if (this.history) {
      Text($r('app.string.phone_history_sync_footer_without_email')).fontSize(12).lineHeight(16)
        .fontColor($r('app.color.phone_subtle')).textAlign(TextAlign.Center)
    } else {
      Text() {
        Span($r('app.string.phone_tos_before'))
        Span($r('app.string.phone_tos_link')).fontColor($r('app.color.phone_accent')).onClick(this.terms)
        Span($r('app.string.phone_tos_after'))
      }.fontSize(12).lineHeight(16).fontColor($r('app.color.phone_subtle')).textAlign(TextAlign.Center)
    }
  }

  build() {
    Column() {
      if (this.wide) {
        Row({space:24}) {
          Column() { this.artwork() }.layoutWeight(1)
          PhonePageScroll({ alignment: Alignment.Center }) {
            Column() {
              this.heading()
              Column() { this.actions() }.width('100%').margin({top:24})
            }.width('100%')
          }
        }.layoutWeight(1).constraintSize({maxWidth:840}).width('100%')
      } else {
        PhonePageScroll({ alignment: Alignment.Center }) {
          Column() {
            Blank().constraintSize({minHeight:24}).layoutWeight(this.history ? 1 : 3)
            this.artwork()
            Column() { this.heading() }.width('100%').margin({top:this.history ? 36 : 24})
            Blank().constraintSize({minHeight:24}).layoutWeight(this.history ? 2 : 5)
            this.actions()
          }.width('100%').constraintSize({minHeight:'100%',maxWidth:520})
        }
      }
      Column() { this.footer() }.width('100%').constraintSize({maxWidth:520}).margin({top:12,bottom:8})
    }.id(this.history ? 'phoneHistorySyncOptIn' : 'phoneFirstRunSignin')
      .width('100%').height('100%').padding({left:24,right:24,top:this.topInset,bottom:this.bottomInset+16})
      .onAreaChange((_previous:Area, area:Area) => { this.wide = Number(area.width) > Number(area.height); })
      .backgroundColor($r('app.color.phone_module'))
  }
}

@Component
export struct PhoneSigninSheet {
  @Prop accounts: PhoneSigninAccount[] = [];
  @Prop selected: PhoneSigninAccount = {key:'', email:''};
  @Prop expanded: boolean = false;
  @Prop failed: boolean = false;
  expand: () => void = () => {};
  choose: (key:string) => void = () => {};
  submit: (key:string) => void = () => {};

  build() {
    Column() {
      Image($r('app.media.phone_chromium')).width(32).height(32).margin({top:8})
      Text(this.failed ? $r('app.string.phone_signin_account_picker_bottom_sheet_error_title') :
        (this.expanded ? $r('app.string.phone_signin_account_picker_dialog_title') :
          $r('app.string.phone_signin_account_picker_bottom_sheet_title'))).fontSize(24).lineHeight(32)
        .textAlign(TextAlign.Center).fontColor($r('app.color.phone_ink')).margin({top:12,bottom:16})
      if (this.failed) {
        Text($r('app.string.phone_signin_account_picker_general_error_subtitle')).fontSize(14)
          .fontColor($r('app.color.phone_subtle')).margin({bottom:16})
      } else if (this.expanded) {
        Column() {
          PhonePageScroll({ fit: true }) {
            Column({space:2}) {
              ForEach(this.accounts,(a:PhoneSigninAccount) => {
                PhoneSigninRow({account:a, select:() => this.choose(a.key)})
              },(a:PhoneSigninAccount) => a.key)
              Button($r('app.string.phone_signin_add_account_to_device')).width('100%').height(52)
                .fontColor($r('app.color.phone_accent')).backgroundColor(Color.Transparent).onClick(() => this.submit(''))
            }
          }
        }.constraintSize({maxHeight:'60%'})
      } else if (this.selected.key) {
        PhoneSigninRow({account:this.selected, expandable:true, select:this.expand})
      }
      if (this.failed || !this.expanded) {
        Button(this.failed ? $r('app.string.phone_signin_account_picker_general_error_button') : (this.selected.key ?
          $r('app.string.phone_sync_promo_continue_as',this.selected.given || this.selected.name || this.selected.email) :
          $r('app.string.phone_signin_add_account_to_device'))).width('100%').height(48).fontSize(14)
          .fontWeight(FontWeight.Medium).backgroundColor($r('app.color.phone_accent'))
          .fontColor($r('app.color.phone_on_selected')).margin({top:8}).onClick(() => this.submit(this.selected.key))
      }
    }.id('phoneSigninPicker').width('100%').padding({left:24,right:24,bottom:24}).constraintSize({maxWidth:600})
  }
}
