import { PhoneColors, menuBlurOptions } from './PhoneThemeColors';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { PhonePageScroll, settingsPageSpring } from './PhoneMotion';
import { PreferenceGroup, PreferenceHeading } from './PhonePreference';
import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';

export interface SiteSearchEngine {
  id: string;
  title: string;
  keyword?: string;
  url?: string;
  site?: string;
  google?: boolean;
  custom?: boolean;
  active?: boolean;
  editable?: boolean;
  urlLocked?: boolean;
  removable?: boolean;
  canDefault?: boolean;
  canActivate?: boolean;
  canDeactivate?: boolean;
}

interface EngineDraft {
  id: string;
  title: string;
  keyword: string;
  url: string;
}

// A custom default stays in Website search so selecting a radio does not
// move its row into the prepopulated list.
const STANDARD = 0;
const ACTIVE = 1;
const INACTIVE = 2;
const MAX_ROWS = 5;

function category(item: SiteSearchEngine, selected: string): number {
  if (!item.custom) { return STANDARD; }
  return item.active || item.id === selected ? ACTIVE : INACTIVE;
}

function selectable(item: SiteSearchEngine, selected: string): boolean {
  return item.id === selected || (!!item.canDefault && category(item, selected) !== INACTIVE);
}

function allowedActions(item: SiteSearchEngine, selected: string): string[] {
  const actions: string[] = [];
  const list = category(item, selected);
  if (list === INACTIVE && item.canActivate) { actions.push('activateEngine'); }
  if (list !== INACTIVE && item.editable) { actions.push('edit'); }
  if (item.id === selected) { return actions; }
  if (item.canDefault) { actions.push('setEngine'); }
  if (list === ACTIVE && item.canDeactivate) { actions.push('deactivateEngine'); }
  if (item.removable) { actions.push('removeEngine'); }
  return actions;
}

function actionTitle(action: string): string {
  switch (action) {
    case 'edit': return '修改';
    case 'setEngine': return '设为默认选项';
    case 'activateEngine': return '激活';
    case 'deactivateEngine': return '停用';
    case 'removeEngine': return '删除';
    default: return '';
  }
}

function validShortcut(keyword: string, id: string, engines: SiteSearchEngine[]): boolean {
  const key = keyword.trim().toLowerCase();
  return !!key && !/\s/.test(key) && !engines.some((engine: SiteSearchEngine) =>
    engine.id !== id && engine.keyword?.toLowerCase() === key);
}

