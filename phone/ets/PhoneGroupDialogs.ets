// Android Chromium 158: TabGroupVisualDataDialogManager, TabGroupCreationDialogManager,
// TabListMediator.renameTabGroup and ActionConfirmationManager.
import { PhoneColors } from './PhoneThemeColors';
import { fadeSurface, popupTransition, settingsPageSpring } from './PhoneMotion';

// TabGroupColorId order, with kUpdateTabGroupColors off. Keep the stored IDs
// independent of theme. Android's picker uses the light swatches in dark mode.
export const COLOR_NAMES: string[] = ['灰色', '蓝色', '红色', '黄色', '绿色', '粉色', '紫色', '青色', '橙色'];
const LIGHT_THEME: string[] = ['#5F6368', '#1A73E8', '#D93025', '#F9AB00', '#188038',
  '#D01884', '#A142F4', '#007B83', '#E8710A'];
const DARK_THEME: string[] = ['#DADCE0', '#8AB4F8', '#F28B82', '#FDD663', '#81C995',
  '#FF8BCB', '#C58AF9', '#78D9EC', '#FCAD70'];

function validColor(id: number): boolean {
  return Number.isInteger(id) && id >= 0 && id < COLOR_NAMES.length;
}

export function groupColorHex(color: number, dark: boolean): string {
  return (dark ? DARK_THEME : LIGHT_THEME)[validColor(color) ? color : 0];
}

// TabGroupColorUtils counts one color per open group in the current model.
export function suggestedGroupColor(used: number[]): number {
  const counts = COLOR_NAMES.map(() => 0);
  for (const id of used) {
    if (validColor(id)) { counts[id]++; }
  }
  let least = 0;
  for (let i = 1; i < counts.length; i++) {
    if (counts[i] < counts[least]) { least = i; }
  }
  return least;
}

function groupDialogTitle(action: string): string {
  switch (action) {
    case 'create': return '新标签页分组';
    case 'rename': return '重命名标签页分组';
    case 'ungroup': return '要取消标签页分组吗？';
    case 'remove': return '要移除标签页并删除分组吗？';
    case 'close': return '要关闭标签页并删除分组吗？';
    case 'delete': return '要删除标签页分组吗？';
    default: return '';
  }
}

function groupDialogButton(action: string): string {
  switch (action) {
    case 'create': return '完成';
    case 'rename': return '继续';
    case 'ungroup': return '取消分组';
    default: return '删除标签页组';
  }
}

@Component
export struct PhoneGroupDialogs {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop action: string;
  @Prop name: string = '';
  @Prop count: number = 1;
  @Prop color: number = 0;
  @Prop dark: boolean = false;
  @Prop incognito: boolean = false;
  @Prop showSyncHint: boolean = false;
  // Provided only when SAVED_TAB_GROUP is an active sync datatype.
  @Prop syncEmail: string = '';
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop windowHeight: number = 0;
  @Prop keyboardHeight: number = 0;
  @Prop @Watch('dismiss') backRequest: number = 0;
  finish: (accepted: boolean, name: string, color: number, stopShowing: boolean) => void = () => {};
  @State private text: string = '';
  @State private picked: number = 0;
  @State private invalid: boolean = false;
  @State private focused: boolean = false;
  @State private stopShowing: boolean = false;
  @State private pickerSpace: number = 240;
  private initialTitle: string = '';
  private finished: boolean = false;

  aboutToAppear(): void {
    this.initialTitle = this.name || this.count + ' 个标签页';
    this.text = this.initialTitle;
    this.picked = validColor(this.color) ? this.color : 0;
  }

  // Window bounds and insets are in vp. ArkUI resolves scroll percentages
  // against the space remaining after margins, so never subtract the IME
  // from a percentage height as well as from the available viewport.
  private dialogHeight(): number {
    return Math.max(0, this.windowHeight - this.topInset - Math.max(this.bottomInset, this.keyboardHeight) - 24);
  }

  private editing(): boolean { return this.action === 'create' || this.action === 'rename'; }

  private description(): string {
    const email = this.incognito ? '' : this.syncEmail;
    if (this.action === 'create') {
      if (this.incognito || !this.showSyncHint) { return ''; }
      return email ? '您的标签页分组会自动保存，并在您所有已登录账号的设备上更新' : '您的标签页分组会自动保存';
    }
    if (this.action === 'rename' || this.action === 'color') { return ''; }
    if (this.action === 'ungroup') {
      return email ? '相应标签页将在此设备上保持打开状态，但系统会从所有已登录 ' + email + ' 的设备中删除该分组' :
        '相应标签页将在此设备上保持打开状态，但分组将被永久删除';
    }
    return email ? '此操作会从已登录 ' + email + ' 的所有设备中删除该分组' : '此操作会将该分组从您的设备中永久删除';
  }

  private dismiss(): void { this.complete(false, false); }

  private complete(positive: boolean, button: boolean): void {
    if (this.finished) { return; }
    const title = this.text.trim();
    if (positive && this.editing() && !title) {
      this.invalid = true;
      this.getUIContext().getFocusController().requestFocus('phoneGroupTitle');
      return;
    }
    this.finished = true;
    // The creation dialog edits an already existing group, including on
    // outside dismissal. An unchanged count label must remain a dynamic title.
    const accepted = positive || this.action === 'create';
    const changed = accepted && this.editing() && title.length > 0 && title !== this.initialTitle;
    this.finish(accepted, changed ? title : this.name, accepted ? this.picked : this.color,
      button && this.stopShowing && !this.incognito);
  }

  private pick(id: number): void {
    this.picked = id;
    if (this.action === 'color') { this.complete(true, false); }
  }

