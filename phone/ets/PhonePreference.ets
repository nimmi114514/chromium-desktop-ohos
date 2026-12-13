// Shared search_toolbar used by Android's tablet history and download lists.
@Component
export struct PhoneInlineSearch {
  @Prop value: string;
  @Prop hint: ResourceStr;
  change: (text: string) => void = () => {};

  build() {
    Row() {
      TextInput({ text:this.value, placeholder:this.hint })
        .height(40).layoutWeight(1).padding({left:16,right:12}).fontSize(16)
        .fontColor($r('app.color.phone_ink')).placeholderColor($r('app.color.phone_subtle'))
        .backgroundColor(Color.Transparent).enterKeyType(EnterKeyType.Search)
        .onChange((text: string) => this.change(text))
      if (this.value) {
        Button({type:ButtonType.Circle}) {
          Image($r('app.media.phone_close')).width(22).height(22).fillColor($r('app.color.phone_subtle'))
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('清除搜索内容').onClick(() => this.change(''))
      }
    }.width('100%').height(40).borderRadius(20).backgroundColor($r('app.color.phone_field'))
  }
}

// Pass the current preference as a prop so the visible control, accessibility
// state and next click all follow the same value after a settings update.
@Component
export struct PreferenceRadio {
  @Prop label: string;
  @Prop detail: string = '';
  @Prop group: string;
  @Prop value: string;
  @Prop isSelected: boolean;
  @Prop available: boolean = true;
  choose: () => void = () => {};

  build() {
    Row({ space: 16 }) {
      Radio({ value: this.value, group: this.group }).checked(this.isSelected)
        .radioStyle({ checkedBackgroundColor: $r('app.color.phone_accent') })
        .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).width('100%').fontColor($r('app.color.phone_ink'))
        if (this.detail) {
          Text(this.detail).fontSize(14).width('100%').fontColor($r('app.color.phone_subtle'))
        }
      }.layoutWeight(1)
    }.id(this.group === 'theme' ? 'phoneScheme-' + this.value : 'phoneRadio-' + this.group + '-' + this.value)
      .width('100%').constraintSize({ minHeight: 56 }).padding({ left: 20, right: 20, top: 10, bottom: 10 })
      .enabled(this.available).focusable(true).accessibilityGroup(true)
      .accessibilityRole(AccessibilityRoleType.RADIO).accessibilityText(this.label)
      .accessibilityChecked(this.isSelected).onClick(() => this.choose())
  }
}

@Component
export struct PreferenceSwitch {
  @Prop label: string;
  @Prop detail: string = '';
  @Prop isOn: boolean;
  @Prop available: boolean = true;
  change: (checked: boolean) => void = () => {};

  build() {
    Row({ space: 16 }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontColor($r('app.color.phone_ink')).width('100%')
        if (this.detail) {
          Text(this.detail).fontSize(14).fontColor($r('app.color.phone_subtle')).width('100%')
        }
      }.layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.isOn }).selectedColor($r('app.color.phone_accent'))
        .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
    }.width('calc(100% - 32vp)').padding(16).constraintSize({ minHeight: 56 }).margin({ top: 1, bottom: 1 })
      .borderRadius(8).backgroundColor($r('app.color.phone_module')).enabled(this.available)
      .accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.SWITCH)
      .accessibilityText(this.detail ? this.label + '，' + this.detail : this.label)
      .accessibilityChecked(this.isOn).onClick(() => this.change(!this.isOn))
  }
}

@Component
export struct PreferenceRow {
  @Prop label: string;
  @Prop summary: string = '';
  @Prop first: boolean = true;
  @Prop last: boolean = true;
  open: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontColor($r('app.color.phone_ink')).width('100%')
        if (this.summary) { Text(this.summary).fontSize(14).fontColor($r('app.color.phone_subtle')).width('100%') }
      }
    }.width('calc(100% - 32vp)').constraintSize({ minHeight: this.summary ? 72 : 56 }).backgroundColor($r('app.color.phone_module'))
      .borderRadius({ topLeft: this.first ? 16 : 4, topRight: this.first ? 16 : 4, bottomLeft: this.last ? 16 : 4, bottomRight: this.last ? 16 : 4 })
      .padding({ left: 16, right: 16, top: 12, bottom: 12 }).margin({ top: 1, bottom: 1 }).onClick(() => this.open())
  }
}

@Component
export struct PreferenceValue {
  @Prop label: string;
  @Prop detail: string;

  build() {
    Column({space:4}) {
      Text(this.label).fontSize(16).width('100%').fontColor($r('app.color.phone_ink'))
      Text(this.detail).fontSize(14).width('100%').fontColor($r('app.color.phone_subtle')).copyOption(CopyOptions.LocalDevice)
    }.width('calc(100% - 32vp)').padding(16).backgroundColor($r('app.color.phone_module'))
      .borderRadius(8).margin({top:1,bottom:1})
  }
}

@Component
export struct PhoneActionButton {
  @Prop source: Resource;
  @Prop label: string;
  @Prop available: boolean = true;
  @Prop tint: ResourceColor = $r('app.color.phone_ink');
  @Prop inMenu: boolean = false;
  activate: () => void = () => {};

  build() {
    if (this.inMenu) {
      Stack() {
        Stack() {
          Image(this.source).width(24).height(24).focusable(false)
            .fillColor(this.available ? this.tint : $r('app.color.phone_menu_icon_disabled'))
        }.width(40).height(40).borderRadius(20)
          .backgroundColor(this.available ? $r('app.color.phone_menu_tool') : $r('app.color.phone_menu_tool_disabled'))
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
        Button({ type: ButtonType.Circle }).width('100%').height(48).padding(0)
          .backgroundColor(Color.Transparent).enabled(this.available).accessibilityText(this.label).onClick(() => this.activate())
      }.layoutWeight(1).height(48)
    } else {
      Button({ type: ButtonType.Circle }) {
        Image(this.source).width(24).height(24).objectFit(ImageFit.Contain).fillColor(this.tint).focusable(false)
      }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 }).enabled(this.available)
        .opacity(this.available ? 1 : 0.4).accessibilityText(this.label).onClick(() => this.activate())
    }
  }
}
