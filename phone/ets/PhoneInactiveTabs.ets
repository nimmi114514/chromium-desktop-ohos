// ArchivedTabsDialogCoordinator, TabArchiveSettingsFragment and the zh-CN
// tab_ui strings from Android Chromium 158. The parent owns the archive.
import { PhoneTab } from './PhoneTabStrip';
import { PhoneColors } from './PhoneThemeColors';
import { PhoneActionButton, PreferenceGroup, PreferenceRadio, PreferenceSwitch } from './PhonePreference';
import { PhoneEdgeStretch, PhonePageScroll, PhoneSwipeDismiss, menuTransition, popupTransition,
  settingsSearchTransition } from './PhoneMotion';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { tabColumns, WIDE_CONTENT_WIDTH } from './PhoneLayout';
import { image } from '@kit.ImageKit';
import { SavedTabPreview } from './PhoneTabPreviews';

// Android TabUtils scales by max(cardWidth/imageWidth, cardHeight/imageHeight).
// Cover centers the horizontal crop. For tall pages keep the image at its
// full scaled height so the card clips the bottom, not the top of the page.
@Builder
export function PhoneGridThumbnail(source: string | image.PixelMap, aspect: number, cardAspect: number,
  sync: boolean, failed?: () => void) {
  if (aspect > 0 && aspect < cardAspect) {
    Image(source).width('100%').aspectRatio(aspect).constraintSize({ maxHeight: 10000 })
      .position({ x: 0, y: 0 }).objectFit(ImageFit.Cover).draggable(false).syncLoad(sync)
      .onError(() => { failed?.(); })
  } else {
    Image(source).width('100%').height('100%').objectFit(ImageFit.Cover).draggable(false).syncLoad(sync)
      .onError(() => { failed?.(); })
  }
}

interface InactiveCard {
  key: string;
  members: PhoneTab[];
}

// Preserve the model's order. A group is one item in the toolbar, but contributes
// all its tabs to the confirmation for Close All.
function inactiveCards(tabs: PhoneTab[]): InactiveCard[] {
  const groups = new Map<string, InactiveCard>();
  const cards: InactiveCard[] = [];
  tabs.forEach((tab: PhoneTab) => {
    const key = tab.group ? 'g:' + tab.group : 't:' + tab.id;
    const group = groups.get(key);
    if (group) {
      group.members.push(tab);
    } else {
      const card: InactiveCard = { key: key, members: [tab] };
      cards.push(card);
      if (tab.group) { groups.set(key, card); }
    }
  });
  return cards;
}

function inactiveNotice(days: number, duplicates: boolean, autoClose: boolean): string {
  if (days <= 0) { return ''; }
  return (duplicates ? '重复的标签页和分组或' : '') + '已闲置 ' + days + ' 天的标签页和分组会移至此处' +
    (autoClose ? '，并会在 3 个月后关闭' : '') + '。您随时可在';
}

