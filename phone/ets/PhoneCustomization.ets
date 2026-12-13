import { PhonePageScroll, PhoneEdgeStretch, PhoneMotionFrame, settingsPageSpring } from './PhoneMotion';
// Phone counterpart of chrome/browser/ntp_customization's Android bottom sheets.
export interface ThemeTile { id: string; title: string; preview: string }
export interface HomeTheme { url?: string; collection?: string; daily?: boolean; token?: string; refreshAfter?: number }
export interface Palette { name: string; primary: Resource; surface: Resource; accent: Resource; title: string }
export const PALETTES: Palette[] = [
  { name: 'blue', title: '蓝色', primary: $r('app.color.ntp_blue_primary'), surface: $r('app.color.ntp_blue_surface'), accent: $r('app.color.ntp_blue_accent') },
  { name: 'aqua', title: '水绿色', primary: $r('app.color.ntp_aqua_primary'), surface: $r('app.color.ntp_aqua_surface'), accent: $r('app.color.ntp_aqua_accent') },
  { name: 'green', title: '绿色', primary: $r('app.color.ntp_green_primary'), surface: $r('app.color.ntp_green_surface'), accent: $r('app.color.ntp_green_accent') },
  { name: 'viridian', title: '翠绿色', primary: $r('app.color.ntp_viridian_primary'), surface: $r('app.color.ntp_viridian_surface'), accent: $r('app.color.ntp_viridian_accent') },
  { name: 'citron', title: '香橼黄', primary: $r('app.color.ntp_citron_primary'), surface: $r('app.color.ntp_citron_surface'), accent: $r('app.color.ntp_citron_accent') },
  { name: 'orange', title: '橙色', primary: $r('app.color.ntp_orange_primary'), surface: $r('app.color.ntp_orange_surface'), accent: $r('app.color.ntp_orange_accent') },
  { name: 'rose', title: '玫瑰色', primary: $r('app.color.ntp_rose_primary'), surface: $r('app.color.ntp_rose_surface'), accent: $r('app.color.ntp_rose_accent') },
  { name: 'fuchsia', title: '紫红色', primary: $r('app.color.ntp_fuchsia_primary'), surface: $r('app.color.ntp_fuchsia_surface'), accent: $r('app.color.ntp_fuchsia_accent') },
  { name: 'violet', title: '紫罗兰色', primary: $r('app.color.ntp_violet_primary'), surface: $r('app.color.ntp_violet_surface'), accent: $r('app.color.ntp_violet_accent') },
];

export type ThemePane = 'main' | 'shortcuts' | 'cards' | 'feed' | 'appearance' | 'colors' | 'catalog' | 'images';

export function themeParent(page: ThemePane): ThemePane {
  if (page === 'images') { return 'catalog'; }
  if (page === 'catalog' || page === 'colors') { return 'appearance'; }
  return 'main';
}

@Component
export struct PhoneCustomization {
  @Link pane: ThemePane;
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop largeScreen: boolean = false;
  @Prop google: boolean = false;
  @StorageLink('phoneNtpDiscover') discover: boolean = false;
  @Prop @Watch('closeForBack') closing: boolean = false;
  dismissed: (url: string) => void = () => {};
  private tilesScroller: Scroller = new Scroller();
  @State private viewport: number = 0;
  @State private sheetHeight: number = 0;
  private dragging: boolean = false;
  private measured: number = 0;
  private queued: boolean = false;
  private exiting: boolean = false;
  private mounted: boolean = false;
  @Link selected: ThemeTile;
  @Prop collections: ThemeTile[] = [];
  @Prop images: ThemeTile[] = [];
  @Prop theme: HomeTheme = {};
  @Prop busy: boolean = false;
  @Prop pendingDaily: boolean = false;
  @StorageLink('phoneVisibleShortcuts') shortcuts: boolean = true;
  @StorageLink('phoneResumeCard') resume: boolean = true;
  @StorageLink('phoneNtpCards') cards: boolean = true;
  @StorageLink('phoneNtpColor') colorName: string = '';
  @StorageLink('phoneNtpNextColor') nextColor: number = 0;
  @StorageLink('phoneNtpBackground') localImage: string = '';
  request: (cmd: string, value?: string) => void = () => {};
  setColor: (name: string, daily: boolean) => void = () => {};
  pickImage: () => void = () => {};
  reset: () => void = () => {};

