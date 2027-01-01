import { curves } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';
import { SettingsGroup, SettingsMatch } from './PhoneSettingsSearch';
import { PhonePageScroll, settingsPageSpring } from './PhoneMotion';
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
  @Consume('phoneColors') colors: PhoneColors;
  @Prop searchResult: boolean = false;
  @Prop card: boolean = false;
  @BuilderParam content: () => void = EmptyPreferences;

  build() {
    Column({ space: 2 }) {
      this.content()
    }.width('calc(100% - 32vp)').margin({ top: 1, bottom: this.searchResult ? 9 : 1 })
      .borderRadius(16).clip(true)
      .backgroundColor(this.card ? this.colors.module : Color.Transparent)
  }
}

@Component
export struct PreferenceHeading {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop searchResult: boolean = false;

  build() {
    Text(this.label).width('100%').fontSize(14).fontWeight(FontWeight.Medium)
      .lineHeight(this.searchResult ? '20fp' : undefined)
      .padding({ left: 32, right: 32, top: 16, bottom: this.searchResult ? 16 : 8 }).fontColor(this.colors.subtle)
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
  @Prop highlighted: boolean = false;
  @Prop detail: string = '';
  @Prop isOn: boolean;
  @Prop available: boolean = true;
  @Prop rowStyle: string = 'settings';
  @State private pressed: boolean = false;
  change: (checked: boolean) => void = () => {};

  private press(type: TouchType): void {
    if (type === TouchType.Down) { this.pressed = this.available; }
    if (type === TouchType.Up || type === TouchType.Cancel) { this.pressed = false; }
  }

  private thumbSize(): number {
    return this.pressed && this.available ? 28 : (this.isOn ? 24 : 16);
  }

  // ChromeSwitchPreference's MaterialSwitch. Keep the thumb mounted as the
  // preference changes, including a native rollback of the optimistic value.
  @Builder
  materialSwitch() {
    Stack() {
      // Resizing the Circle remeasures it before the Stack recenters it.
      // Scale around a fixed center to keep the thumb on the track mid-press.
      Circle().width(28).height(28)
        .fill(this.isOn ? this.colors.onSelected : this.colors.outline)
        .scale({ x: this.thumbSize() / 28, y: this.thumbSize() / 28 })
        .translate({ x: this.isOn ? 10 : -10 }).animation({ curve: settingsPageSpring })
    }.width(52).height(32).borderRadius(16)
      .backgroundColor(this.isOn ? this.colors.accent : this.colors.card)
      .border({ width: 2, color: this.isOn ? this.colors.accent : this.colors.outline })
      .animation({ curve: settingsPageSpring })
      .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
  }

  build() {
    Row({ space: 16 }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontColor(this.highlighted ? this.colors.folderInk : this.colors.ink).width('100%')
        if (this.detail) {
          Text(this.detail).fontSize(14).fontColor(this.highlighted ? this.colors.folderInk : this.colors.subtle).width('100%')
        }
      }.layoutWeight(1)
      this.materialSwitch()
    }.width('100%').constraintSize({ minHeight: this.detail ? 72 : (this.rowStyle === 'custom' ? 64 : 56) })
      .padding({ left: this.rowStyle === 'site' ? 20 : 16, right: this.rowStyle === 'site' ? 20 : 16,
        top: 12, bottom: 12 })
      .borderRadius(this.rowStyle === 'custom' ? 16 : 4)
      .backgroundColor(this.rowStyle === 'site' ? Color.Transparent :
        (this.highlighted ? this.colors.folderTile : this.colors.module)).enabled(this.available)
      .accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.SWITCH)
      .accessibilityText(this.detail ? this.label + '，' + this.detail : this.label)
      .accessibilityChecked(this.isOn).onTouch((event: TouchEvent) => this.press(event.type))
      .onClick(() => { if (this.available) { this.change(!this.isOn); } })
  }
}

@Component
export struct PreferenceCheckbox {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop checked: boolean = false;
  @Prop available: boolean = true;
  change: (checked: boolean) => void = () => {};