@Component
export struct PhoneInactiveTabs {
  @Consume('phoneColors') colors: PhoneColors;
  @Link scene: string;
  @Prop @Watch('refreshCards') tabs: PhoneTab[] = [];
  @Prop @Watch('back') backRequest: number = 0;
  @Prop days: number = 21;
  @Prop duplicates: boolean = false;
  @Prop autoClose: boolean = false;
  @Prop notice: boolean = true;
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop windowWidth: number = 0;
  @Prop thumbnailRatio: number = 0.85;
  @Prop largeScreen: boolean = false;
  icons: SiteIcons = new SiteIcons();
  fetch: (url: string) => void = () => {};
  preview: (tab: PhoneTab) => SavedTabPreview | undefined = () => undefined;
  onAction: (action: string, ids: number[]) => void = () => {};
  onSetting: (key: string, value: number) => void = () => {};
  @State private cards: InactiveCard[] = [];
  @State private menu: boolean = false;
  @State private selecting: boolean = false;
  @State private selected: string[] = [];
  @State private confirming: boolean = false;
  private settingsOnly: boolean = false;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.settingsOnly = this.scene === 'settings';
    this.cards = inactiveCards(this.tabs);
  }

  private refreshCards(): void {
    const cards = inactiveCards(this.tabs);
    // Invalidate a pending close-all when its targets have changed, not when
    // a title or thumbnail refreshes underneath the confirmation.
    if (this.confirming && (cards.length !== this.cards.length || cards.some((card: InactiveCard, i: number) =>
      card.key !== this.cards[i].key || card.members.length !== this.cards[i].members.length ||
      card.members.some((tab: PhoneTab, j: number) => tab.id !== this.cards[i].members[j].id)))) {
      this.confirming = false;
    }
    this.cards = cards;
    this.selected = this.selected.filter((key: string) =>
      this.cards.some((card: InactiveCard) => card.key === key));
    if (!this.tabs.length && this.scene === 'list') { this.scene = ''; }
  }

  private back(): void {
    if (this.confirming) { this.confirming = false; }
    else if (this.menu) { this.menu = false; }
    else if (this.scene === 'settings') { this.scene = !this.settingsOnly && this.tabs.length ? 'list' : ''; }
    else if (this.selecting) { this.selecting = false; this.selected = []; }
    else { this.scene = ''; }
  }

  private choose(key: string): void {
    this.selected = this.selected.includes(key) ?
      this.selected.filter((old: string) => old !== key) : this.selected.concat([key]);
  }

  private act(action: string, cards: InactiveCard[]): void {
    const ids: number[] = [];
    cards.forEach((item: InactiveCard) => item.members.forEach((tab: PhoneTab) => { ids.push(tab.id); }));
    if (!ids.length) { return; }
    this.confirming = false;
    this.menu = false;
    this.selecting = false;
    this.selected = [];
    this.onAction(action, ids);
  }

  private applySelection(action: string): void {
    this.act(action, this.cards.filter((card: InactiveCard) => this.selected.includes(card.key)));
  }

  private title(card: InactiveCard): string {
    const first = card.members[0];
    if (first.group) { return first.groupName || card.members.length + ' 个标签页'; }
    return first.title || first.url;
  }

  @Builder
  inactiveToolbar(settings: boolean) {
    Row() {
      PhoneActionButton({ source: $r('app.media.phone_back'), label: !settings && this.selecting ? '取消选择' : '返回',
        activate: () => this.back() })
      Text(settings ? '已停用' : (this.selecting ? (this.selected.length ? '已选择 ' + this.selected.length + ' 项' :
        '选择标签页') : this.cards.length + ' 个闲置标签页')).fontSize(settings ? 22 : 20)
        .fontColor(this.colors.ink).layoutWeight(1).margin({ left: settings ? 8 : 4 })
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (settings) {
        PhoneActionButton({ source: $r('app.media.phone_menu_help'), label: '帮助和反馈',
          activate: () => this.onAction('help', []) })
      } else {
        PhoneActionButton({ source: $r('app.media.phone_more'), label: '更多选项',
          activate: () => { this.menu = true; } }).id('phoneInactiveMore')
      }
    }.height(56 + this.topInset).width('100%').padding({ top: this.topInset, left: 4 })
  }

  @Builder
  noticeCard() {
    Row() {
      Image($r('app.media.phone_inactive_tabs')).width(24).height(24).fillColor(this.colors.accent)
        .margin({ left: 12, right: 12 }).accessibilityLevel('no')
      Text() {
        Span(inactiveNotice(this.days, this.duplicates, this.autoClose))
        Span('设置').fontColor(this.colors.accent).decoration({ type: TextDecorationType.Underline,
          color: this.colors.accent }).onClick(() => { this.scene = 'settings'; })
        Span('中更改此设置。')
      }.fontSize(14).lineHeight('20fp').fontColor(this.colors.ink).layoutWeight(1)
      PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭提示',
        activate: () => this.onAction('dismissNotice', []) })
    }.id('phoneInactiveNotice').width('100%').padding({ top: 12, bottom: 12 }).borderRadius(16)
      .backgroundColor(this.colors.hubSwitch)
  }

  @Builder
  thumbnail(tab: PhoneTab) {
    Stack() {
      if (this.preview(tab)) {
        PhoneGridThumbnail(this.preview(tab)!.source, this.preview(tab)!.aspect, this.thumbnailRatio, false)
      } else {
        PhoneSiteIcon({ url: tab.url, diameter: 32, icons: this.icons, fetch: this.fetch })
      }
    }.width('100%').height('100%').backgroundColor(this.colors.page).clip(true)
  }

  @Builder
  groupImage(card: InactiveCard) {
    Grid() {
      ForEach(card.members.slice(0, 4), (tab: PhoneTab, index: number) => {
        GridItem() {
          if (index === 3 && card.members.length > 4) {
            Text('+' + (card.members.length - 3)).fontSize(18).fontColor(this.colors.ink)
          } else { this.thumbnail(tab) }
        }.borderRadius(8).clip(true)
      }, (tab: PhoneTab) => String(tab.id))
    }.columnsTemplate('1fr 1fr').rowsTemplate('1fr 1fr').columnsGap(4).rowsGap(4)
      .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  tile(card: InactiveCard) {
    PhoneSwipeDismiss({ enabledSwipe: !this.selecting,
      dismiss: () => this.act('close', [card]) }) {
      Column() {
        Row({ space: 7 }) {
          if (card.members[0].group) {
            Image($r('app.media.phone_hub_groups')).width(18).height(18).fillColor(this.colors.ink)
          } else {
            PhoneSiteIcon({ url: card.members[0].url, diameter: 20, icons: this.icons, fetch: this.fetch })
          }
          Text(this.title(card)).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontColor(this.colors.ink).fontSize(14).fontWeight(FontWeight.Medium)
          if (this.selecting) {
            Checkbox().select(this.selected.includes(card.key)).selectedColor(this.colors.accent)
              .hitTestBehavior(HitTestMode.None).focusable(false).accessibilityLevel('no')
          } else {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.phone_close')).width(18).height(18).fillColor(this.colors.subtle)
            }.width(32).height(32).padding(0).backgroundColor(Color.Transparent)
              .accessibilityText(card.members[0].group ? '关闭标签页组' : '关闭标签页')
              .onClick(() => this.act('close', [card]))
          }
        }.height(40).width('100%').padding({ left: 10, right: 4 })
        Stack() {
          if (card.members[0].group) { this.groupImage(card) }
          else { this.thumbnail(card.members[0]) }
        }.width('100%').aspectRatio(this.thumbnailRatio).clip(true).hitTestBehavior(HitTestMode.None)
          .borderRadius({ topLeft: 12, topRight: 12, bottomLeft: 20, bottomRight: 20 })
      }.id('phoneInactiveCard-' + card.members[0].id).width('100%').padding({ left: 4, right: 4, bottom: 4 })
        .backgroundColor(this.selected.includes(card.key) ? this.colors.folderTile : this.colors.card)
        .borderRadius(24).accessibilityGroup(this.selecting)
        .accessibilityChecked(this.selecting && this.selected.includes(card.key)).onClick(() => {
          if (this.selecting) { this.choose(card.key); }
          else { this.act('open', [card]); }
        })
    }
  }

  @Builder
  listPage() {
    Column() {
      this.inactiveToolbar(false)
      PhoneEdgeStretch({ scroller: this.scroller }) {
        Grid(this.scroller) {
          if (this.notice && this.days > 0) {
            GridItem() { this.noticeCard() }
              .columnStart(0).columnEnd(tabColumns(this.largeScreen, this.windowWidth).split(' ').length - 1)
          }
          ForEach(this.cards, (card: InactiveCard) => {
            GridItem() { this.tile(card) }
          }, (card: InactiveCard) => card.key + ':' + card.members.map((tab: PhoneTab) =>
            String(tab.id) + ':' + tab.title + ':' + (tab.groupName || '') + ':' + (tab.previewKey || '')).join('|'))
        }.id('phoneInactiveGrid').columnsTemplate(tabColumns(this.largeScreen, this.windowWidth))
          .columnsGap(16).rowsGap(16).edgeEffect(EdgeEffect.None).width('100%').layoutWeight(1)
          .padding({ left: 16, right: 16, top: 8, bottom: 16 })
      }
      Row() {
        Button('全部关闭').id('phoneInactiveCloseAll').width('100%').height(40).fontSize(14)
          .fontWeight(FontWeight.Medium).fontColor(this.colors.onSelected).backgroundColor(this.colors.accent)
          .enabled(this.tabs.length > 0).onClick(() => { this.confirming = true; })
      }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: Math.max(16, this.bottomInset) })
    }.width('100%').height('100%').backgroundColor(this.colors.toolbar)
      .accessibilityLevel(this.menu || this.confirming || this.scene === 'settings' ? 'no-hide-descendants' : 'auto')
  }

  @Builder
  item(label: string, enabled: boolean, activate: () => void) {
    Button({ type: ButtonType.Normal }) {
      Text(label).width('100%').fontSize(16).fontColor(this.colors.ink)
    }.width('100%').height(48).padding({ left: 16, right: 16 }).backgroundColor(Color.Transparent)
      .enabled(enabled).opacity(enabled ? 1 : 0.38).onClick(() => {
        this.menu = false;
        activate();
      })
  }

  @Builder
  actions() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Column().width('100%').height('100%').accessibilityLevel('no').onClick(() => { this.menu = false; })
      Scroll() {
        Column() {
          if (this.selecting) {
            this.item('恢复标签页', this.selected.length > 0, () => this.applySelection('restore'))
            this.item('关闭标签页', this.selected.length > 0, () => this.applySelection('close'))
          } else {
            this.item('全部恢复', this.tabs.length > 0, () => this.act('restore', this.cards))
            this.item('选择内容', this.tabs.length > 0, () => { this.selecting = true; })
            this.item('设置', true, () => { this.scene = 'settings'; })
          }
        }.width('100%')
      }.id('phoneInactiveMenu').width(248).constraintSize({ maxWidth: 'calc(100% - 12vp)',
        maxHeight: 'calc(100% - ' + (this.topInset + this.bottomInset + 12) + 'vp)' })
        .borderRadius(24).clip(true).backgroundColor(this.colors.menu)
        .shadow({ radius: 6, color: '#30000000', offsetY: 2 })
        .margin({ top: this.topInset + 6, right: 6 }).transition(menuTransition(false))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }

  @Builder
  closeDialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#66000000').onClick(() => { this.confirming = false; })
      Column({ space: 16 }) {
        Text('要关闭 ' + this.tabs.length + ' 个闲置标签页吗？').fontSize(22).fontColor(this.colors.ink).width('100%')
        Text('您可随时从历史记录中重新打开它们').fontSize(14).fontColor(this.colors.subtle).width('100%')
        Row({ space: 8 }) {
          Button('取消').fontSize(14).fontColor(this.colors.accent).backgroundColor(Color.Transparent)
            .onClick(() => { this.confirming = false; })
          Button('全部关闭').fontSize(14).fontColor(this.colors.onSelected).backgroundColor(this.colors.accent)
            .onClick(() => this.act('close', this.cards))
        }.width('100%').justifyContent(FlexAlign.End)
      }.id('phoneInactiveConfirm').width('calc(100% - 48vp)').constraintSize({ maxWidth: 400 })
        .padding(24).backgroundColor(this.colors.menu).borderRadius(28).transition(popupTransition())
    }.width('100%').height('100%')
  }

  @Builder
  settingsPage() {
    Column() {
      this.inactiveToolbar(true)
      Column() {
        PhoneInactiveSettings({ bottomInset: this.bottomInset, days: this.days,
          duplicates: this.duplicates, autoClose: this.autoClose, onSetting: this.onSetting })
      }.width('100%').constraintSize({ maxWidth: WIDE_CONTENT_WIDTH }).layoutWeight(1)
    }.id('phoneInactiveSettings').width('100%').height('100%').backgroundColor(this.colors.ntp)
      .transition(settingsSearchTransition(this.largeScreen))
  }

  build() {
    Stack() {
      if (!this.settingsOnly) { this.listPage() }
      if (this.scene === 'settings') { this.settingsPage() }
      if (this.menu) { this.actions() }
      if (this.confirming) { this.closeDialog() }
    }.id('phoneInactiveTabs').width('100%').height('100%')
  }
}

