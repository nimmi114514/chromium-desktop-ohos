import { curves } from '@kit.ArkUI';
import { PhoneColors } from './PhoneThemeColors';

// Adapted from Chromium's toolbar_position_top_to_bottom.xml and its reverse.
// Copyright 2025 The Chromium Authors. BSD-style license.
// Approximate Android's AccelerateDecelerateInterpolator on the compositor.
const toolbarMotion = curves.cubicBezierCurve(0.3642, 0, 0.6358, 1);

@Component
export struct AddressBarPreview {
  @Prop bottom: boolean;
  @Prop dark: boolean;

  private highlight(): string { return this.dark ? '#34466E' : '#D9E2FF'; }
  private ink(): string { return this.dark ? '#B4C6FA' : '#465D91'; }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Row().width(88).height(56).borderRadius(28).backgroundColor(this.highlight())
        .position({ x:36, y:24 }).translate({ y:this.bottom ? 57 : 0 })
        .animation({ duration:500, curve:toolbarMotion })
      Stack({ alignContent: Alignment.Top }) {
        Row() {
          Row().width(30).height(5).borderRadius(2.5).backgroundColor(this.highlight())
        }.width(44).height(9).justifyContent(FlexAlign.Center).backgroundColor(this.ink())
          .translate({ y:this.bottom ? 81 : 0 })
          .animation({ duration:500, curve:toolbarMotion })
      }.width(44).height(90).backgroundColor(this.highlight()).borderRadius(3).clip(true)
        .position({ x:58, y:35 })
      Row().width(46).height(92).border({ width:2, color:this.ink(), radius:4 })
        .position({ x:57, y:34 })
    }.id('phoneAddressBarPreview').width(160).height(160).margin({top:16,bottom:16})
      .accessibilityGroup(true).accessibilityText(this.bottom ? '地址栏目前位于底部' : '地址栏目前位于顶部')
  }
}

// Shared search_toolbar used by Android's tablet history and download lists.
@Component
export struct PhoneInlineSearch {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop value: string;
  @Prop hint: ResourceStr;
  change: (text: string) => void = () => {};

  build() {
    Row() {
      TextInput({ text:this.value, placeholder:this.hint })
        .height(40).layoutWeight(1).padding({left:16,right:12}).fontSize(16)
        .fontColor(this.colors.ink).placeholderColor(this.colors.subtle)
        .backgroundColor(Color.Transparent).enterKeyType(EnterKeyType.Search)
        .onChange((text: string) => this.change(text))
      if (this.value) {
        Button({type:ButtonType.Circle}) {
          Image($r('app.media.phone_close')).width(22).height(22).fillColor(this.colors.subtle)
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('清除搜索内容').onClick(() => this.change(''))
      }
    }.width('100%').height(40).borderRadius(20).backgroundColor(this.colors.field)
  }
}

@Builder
function EmptyPreferences(): void {}

// Clip once around the visible rows. Optional entries, search results and
// mixed switch/link lists can change the first or last row at any time.
@Component
export struct PreferenceGroup {
  @BuilderParam content: () => void = EmptyPreferences;

  build() {
    Column({ space: 2 }) {
      this.content()
    }.width('calc(100% - 32vp)').margin({ top: 1, bottom: 1 })
      .borderRadius(16).clip(true)
  }
}

@Component
export struct PreferenceHeading {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;

  build() {
    Text(this.label).width('100%').fontSize(14).fontWeight(FontWeight.Medium)
      .padding({ left: 32, right: 32, top: 16, bottom: 8 }).fontColor(this.colors.subtle)
  }
}

// Pass the current preference as a prop so the visible control, accessibility
// state and next click all follow the same value after a settings update.
@Component
export struct PreferenceRadio {
  @Consume('phoneColors') colors: PhoneColors;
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
        .radioStyle({ checkedBackgroundColor: this.colors.accent })
        .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).width('100%').fontColor(this.colors.ink)
        if (this.detail) {
          Text(this.detail).fontSize(14).width('100%').fontColor(this.colors.subtle)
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
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop detail: string = '';
  @Prop isOn: boolean;
  @Prop available: boolean = true;
  change: (checked: boolean) => void = () => {};

  build() {
    Row({ space: 16 }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontColor(this.colors.ink).width('100%')
        if (this.detail) {
          Text(this.detail).fontSize(14).fontColor(this.colors.subtle).width('100%')
        }
      }.layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.isOn }).selectedColor(this.colors.accent)
        .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
    }.width('100%').constraintSize({ minHeight: this.detail ? 72 : 56 })
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .borderRadius(4).backgroundColor(this.colors.module).enabled(this.available)
      .accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.SWITCH)
      .accessibilityText(this.detail ? this.label + '，' + this.detail : this.label)
      .accessibilityChecked(this.isOn).onClick(() => this.change(!this.isOn))
  }
}

@Component
export struct PreferenceRow {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop summary: string = '';
  open: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontColor(this.colors.ink).width('100%')
        if (this.summary) { Text(this.summary).fontSize(14).fontColor(this.colors.subtle).width('100%') }
      }.width('100%')
    }.width('100%').constraintSize({ minHeight: this.summary ? 72 : 56 })
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .borderRadius(4).backgroundColor(this.colors.module).onClick(() => this.open())
  }
}

@Component
export struct PreferenceValue {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop detail: string;

  build() {
    Column({space:4}) {
      Text(this.label).fontSize(16).width('100%').fontColor(this.colors.ink)
      Text(this.detail).fontSize(14).width('100%').fontColor(this.colors.subtle).copyOption(CopyOptions.LocalDevice)
    }.width('100%').constraintSize({ minHeight: 72 }).justifyContent(FlexAlign.Center)
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .borderRadius(4).backgroundColor(this.colors.module)
  }
}

@Component
export struct PhoneActionButton {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop source: Resource;
  @Prop label: string;
  @Prop available: boolean = true;
  @Prop tint: ResourceColor | undefined = undefined;
  @Prop inMenu: boolean = false;
  activate: () => void = () => {};

  build() {
    if (this.inMenu) {
      Stack() {
        Stack() {
          Image(this.source).width(24).height(24).focusable(false)
            .fillColor(this.available ? (this.tint ?? this.colors.ink) : this.colors.menuIconDisabled)
        }.width(40).height(40).borderRadius(20)
          .backgroundColor(this.available ? this.colors.menuTool : this.colors.menuToolDisabled)
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
        Button({ type: ButtonType.Circle }).width('100%').height(48).padding(0)
          .backgroundColor(Color.Transparent).enabled(this.available).accessibilityText(this.label).onClick(() => this.activate())
      }.layoutWeight(1).height(48)
    } else {
      Button({ type: ButtonType.Circle }) {
        Image(this.source).width(24).height(24).objectFit(ImageFit.Contain).fillColor(this.tint ?? this.colors.ink).focusable(false)
      }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 }).enabled(this.available)
        .opacity(this.available ? 1 : 0.4).accessibilityText(this.label).onClick(() => this.activate())
    }
  }
}