  @Builder
  titleField() {
    Stack({ alignContent: Alignment.TopStart }) {
      TextInput({ text: this.text }).id('phoneGroupTitle').width('100%').height(56)
        .padding({ left: 16, right: 16 }).borderRadius(4).backgroundColor(Color.Transparent)
        .border({ width: this.focused || this.invalid ? 2 : 1, color: this.invalid ?
          $r('sys.color.ohos_id_color_warning') : (this.focused ? this.colors.accent : this.colors.subtle) })
        .fontSize(16).fontColor(this.colors.ink).caretColor(this.colors.accent).accessibilityText('标题')
        .enableAutoFill(false).selectAll(true).defaultFocus(true).enableKeyboardOnFocus(true)
        .enterKeyType(EnterKeyType.Done).onSubmit(() => this.complete(true, true))
        .onChange((value: string) => { this.text = value; this.invalid = false; })
        .onFocus(() => { this.focused = true; }).onBlur(() => { this.focused = false; })
        .onAppear(() => { this.getUIContext().getFocusController().requestFocus('phoneGroupTitle'); })
      Text('标题').fontSize(12).fontColor(this.invalid ? $r('sys.color.ohos_id_color_warning') :
        (this.focused ? this.colors.accent : this.colors.subtle)).backgroundColor(this.colors.menu)
        .padding({ left: 4, right: 4 }).translate({ x: 12, y: '-50%' })
        .accessibilityLevel('no').hitTestBehavior(HitTestMode.None)
    }.width('100%').margin({ top: 16 })
    if (this.invalid) {
      Text('必须提供标题').width('100%').fontSize(12).padding({ left: 16, top: 4 })
        .fontColor($r('sys.color.ohos_id_color_warning'))
    }
  }

  @Builder
  picker() {
    // TabGroupColorPickerContainer uses one row if all nine targets fit,
    // otherwise two rows of five and four. Allow extra wraps in split windows.
    Column() {
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
        ForEach(COLOR_NAMES, (label: string, id: number) => {
          Button({ type: ButtonType.Circle }) {
            Stack() {
              if (this.picked === id) {
                Column().width(34).height(34).borderRadius(9).border({ width: 2, color: this.colors.menu })
              }
            }.width(40).height(40).backgroundColor(groupColorHex(id, this.dark))
              .borderRadius(this.picked === id ? 12 : 20).animation({ curve: settingsPageSpring })
          }.id('phoneGroupColor-' + id).width(48).height(48).padding(0)
            .backgroundColor(Color.Transparent).accessibilityText(label).accessibilityRole(AccessibilityRoleType.RADIO)
            .accessibilityChecked(this.picked === id).onClick(() => this.pick(id))
        }, (label: string) => label)
      }.width(this.pickerSpace >= 432 ? 432 : Math.min(240, this.pickerSpace))
    }.width('100%').margin({ top: this.editing() ? 16 : 0 })
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => { this.pickerSpace = Number(size.width); })
  }

  @Builder
  rememberChoice() {
    Row({ space: 8 }) {
      Checkbox().select(this.stopShowing).selectedColor(this.colors.accent)
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no').focusable(false)
      Text('不再询问').fontSize(14).fontColor(this.colors.subtle)
    }.id('phoneGroupStopShowing').constraintSize({ minHeight: 48 }).margin({ top: 12 })
      .accessibilityGroup(true).accessibilityChecked(this.stopShowing).focusable(true)
      .onClick(() => { this.stopShowing = !this.stopShowing; })
  }

  @Builder
  buttons() {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End, alignItems: ItemAlign.Center }) {
      if (this.action !== 'create') {
        Button('取消').fontSize(14).fontColor(this.colors.accent).height(40)
          .padding({ left: 24, right: 24 }).backgroundColor(Color.Transparent)
          .border({ width: 1, color: this.colors.outline }).margin({ right: 8, top: 4 })
          .onClick(() => this.complete(false, true))
      }
      Button(groupDialogButton(this.action)).id('phoneGroupConfirm').fontSize(14).height(40)
        .fontColor(this.colors.onSelected).backgroundColor(this.colors.accent)
        .padding({ left: 24, right: 24 }).margin({ top: 4 }).onClick(() => this.complete(true, true))
    }.width('100%').margin({ top: 16 })
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .accessibilityLevel('no').onClick(() => this.dismiss()).transition(fadeSurface())
      Stack() {
        Scroll() {
          Column({ space: 0 }) {
            if (this.action !== 'color') {
              Text(groupDialogTitle(this.action)).fontSize(22).fontColor(this.colors.ink).width('100%')
              if (this.description()) {
                Text(this.description()).width('100%').fontSize(14).lineHeight('20fp')
                  .fontColor(this.colors.subtle).margin({ top: this.editing() ? 8 : 16 })
              }
              if (this.editing()) {
                this.titleField()
                this.picker()
              } else if (!this.incognito) {
                this.rememberChoice()
              }
              this.buttons()
            } else {
              this.picker()
            }
          }.width('100%').alignItems(HorizontalAlign.Start)
            .padding(this.action === 'color' ? 10 : 24)
        }.id('phoneGroupDialog').width('calc(100% - 48vp)')
          .constraintSize({ maxWidth: this.action === 'color' ? 260 : (this.editing() ? 480 : 400),
            maxHeight: this.dialogHeight() })
          .backgroundColor(this.colors.menu).borderRadius(this.action === 'color' ? 16 : 28)
          .clip(true).transition(popupTransition())
      }.width('100%').height(this.dialogHeight()).margin({ top: this.topInset + 12 })
        .hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }
}