// Both Settings and the archived tab grid use the same live preferences.
@Component
export struct PhoneInactiveSettings {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop bottomInset: number = 0;
  @Prop days: number = 21;
  @Prop duplicates: boolean = false;
  @Prop autoClose: boolean = false;
  onSetting: (key: string, value: number) => void = () => {};

  build() {
    PhonePageScroll({ endInset: this.bottomInset }) {
      Column() {
        Text('选择何时自动将标签页和标签页分组移至“闲置”部分。').width('100%')
          .fontSize(14).fontColor(this.colors.subtle).padding({ left: 32, right: 32, top: 16, bottom: 20 })
        PreferenceGroup() {
          Column() {
            ForEach([0, 7, 14, 21], (value: number) => {
              PreferenceRadio({ label: value === 0 ? '一律不' : '闲置 ' + value + ' 天后',
                group: 'inactive', value: String(value), isSelected: this.days === value,
                choose: () => this.onSetting('days', value) })
            }, (value: number) => String(value))
          }.width('100%').padding({ left: 16 }).backgroundColor(this.colors.module).borderRadius(4)
          PreferenceSwitch({ label: '归档重复的标签页', detail: '现在，所有重复的标签页也将归档，最近使用的副本除外。',
            isOn: this.days > 0 && this.duplicates, available: this.days > 0,
            change: (on: boolean) => this.onSetting('duplicates', on ? 1 : 0) })
          PreferenceSwitch({ label: '自动关闭闲置标签页', detail: '闲置标签页和分组将在 3 个月后关闭',
            isOn: this.days > 0 && this.autoClose, available: this.days > 0,
            change: (on: boolean) => this.onSetting('autoClose', on ? 1 : 0) })
        }
      }.width('100%').padding({ bottom: 16 })
    }
  }
}