// A shortcut can point to a fixed URL. Only the default search engine
// requires a replacement token. TemplateURLService validates before saving.
function validTemplate(input: string, isDefault: boolean): boolean {
  const text = input.trim();
  if (!text || (isDefault && !text.includes('%s') && !text.includes('{searchTerms}'))) { return false; }
  return /^(?:https?:\/\/)?[^\s\/:?#]+(?::\d+)?(?:[/?#].*)?$/i.test(text) ||
    /^https?:\/\/\[[a-f\d:]+\](?::\d+)?(?:[/?#].*)?$/i.test(text);
}

type EngineReply = (error: string) => void;

@CustomDialog
struct SiteSearchDialog {
  controller?: CustomDialogController;
  colors: PhoneColors = new PhoneColors();
  engines: SiteSearchEngine[] = [];
  selected: string = '';
  target: SiteSearchEngine = { id: '', title: '' };
  removing: boolean = false;
  submit: (command: string, value: string, reply: EngineReply) => void = () => {};
  @State name: string = '';
  @State keyword: string = '';
  @State template: string = '';
  @State saving: boolean = false;
  @State message: string = '';
  @State focused: string = '';
  private visible: boolean = false;

  aboutToAppear(): void {
    this.visible = true;
    this.name = this.target.title;
    this.keyword = this.target.keyword || '';
    this.template = this.target.url || '';
  }

  aboutToDisappear(): void { this.visible = false; }

  private validKeyword(): boolean {
    return validShortcut(this.keyword, this.target.id, this.engines);
  }

  private validUrl(): boolean {
    return !!this.target.urlLocked || this.template === this.target.url ||
      validTemplate(this.template, !!this.target.id && this.selected === this.target.id);
  }

  private ready(): boolean {
    return !this.saving && (this.removing || (!!this.name.trim() && this.validKeyword() && this.validUrl()));
  }

  private confirm(): void {
    if (!this.ready()) { return; }
    const draft: EngineDraft = { id: this.target.id, title: this.name.trim(),
      keyword: this.keyword.trim(), url: this.template.trim() };
    this.saving = true;
    this.submit(this.removing ? 'removeEngine' : 'saveEngine', this.removing ? this.target.id : JSON.stringify(draft),
      (error: string) => {
        if (!this.visible) { return; }
        this.saving = false;
        if (error) { this.message = error; }
        else { this.controller?.close(); }
      });
  }

  @Builder
  input(id: string, label: string, value: () => string, invalid: () => boolean, locked: boolean, next: string) {
    Column() {
      Column() {
        Text(label).fontSize(12).lineHeight(16).width('100%').fontColor(invalid() ?
          $r('sys.color.ohos_id_color_warning') : this.focused === id ? this.colors.accent : this.colors.subtle)
        TextInput({ text: value() }).id(id).width('100%').height(32).padding(0).backgroundColor(Color.Transparent)
          .fontColor(this.colors.ink).fontSize(16).caretColor(this.colors.accent)
          .accessibilityText(label).enabled(!locked && !this.saving)
          .type(id === 'phoneEngineUrl' ? InputType.URL : InputType.Normal)
          .enterKeyType(next ? EnterKeyType.Next : EnterKeyType.Done)
          .onFocus(() => { this.focused = id; })
          .onBlur(() => { if (this.focused === id) { this.focused = ''; } })
          .onChange((text: string) => {
            this.message = '';
            if (id === 'phoneEngineName') { this.name = text; }
            else if (id === 'phoneEngineKeyword') { this.keyword = text; }
            else { this.template = text; }
          })
          .onSubmit(() => {
            if (next) { this.getUIContext().getFocusController().requestFocus(next); }
            else { this.getUIContext().getFocusController().clearFocus(); }
          })
      }.width('100%').padding({ left: 12, right: 12, top: 6, bottom: 4 }).borderRadius(8)
        .opacity(locked ? 0.55 : 1)
        .border({ width: this.focused === id ? 2 : 1, color: invalid() ? $r('sys.color.ohos_id_color_warning') :
          this.focused === id ? this.colors.accent : this.colors.outline })
      Text(invalid() ? '无效' : '').height(20).width('100%').padding({ left: 12 }).fontSize(12).lineHeight(20)
        .fontColor($r('sys.color.ohos_id_color_warning'))
    }.width('100%')
  }

  build() {
    Column() {
      Text(this.removing ? '删除搜索引擎' : this.target.id ? '修改网站搜索引擎' : '添加网站搜索引擎')
        .width('100%').fontSize(22).fontColor(this.colors.ink).margin({ bottom: 20 })
      Scroll() {
        Column() {
          if (this.removing) {
            Text('确定要删除此搜索引擎吗？').fontSize(16).fontColor(this.colors.ink).width('100%')
          } else {
            this.input('phoneEngineName', '名称', () => this.name, () => false, false, 'phoneEngineKeyword')
            this.input('phoneEngineKeyword', '快捷字词', () => this.keyword, () => !!this.keyword.trim() && !this.validKeyword(),
              false, this.target.urlLocked ? '' : 'phoneEngineUrl')
            this.input('phoneEngineUrl', '网址格式（用“%s”代替搜索字词）', () => this.template,
              () => !!this.template.trim() && !this.validUrl(), !!this.target.urlLocked, '')
          }
          if (this.message) {
            Text(this.message).fontSize(14).width('100%').fontColor($r('sys.color.ohos_id_color_warning'))
          }
        }.width('100%')
      }.width('100%').constraintSize({ maxHeight: this.removing ? 120 : 316 }).flexShrink(1)
      Row({ space: 8 }) {
        Button('取消').height(40).backgroundColor(Color.Transparent).fontColor(this.colors.accent)
          .onClick(() => this.controller?.close())
        Button(this.removing ? '删除' : this.target.id ? '保存' : '添加').id('phoneEngineConfirm').height(40)
          .backgroundColor(this.colors.accent).fontColor(this.colors.onSelected).enabled(this.ready())
          .opacity(this.ready() ? 1 : 0.45).onClick(() => this.confirm())
      }.width('100%').justifyContent(FlexAlign.End).margin({ top: 8 })
    }.width('calc(100% - 40vp)').constraintSize({ maxWidth: 480, maxHeight: '92%' }).padding(24).backgroundColor(this.colors.module).borderRadius(28)
  }
}

@Component
export struct PhoneSiteSearch {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop @Watch('refresh') engines: SiteSearchEngine[];
  @Prop selected: string;
  @Prop bottom: number;
  @Prop error: string;
  @Prop @Watch('completed') result: number;
  icons: SiteIcons = new SiteIcons();
  send: (command: string, value: string) => void = () => {};
  @State private sitesExpanded: boolean = false;
  @State private inactiveExpanded: boolean = false;
  @State private busy: boolean = false;
  private dialog?: CustomDialogController;
  private reply?: EngineReply;

  aboutToDisappear(): void {
    this.dialog?.close();
    this.reply = undefined;
  }

  private completed(): void {
    if (!this.busy) { return; }
    this.busy = false;
    const reply = this.reply;
    this.reply = undefined;
    if (reply) { reply(this.error); }
    else if (this.error) { showPhoneNotice(this.getUIContext().getHostContext(), this.error); }
  }

  private refresh(): void {
    if (this.rows(ACTIVE).length <= MAX_ROWS) { this.sitesExpanded = false; }
    if (this.rows(INACTIVE).length <= MAX_ROWS) { this.inactiveExpanded = false; }
  }

  private rows(section: number): SiteSearchEngine[] {
    return this.engines.filter((item: SiteSearchEngine) => category(item, this.selected) === section);
  }

  private visibleSites(): SiteSearchEngine[] {
    const sites = this.rows(ACTIVE);
    if (this.sitesExpanded || sites.length <= MAX_ROWS) { return sites; }
    const visible = sites.slice(0, MAX_ROWS);
    const index = sites.findIndex((item: SiteSearchEngine) => item.id === this.selected);
    if (index >= MAX_ROWS) { visible[MAX_ROWS - 1] = sites[index]; }
    return visible;
  }

  private command(action: string, value: string, reply?: EngineReply): void {
    this.busy = true;
    this.reply = reply;
    this.send(action, value);
  }

  private edit(item: SiteSearchEngine, removing: boolean): void {
    if (this.busy) { return; }
    this.dialog = new CustomDialogController({
      builder: SiteSearchDialog({ colors: this.colors, engines: this.engines, selected: this.selected, target: item,
        removing, submit: (command: string, value: string, reply: EngineReply) => this.command(command, value, reply) }),
      customStyle: true, autoCancel: true, keyboardAvoidMode: KeyboardAvoidMode.DEFAULT
    });
    this.dialog.open();
  }

  private items(item: SiteSearchEngine): MenuElement[] {
    const list: MenuElement[] = [];
    allowedActions(item, this.selected).forEach((action: string) => {
      list.push({ value: actionTitle(action), action: () => {
        if (this.busy) { return; }
        if (action === 'edit' || action === 'removeEngine') { this.edit(item, action === 'removeEngine'); }
        else { this.command(action, item.id); }
      } });
    });
    return list;
  }

  @Builder
  engineLabel(item: SiteSearchEngine) {
    if (item.google) {
      Image($r('app.media.phone_google_g')).width(24).height(24).accessibilityLevel('no')
    } else {
      PhoneSiteIcon({ url: item.site || '', diameter: 24, icons: this.icons,
        fetch: (url: string) => this.send('favicon', url) })
    }
    Column({ space: 2 }) {
      Text(item.title).width('100%').fontSize(16).fontColor(this.colors.ink)
      Text(item.keyword || '').width('100%').fontSize(14).fontColor(this.colors.subtle)
    }.layoutWeight(1)
  }

  @Builder
  row(item: SiteSearchEngine) {
    Row({ space: 8 }) {
      if (selectable(item, this.selected)) {
        Row({ space: 16 }) {
          this.engineLabel(item)
          Radio({ value: item.id, group: 'engine' }).checked(item.id === this.selected)
            .radioStyle({ checkedBackgroundColor: this.colors.accent })
            .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
        }.layoutWeight(1).constraintSize({ minHeight: 48 }).enabled(!this.busy)
          .accessibilityGroup(true).focusable(true).accessibilityRole(AccessibilityRoleType.RADIO)
          .accessibilityText(item.title).accessibilityChecked(item.id === this.selected)
          .onClick(() => {
            if (!this.busy && item.canDefault && item.id !== this.selected) { this.command('setEngine', item.id); }
          })
      } else {
        Row({ space: 16 }) { this.engineLabel(item) }.layoutWeight(1)
      }
      if (allowedActions(item, this.selected).length) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_more')).width(24).height(24).fillColor(this.colors.ink)
        }.width(48).height(48).padding(0).backgroundColor(Color.Transparent).enabled(!this.busy)
          .accessibilityText('更多选项，' + item.title).bindMenu(this.items(item), menuBlurOptions(this.colors))
      }
    }.width('100%').constraintSize({ minHeight: 60 }).padding({ top: 6, bottom: 6, left: 16, right: 6 })
      .backgroundColor(this.colors.module).borderRadius(4)
  }

  @Builder
  list(items: () => SiteSearchEngine[]) {
    ForEach(items(), (item: SiteSearchEngine) => {
      this.row(item)
    }, (item: SiteSearchEngine) => JSON.stringify(item) + (this.selected === item.id ? ':default' : ''))
  }

  @Builder
  more(active: boolean, expanded: () => boolean) {
    Row({ space: 16 }) {
      Image($r('app.media.phone_down')).width(24).height(24).fillColor(this.colors.accent)
        .rotate({ angle: expanded() ? 180 : 0 })
      Text(active ? '更多网站' : '更多无效网站').fontSize(16).fontColor(this.colors.accent)
    }.width('100%').padding({ left: 16, right: 16 }).height(56).backgroundColor(this.colors.module)
      .accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.BUTTON).accessibilityDescription(expanded() ? '已展开' : '已收起')
      .onClick(() => this.getUIContext().animateTo({ curve: settingsPageSpring }, () => {
        if (active) { this.sitesExpanded = !this.sitesExpanded; }
        else { this.inactiveExpanded = !this.inactiveExpanded; }
      }))
  }

  build() {
    PhonePageScroll({ endInset: this.bottom }) {
      Column() {
        PreferenceHeading({ label: '搜索引擎' })
        PreferenceGroup() { this.list(() => this.rows(STANDARD)) }
        PreferenceHeading({ label: '网站搜索' })
        PreferenceGroup() {
          this.list(() => this.visibleSites())
          Row({ space: 16 }) {
            Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.accent)
            Text('添加网站').fontSize(16).fontColor(this.colors.accent)
          }.id('phoneAddSiteSearch').width('100%').height(56).padding({ left: 16, right: 16 })
            .backgroundColor(this.colors.module).accessibilityGroup(true).accessibilityRole(AccessibilityRoleType.BUTTON)
            .enabled(!this.busy).onClick(() => this.edit({ id: '', title: '' }, false))
          if (this.rows(ACTIVE).length > MAX_ROWS) {
            this.more(true, () => this.sitesExpanded)
          }
        }
        if (this.rows(INACTIVE).length) {
          PreferenceHeading({ label: '未使用的快捷字词' })
          PreferenceGroup() {
            this.list(() => this.rows(INACTIVE).slice(0, MAX_ROWS))
            if (this.rows(INACTIVE).length > MAX_ROWS) {
              this.more(false, () => this.inactiveExpanded)
              if (this.inactiveExpanded) { this.list(() => this.rows(INACTIVE).slice(MAX_ROWS)) }
            }
          }
        }
      }.width('100%').padding({ bottom: 16 })
    }
  }
}