  aboutToAppear(): void { this.mounted = true; }
  aboutToDisappear(): void { this.mounted = false; }

  // Android's ViewFlipper swaps the child in place. Only the sheet's offset
  // from the bottom animates. Measure the new content outside that animation.
  private resize(height: number): void {
    if (this.exiting || height <= 0) { return; }
    this.measured = height;
    if (this.queued) { return; }
    this.queued = true;
    const ui = this.getUIContext();
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      this.queued = false;
      if (!this.mounted || this.exiting || this.dragging || this.measured === this.sheetHeight) { return; }
      ui.animateTo({ curve: settingsPageSpring }, () => { this.sheetHeight = this.measured; });
    }));
  }

  private closeForBack(): void {
    if (this.closing) { this.close(); }
  }

  private releaseHandle(cancelled: boolean): void {
    this.dragging = false;
    // The Android sheet skips the half state and uses a 30% drag threshold.
    if (!cancelled && this.sheetHeight < this.measured * 0.7) { this.close(); }
    else { this.resize(this.measured); }
  }

  private close(url: string = ''): void {
    if (this.exiting) { return; }
    this.exiting = true;
    if (!this.sheetHeight) { this.dismissed(url); return; }
    this.getUIContext().animateTo({ curve: settingsPageSpring, onFinish: () => {
      if (this.mounted) { this.dismissed(url); }
    } }, () => { this.sheetHeight = 0; });
  }

  private bodyLimit(grid: boolean): number {
    const available = this.viewport - this.topInset;
    // Only theme collection grids are capped at two thirds on Android phones.
    const height = grid && !this.largeScreen ? available * 2 / 3 : available;
    return Math.max(1, height - 24 - this.bottomInset - 24);
  }

  private name(pane: ThemePane): ResourceStr {
    switch (pane) {
      case 'shortcuts': return $r('app.string.ntp_custom_shortcuts');
      case 'cards': return $r('app.string.ntp_custom_cards');
      case 'feed': return $r('app.string.ntp_custom_feed');
      case 'appearance': return $r('app.string.ntp_custom_appearance');
      case 'colors': return $r('app.string.ntp_custom_colors');
      case 'catalog': return $r('app.string.ntp_custom_catalog');
      case 'images': return this.selected.title;
      default: return $r('app.string.ntp_custom_heading');
    }
  }

  private enter(page: ThemePane): void {
    if (this.exiting) { return; }
    this.pane = page;
    if (page === 'catalog') { this.request('themeCatalog'); }
    if (page === 'images') { this.request('themeImages', this.selected.id); }
  }

  @Builder
  headerButton(icon: Resource, label: string, click: () => void) {
    Button({type: ButtonType.Circle}) {
      Image(icon).width(24).height(24).fillColor($r('app.color.phone_ink'))
    }.width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText(label).onClick(click)
  }

  @Builder
  entry(title: ResourceStr, subtitle: () => ResourceStr, click: () => void, icon?: Resource,
        checked: () => boolean = () => false, preview: () => string = () => '') {
    Row({space: 16}) {
      if (preview()) {
        Image(preview()).width(48).height(48).objectFit(ImageFit.Cover).borderRadius(8)
      } else if (icon) {
        Image(icon).width(48).height(48).objectFit(ImageFit.Contain)
      }
      Column({space: 3}) {
        Text(title).fontSize(16).fontColor($r('app.color.phone_ink'))
        if (subtitle()) { Text(subtitle()).fontSize(14).fontColor($r('app.color.phone_subtle')) }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (checked()) {
        Text('✓').fontSize(22).fontColor($r('app.color.phone_accent')).accessibilityText('已选择')
      } else {
        Image($r('app.media.phone_theme_chevron')).width(24).height(24).fillColor($r('app.color.phone_subtle'))
      }
    }.width('100%').constraintSize({minHeight: icon || preview() ? 64 : 52})
      .padding({left:16,right:16,top:icon || preview() ? 8 : 14,bottom:icon || preview() ? 8 : 14})
      .backgroundColor($r('app.color.phone_module')).borderRadius(5).onClick(click)
  }

  @Builder
  switchRow(title: () => ResourceStr, value: () => boolean, onChange: (enabled: boolean) => void, enabled: boolean = true) {
    Row({space:12}) {
      Text(title()).fontSize(16).fontColor($r('app.color.phone_ink')).layoutWeight(1)
      Toggle({type:ToggleType.Switch,isOn:value()}).enabled(enabled).onChange(onChange)
    }.width('100%').padding({left:16,right:16}).height(64)
      .backgroundColor($r('app.color.phone_module')).borderRadius(16)
  }

  @Builder
  mainPage() {
    Column() {
      Stack() {
        Image($r('app.media.phone_menu_customize')).width(24).height(24).fillColor($r('app.color.phone_accent'))
      }.width(40).height(40).borderRadius(20).backgroundColor($r('app.color.phone_field')).margin({top:16})
      Text($r('app.string.ntp_custom_heading')).fontSize(24).fontColor($r('app.color.phone_ink')).margin({top:16})
      Text($r('app.string.ntp_custom_intro')).fontSize(14).fontColor($r('app.color.phone_subtle')).margin({top:4,bottom:24})
      Column({space:2}) {
        this.entry($r('app.string.ntp_custom_shortcuts'), () => this.shortcuts ? '开启' : '关闭', () => this.enter('shortcuts'))
        this.entry($r('app.string.ntp_custom_cards'), () => '', () => this.enter('cards'))
        if (this.google) {
          this.entry($r('app.string.ntp_custom_feed'), () => this.discover ? '开启' : '关闭', () => this.enter('feed'))
        }
        this.entry($r('app.string.ntp_custom_appearance'), () => '', () => this.enter('appearance'))
      }.width('100%').borderRadius(16).clip(true)
    }.width('100%')
  }

  @Builder
  appearancePage() {
    Column({space:4}) {
      this.entry($r('app.string.ntp_custom_default'), () => '', this.reset, $r('app.media.phone_theme_default'), () => !this.localImage && !this.colorName && !this.theme.url)
      this.entry($r('app.string.ntp_custom_upload'), () => '', this.pickImage, $r('app.media.phone_theme_upload'), () => !!this.localImage)
      this.entry($r('app.string.ntp_custom_colors'), () => '', () => this.enter('colors'), $r('app.media.phone_theme_colors'), () => !!this.colorName)
      this.entry($r('app.string.ntp_custom_catalog'), () => '', () => this.enter('catalog'), $r('app.media.phone_theme_default'), () => !!this.theme.collection, () => this.collections[0]?.preview || '')
    }.width('100%').borderRadius(16).clip(true)
  }

  @Builder
  feedPage() {
    this.switchRow(() => this.discover ? '开启' : '关闭', () => this.discover,
      (on: boolean) => { this.discover = on; })
    Text($r('app.string.ntp_discover_description')).width('100%').fontSize(14).fontColor($r('app.color.phone_subtle')).margin({top:8})
    Text($r('app.string.ntp_custom_manage_feed')).width('100%').fontSize(16).fontColor($r('app.color.phone_ink')).margin({top:20,bottom:10})
    Column({space:2}) {
      this.entry($r('app.string.ntp_custom_activity'), () => $r('app.string.ntp_custom_activity_description'), () => this.close('https://myactivity.google.com/myactivity?product=50'))
      this.entry($r('app.string.ntp_custom_following'), () => $r('app.string.ntp_custom_following_description'), () => this.close('https://www.google.com/preferences/interests/yourinterests?sh=n'))
      this.entry($r('app.string.ntp_custom_hidden'), () => $r('app.string.ntp_custom_hidden_description'), () => this.close('https://www.google.com/preferences/interests/hidden?sh=n'))
      this.entry($r('app.string.ntp_custom_interests'), () => $r('app.string.ntp_custom_interests_description'), () => this.close('https://www.google.com/preferences/interests'))
    }.borderRadius(16).clip(true)
  }

  @Builder
  colorPage() {
    this.switchRow(() => $r('app.string.ntp_custom_daily'), () => this.nextColor > 0, (on: boolean) => this.setColor(this.colorName || PALETTES[0].name, on))
    Flex({wrap: FlexWrap.Wrap}) {
      ForEach(PALETTES, (palette: Palette) => {
        Column() {
          Stack() {
            Column() {
              Row().width('100%').height('50%').backgroundColor(palette.surface)
              Row() {
                Row().width('50%').height('100%').backgroundColor(palette.primary)
                Row().width('50%').height('100%').backgroundColor(palette.accent)
              }.width('100%').height('50%')
            }.width(50).height(50).borderRadius(25).clip(true)
            if (this.colorName === palette.name) { Text('✓').fontSize(22).fontColor($r('app.color.phone_ink')) }
          }
        }.width('25%').padding(8).accessibilityText(palette.title)
          .onClick(() => this.setColor(palette.name, this.nextColor > 0))
      }, (palette: Palette) => palette.name)
    }.width('100%').margin({top:16})
  }

  @Builder
  tilePage(pane: ThemePane) {
    if (pane === 'images') {
      this.switchRow(() => $r('app.string.ntp_custom_daily'), () => !!this.theme.daily && this.theme.collection === this.selected.id, (on: boolean) => { if (on) { this.request('themeDaily', this.selected.id); } else { this.reset(); } }, !this.pendingDaily)
    }
    if (this.busy || this.pendingDaily) {
      LoadingProgress().width(32).height(32).margin(20).accessibilityText('正在加载')
    }
    if (!this.busy && (pane === 'catalog' ? !this.collections.length : !this.images.length)) {
      Text('暂时无法加载主题').fontColor($r('app.color.phone_subtle')).margin(12)
      Button('重试').onClick(() => this.enter(pane))
    } else if (!this.busy) {
      Column() {
        PhoneEdgeStretch({ scroller: this.tilesScroller }) {
          Grid(this.tilesScroller) {
            ForEach(pane === 'catalog' ? this.collections : this.images, (item: ThemeTile) => {
              GridItem() {
                Column({space:8}) {
                  Image(item.preview).width('100%').height(84).objectFit(ImageFit.Cover).borderRadius(12)
                    .border({width:(pane === 'catalog' ? this.theme.collection === item.id : this.theme.url === item.id) ? 3 : 0,
                      color:$r('app.color.phone_accent'),radius:12})
                  if (pane === 'catalog') {
                    Text(item.title).fontSize(13).fontColor($r('app.color.phone_ink')).textAlign(TextAlign.Center).maxLines(2)
                      .textOverflow({overflow:TextOverflow.Ellipsis})
                  }
                }.width('100%').accessibilityText(item.title || '背景图片').onClick(() => {
                  if (pane === 'catalog') { this.selected = item; this.enter('images'); }
                  else { this.request('themeChoose', item.id); }
                })
              }
            }, (item: ThemeTile) => item.id)
          }.edgeEffect(EdgeEffect.None).columnsTemplate('1fr 1fr').columnsGap(12).rowsGap(16).layoutWeight(1).width('100%')
        }
      }.width('100%').layoutWeight(1).margin({ top: 16 })
    }
  }

  @Builder
  themePage(pane: ThemePane) {
    if (pane === 'main') {
      this.mainPage()
    } else {
      Row() {
        this.headerButton($r('app.media.phone_back'), '返回', () => { this.pane = themeParent(pane); })
        Text(this.name(pane)).fontSize(22).fontColor($r('app.color.phone_ink')).layoutWeight(1).maxLines(2)
        if (pane === 'appearance' || pane === 'feed') {
          this.headerButton($r('app.media.phone_menu_help'), '了解详情', () => this.close(pane === 'feed' ?
            'https://support.google.com/websearch/answer/2819496' : 'https://support.google.com/chrome/?p=new_tab'))
        }
      }.width('100%').margin({top:8,bottom:12})
      if (pane === 'shortcuts') {
        this.switchRow(() => this.shortcuts ? '开启' : '关闭', () => this.shortcuts, (on: boolean) => { this.shortcuts = on; })
      } else if (pane === 'cards') {
        this.switchRow(() => this.cards ? '开启' : '关闭', () => this.cards, (on: boolean) => { this.cards = on; })
        if (this.cards) {
          Text($r('app.string.ntp_custom_manage_cards')).width('100%').fontColor($r('app.color.phone_ink')).margin({top:18,bottom:10})
          this.switchRow(() => $r('app.string.ntp_custom_resume'), () => this.resume, (on: boolean) => { this.resume = on; })
        }
      } else if (pane === 'appearance') { this.appearancePage() }
      else if (pane === 'colors') { this.colorPage() }
      else if (pane === 'feed') { this.feedPage() }
      else { this.tilePage(pane) }
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .opacity(this.sheetHeight > 0 ? 1 : 0).onClick(() => this.close())
        .accessibilityText('关闭自定义新标签页')
      if (this.viewport > 0) {
        // Extend the surface below the window. A shorter child must never
        // expose a gap underneath the panel while the top edge moves down.
        Column() {
          Column() {
            Row() {
              Row().width(32).height(4).borderRadius(2).backgroundColor($r('app.color.phone_subtle')).opacity(0.6)
            }.width('100%').height(24).justifyContent(FlexAlign.Center).accessibilityLevel('no')
              .gesture(PanGesture({ direction: PanDirection.Vertical })
                .onActionStart(() => { this.dragging = true; })
                .onActionUpdate((event: GestureEvent) => {
                  if (!this.exiting) { this.sheetHeight = Math.max(0, this.measured - Math.max(0, event.offsetY)); }
                })
                .onActionEnd(() => this.releaseHandle(false))
                .onActionCancel(() => this.releaseHandle(true)))
            ForEach([this.pane], (pane: ThemePane) => {
              if (pane === 'catalog' || pane === 'images') {
                Column() { this.themePage(pane) }.width('100%').height(this.bodyLimit(true))
              } else {
                Column() {
                  PhonePageScroll({ fit: true }) {
                    Column() { this.themePage(pane) }.width('100%')
                  }
                }.width('100%').constraintSize({ maxHeight: this.bodyLimit(false) })
              }
            }, (pane: ThemePane) => pane)
          }.width('100%').padding({ left: 18, right: 18, bottom: this.bottomInset + 24 })
            .onSizeChange((_old: SizeOptions, size: SizeOptions) => this.resize(Number(size.height)))
        }.id('phoneNtpCustomizationSheet').width('100%').constraintSize({ maxWidth: 640 }).height('100%')
          .backgroundColor($r('app.color.phone_ntp')).borderRadius({ topLeft: 28, topRight: 28 }).clip(true)
          .translate({ y: this.viewport - this.sheetHeight }).hitTestBehavior(HitTestMode.Default)
      }
    }.id('phoneNtpCustomizationOverlay').width('100%').height(LayoutPolicy.matchParent).clip(true)
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => { this.viewport = Number(size.height); })
  }
}