  build() {
    Row({ space: 16 }) {
      Checkbox().select(this.checked).selectedColor(this.colors.accent).width(20).height(20)
        .shape(CheckBoxShape.ROUNDED_SQUARE)
        .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
      Text(this.label).fontSize(16).fontColor(this.colors.ink).layoutWeight(1)
    }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 56, right: 20, top: 10, bottom: 10 })
      .enabled(this.available).focusable(true).accessibilityGroup(true)
      .accessibilityRole(AccessibilityRoleType.CHECKBOX).accessibilityText(this.label)
      .accessibilityChecked(this.checked)
      .onClick(() => { if (this.available) { this.change(!this.checked); } })
  }
}

@Component
export struct PreferenceRow {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop highlighted: boolean = false;
  @Prop summary: string = '';
  @Prop searchResult: boolean = false;
  open: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontColor(this.highlighted ? this.colors.folderInk : this.colors.ink).width('100%')
          .lineHeight(this.searchResult ? '24fp' : undefined).maxLines(this.searchResult ? 2 : undefined).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.summary) {
          Text(this.summary).fontSize(14).fontColor(this.highlighted ? this.colors.folderInk : this.colors.subtle).width('100%')
            .lineHeight(this.searchResult ? '20fp' : undefined).maxLines(this.searchResult ? 2 : undefined).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }.width('100%')
    }.width('100%').constraintSize({ minHeight: this.summary ? 72 : 56 })
      .padding({ left: 16, right: 16, top: this.searchResult && !this.summary ? 16 : 12,
        bottom: this.searchResult && !this.summary ? 16 : 12 })
      .borderRadius(4).backgroundColor(this.highlighted ? this.colors.folderTile : this.colors.module).onClick(() => this.open())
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
export struct AboutPreference {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop label: string;
  @Prop detail: string;
  @Prop status: string = '';
  @BuilderParam leading: () => void = EmptyPreferences;
  open: () => void = () => {};

  // Android LongClickCopySummaryPreference consumes the long press on the
  // entire row. Keep it separate from navigation and the unlock counter.
  private async copyDetail(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.detail);
      const property = data.getProperty();
      property.shareOption = pasteboard.ShareOption.LOCALDEVICE;
      data.setProperty(property);
      await pasteboard.getSystemPasteboard().setData(data);
    } catch (_) {
      showPhoneNotice(context, '未能复制' + this.label);
      return;
    }
    showPhoneNotice(context, '已复制');
  }

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Row() {
        this.leading()
        Column({ space: 4 }) {
          Text(this.status || this.label).fontSize(16).fontColor(this.colors.ink).width('100%')
          Text(this.status ? this.label + ' ' + this.detail : this.detail)
            .fontSize(14).fontColor(this.colors.subtle).width('100%')
        }.layoutWeight(1)
      }.width('100%')
    }.width('100%').constraintSize({ minHeight: 72 })
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .borderRadius(4).backgroundColor(this.colors.module)
      .onClick(() => this.open())
      .priorityGesture(LongPressGesture({ duration: 500 }).onAction(() => this.copyDetail()))
  }
}

@Component
export struct KernelVersion {
  @Prop label: string;
  @Prop detail: string;
  @Link developerEnabled: boolean;
  private remaining: number = 7;
  private toastId: number = -1;
  private toastRequest: number = 0;

  aboutToAppear(): void {
    // AboutChromeSettings counts taps for this visit only. After unlocking,
    // further taps are silent until the user reopens the About page.
    this.remaining = this.developerEnabled ? -1 : 7;
  }

  private async notifyVersionTap(message: string, duration: number): Promise<void> {
    const request = ++this.toastRequest;
    const prompt = this.getUIContext().getPromptAction();
    if (this.toastId >= 0) {
      try { prompt.closeToast(this.toastId); } catch (_) { /* Already expired. */ }
      this.toastId = -1;
    }
    try {
      const id = await prompt.openToast({ message: message, duration: duration });
      if (request === this.toastRequest) { this.toastId = id; }
      else { prompt.closeToast(id); }
    } catch (_) { /* The window may have closed while the toast was opening. */ }
  }

  private tapVersion(): void {
    if (this.remaining < 0) {
      this.notifyVersionTap('Developer options are already enabled.', 3500);
      return;
    }
    if (!this.remaining) { return; }
    --this.remaining;
    if (!this.remaining) {
      this.developerEnabled = true;
      this.notifyVersionTap('Developer options are now enabled.', 3500);
    } else if (this.remaining < 5) {
      this.notifyVersionTap(this.remaining === 1 ? '1 more tap to enable Developer options.' :
        this.remaining + ' more taps to enable Developer options.', 2000);
    }
  }

  build() {
    AboutPreference({ label: this.label, detail: this.detail, open: () => this.tapVersion() })
      .id('phoneKernelVersion')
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
  @Prop highlight: boolean = false;
  activate: () => void = () => {};

  build() {
    if (this.inMenu) {
      Stack() {
        Stack() {
          Image(this.source).width(24).height(24).focusable(false)
            .fillColor(this.highlight ? this.colors.onSelected :
              this.available ? (this.tint ?? this.colors.ink) : this.colors.menuIconDisabled)
        }.width(40).height(40).borderRadius(20)
          .backgroundColor(this.highlight ? this.colors.selected :
            this.available ? this.colors.menuTool : this.colors.menuToolDisabled)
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

@Component
export struct PhoneSettingsResults {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop groups: SettingsGroup[];
  @Prop @Watch('queryChanged') query: string;
  @Prop bottom: number;
  private scroller: Scroller = new Scroller();

  @Prop topSpacing: number;
  open: (page: string, title: string) => void = () => {};
  help: () => void = () => {};
  clearRecent: () => void = () => {};

  private queryChanged(): void {
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  build() {
    PhonePageScroll({ scroller: this.scroller, endInset: this.bottom }) {
      Column() {
        if (this.groups.length === 0) {
          Image(this.query.trim() ? $r('app.media.phone_settings_no_match') : $r('app.media.phone_settings_zero_state'))
            .width(100).height(100).margin({ top: this.topSpacing, bottom: 18 }).accessibilityLevel('no')
          Text(this.query.trim() ? '找不到任何结果' : '搜索某项设置')
            .fontSize(18).lineHeight(24).fontWeight(FontWeight.Medium).fontColor(this.colors.subtle)
            .constraintSize({ maxWidth: 341 }).textAlign(TextAlign.Center)
          if (this.query.trim()) {
            Button('尝试搜索帮助中心').height(48).fontSize(14).backgroundColor(Color.Transparent)
              .fontColor(this.colors.accent).onClick(() => this.help())
          }
        } else {
          ForEach(this.groups, (group: SettingsGroup) => {
            // ContainmentItemController gives categories 16dp below the
            // heading and adds 8dp after the last row in each section.
            if (!this.query.trim()) {
              Row() {
                Text(group.heading).layoutWeight(1).fontSize(14).fontWeight(FontWeight.Medium)
                  .fontColor(this.colors.subtle).lineHeight('20fp')
                Button('删除').id('phoneDeleteRecentSettings').height(48).fontSize(14)
                  .fontColor(this.colors.accent).backgroundColor(Color.Transparent)
                  .accessibilityText('删除最近用过的设置记录').onClick(() => this.clearRecent())
              }.width('100%').padding({ left: 32, right: 16 }).constraintSize({ minHeight: 52 })
            } else {
              PreferenceHeading({ label: group.heading, searchResult: true })
            }
            PreferenceGroup({ searchResult: true }) {
              ForEach(group.items, (item: SettingsMatch) => {
                PreferenceRow({ label: item.title, summary: item.summary, searchResult: true,
                  open: () => this.open(item.page, item.title) })
              }, (item: SettingsMatch) => item.page + '/' + item.title)
            }
          }, (group: SettingsGroup) => JSON.stringify(group))
        }
      }.width('100%').padding({ bottom: this.groups.length ? 16 : 56 })
    }
  }
}
