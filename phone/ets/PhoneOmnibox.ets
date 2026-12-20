import { phoneHaptic } from './PhoneHaptics';
import { PhoneColors } from './PhoneThemeColors';
import { pasteboard } from '@kit.BasicServicesKit';
import { HomeProvider, ImageSourceKind } from './PhoneHomeSearch';
import { OmniboxBounds, omniboxBounds } from './PhoneLayout';
import { PhoneActionButton } from './PhonePreference';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';

export interface SearchSuggestion {
  title: string;
  detail: string;
  url: string;
  search: boolean;
  history: boolean;
  fill: string;
  deletable: boolean;
}

export interface FrequentSite {
  title: string;
  url: string;
}

// Keep one editor mounted while the device rotates or its display folds.
// Only its frame and the size of the suggestion viewport should change.
@Component
export struct PhoneOmnibox {
  @Consume('phoneColors') colors: PhoneColors;
  @Link query: string;
  @Link suggestions: SearchSuggestion[];
  @Prop tablet: boolean;
  @Prop viewport: number;
  @Prop availableHeight: number;
  @Prop anchorLeft: number;
  @Prop anchorWidth: number;
  @Prop startY: number;
  @Prop startWidth: number;
  @Prop home: boolean;
  @Prop currentUrl: string;
  @Prop currentTitle: string;
  @Prop hint: string;
  @Prop privateMode: boolean;
  @Prop voice: boolean;
  @Prop provider: HomeProvider;
  @Prop preview: string;
  @Prop sites: FrequentSite[];
  icons: SiteIcons = new SiteIcons();
  private input: TextInputController | undefined = canIUse('SystemCapability.ArkUI.ArkUI.Full') ?
    new TextInputController() : undefined;
  private results: Scroller = new Scroller();
  private mounted: boolean = false;
  fetchIcon: (url: string) => void = () => {};
  suggest: (text: string) => void = () => {};
  submit: () => void = () => {};
  open: (url: string) => void = () => {};
  dismiss: () => void = () => {};
  share: () => void = () => {};
  remove: (url: string) => void = () => {};
  notice: (message: string) => void = () => {};
  startVoice: () => void = () => {};
  selectImage: (kind: ImageSourceKind) => void = () => {};
  dropImage: () => void = () => {};

  aboutToAppear(): void { this.mounted = true; }
  aboutToDisappear(): void { this.mounted = false; }

  private frame(): OmniboxBounds {
    return omniboxBounds(this.tablet, this.viewport, this.anchorLeft, this.anchorWidth);
  }

  private focusInput(caret: number = -1): void {
    if (!this.mounted) { return; }
    try {
      this.getUIContext().getFocusController().requestFocus('phoneOmnibox');
      if (caret >= 0) { this.input?.caretPosition(caret); }
    } catch (_) {
      // The window can be hidden between the visibility event and focus.
    }
  }

  private change(text: string, placeCursor: boolean): void {
    this.query = text;
    this.suggest(text);
    if (placeCursor) {
      setTimeout(() => { if (this.query === text) { this.focusInput(text.length); } }, 0);
    }
  }

  private showingPage(): boolean {
    return !this.home && !this.query && !this.preview && /^https?:\/\//i.test(this.currentUrl);
  }

  private showSites(): boolean {
    return this.showingPage() && !this.privateMode && this.sites.length > 0;
  }

  private rows(): SearchSuggestion[] {
    if (this.privateMode || this.preview) { return []; }
    return this.suggestions.filter((row: SearchSuggestion) =>
      !(this.showingPage() && row.url === this.currentUrl));
  }

  private listHeight(): number {
    const wanted = (this.showingPage() ? 64 : 0) + (this.showSites() ? 90 : 0) + this.rows().length * 56;
    return Math.max(0, Math.min(wanted, this.availableHeight - (this.tablet ? 72 : 68)));
  }

  private async copyAddress(): Promise<void> {
    try {
      await pasteboard.getSystemPasteboard().setData(
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.currentUrl));
      this.notice('已复制网址');
    } catch (_) { this.notice('无法复制网址'); }
  }

  private confirmRemoval(item: SearchSuggestion): void {
    if (!item.deletable || this.privateMode) { return; }
    phoneHaptic();
    this.getUIContext().showAlertDialog({
      title: '要移除此建议吗？', message: item.title || item.url,
      primaryButton: { value: '取消', action: () => this.focusInput() },
      secondaryButton: { value: '移除', action: () => {
        if (this.mounted && !this.privateMode && this.rows().some((r: SearchSuggestion) =>
          r.url === item.url && r.deletable)) { this.remove(item.url); }
        this.focusInput();
      } }
    });
  }

  // ToolbarPhone uses 225 ms. Anchor the phone transition to the tapped
  // fakebox, while a tablet expands the already visible toolbar address bar.
  private focusTransition(): TransitionEffect {
    const width = this.frame().width;
    const start = this.tablet ? this.anchorWidth : this.startWidth;
    const scale = start > 0 && width > 0 ? Math.min(1, start / width) : 1;
    return TransitionEffect.asymmetric(
      TransitionEffect.translate({y: this.tablet ? 0 : this.startY})
        .combine(TransitionEffect.scale({x: scale, y: this.startY > 0 && !this.tablet ? 1.12 : 1}))
        .animation({duration: 225, curve: Curve.FastOutSlowIn}),
      TransitionEffect.OPACITY.animation({duration: 100}));
  }

  @Builder
  leadingIcon() {
    Stack() {
      if (this.privateMode) {
        Image($r('app.media.phone_menu_incognito')).width(24).height(24).fillColor(this.colors.ink)
      } else if (this.provider.google) {
        Image($r('app.media.phone_google_g')).width(24).height(24)
      } else {
        PhoneSiteIcon({ url: this.provider.site, diameter: 24, searchEngine: true, icons: this.icons,
          fetch: this.fetchIcon })
      }
    }.width(48).height(48).accessibilityLevel('no').onClick(() => this.focusInput())
  }

  @Builder
  field() {
    Row() {
      this.leadingIcon()
      if (this.preview) {
        Stack({alignContent: Alignment.TopEnd}) {
          Image('data:image/jpeg;base64,' + this.preview).width(36).height(36).objectFit(ImageFit.Cover).borderRadius(8)
          Image($r('app.media.phone_omnibox_clear')).width(16).height(16).fillColor(this.colors.ink)
            .backgroundColor(this.colors.page).borderRadius(8)
        }.margin({right:8}).accessibilityText('移除图片').onClick(() => { this.dropImage(); this.focusInput(); })
      }
      TextInput({ text: this.query, controller: this.input, placeholder: this.preview ? '添加搜索字词' : this.hint })
        .id('phoneOmnibox').layoutWeight(1).height(48).padding(0).borderRadius(0)
        .backgroundColor(Color.Transparent).fontColor(this.colors.ink).fontSize(16)
        .placeholderColor(this.colors.subtle).caretColor(this.colors.accent)
        .enableAutoFill(false).type(this.preview ? InputType.Normal : InputType.URL)
        .enterKeyType(this.preview ? EnterKeyType.Search : EnterKeyType.Go)
        .onVisibleAreaChange([0.01], (visible: boolean) => { if (visible) { this.focusInput(); } })
        .onChange((value: string) => this.change(value, false))
        .onSubmit(() => this.submit())
      if (this.query) {
        PhoneActionButton({source:$r('app.media.phone_omnibox_clear'), label:'清除文字',
          activate: () => this.change('', true)})
      }
      if (this.preview) {
        PhoneActionButton({source:$r('app.media.phone_search'), label:'搜索', activate:this.submit})
      } else if (!this.query && !this.privateMode) {
        if (this.voice) {
          PhoneActionButton({source:$r('app.media.phone_omnibox_mic'), label:'语音搜索', activate:this.startVoice})
        }
        if (this.provider.images) {
          Button({type:ButtonType.Circle}) {
            Image($r('app.media.phone_omnibox_lens')).width(24).height(24).fillColor(this.colors.ink)
          }.width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('以图搜图')
            .bindMenu([
              {value:'相机', icon:$r('app.media.phone_permission_camera'), action:() => this.selectImage('camera')},
              {value:'照片', icon:$r('app.media.phone_dl_image'), action:() => this.selectImage('gallery')},
              {value:'文件', icon:$r('app.media.phone_dl_file'), action:() => this.selectImage('file')}
            ])
        }
      }
    }.width('100%').height(48).borderRadius(this.tablet ? 16 : 24).padding({left:4,right:4})
      .backgroundColor(this.colors.module).transition(this.focusTransition())
  }

  @Builder
  pageActions() {
    Row() {
      Stack() {
        if (this.privateMode) {
          Image($r('app.media.phone_menu_incognito')).width(24).height(24).fillColor(this.colors.subtle)
        } else {
          PhoneSiteIcon({url:this.currentUrl, diameter:32, icons:this.icons, fetch:this.fetchIcon})
        }
      }.width(56)
      Column({space:2}) {
        Text(this.currentTitle || this.currentUrl).fontSize(16).maxLines(1).fontColor(this.colors.ink)
          .textOverflow({overflow:TextOverflow.Ellipsis})
        Text(this.currentUrl.replace(/^https?:\/\//i, '')).fontSize(14).maxLines(1).fontColor(this.colors.accent)
          .textOverflow({overflow:TextOverflow.Ellipsis})
      }.layoutWeight(1).alignItems(HorizontalAlign.Start).onClick(() => this.change(this.currentUrl, true))
      PhoneActionButton({source:$r('app.media.phone_share'), label:'分享链接', activate:this.share})
      PhoneActionButton({source:$r('app.media.phone_omnibox_copy'), label:'复制链接', activate:() => this.copyAddress()})
      PhoneActionButton({source:$r('app.media.phone_omnibox_edit'), label:'编辑网址', activate:() => this.change(this.currentUrl, true)})
    }.height(64).width('100%').id('phoneOmniboxPage')
  }

  @Builder
  frequentSites() {
    Scroll() {
      Row({space:12}) {
        ForEach(this.sites, (site: FrequentSite) => {
          Column({space:6}) {
            PhoneSiteIcon({url:site.url, diameter:48, tile:true, icons:this.icons, fetch:this.fetchIcon})
            Text(site.title).fontSize(12).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
              .fontColor(this.colors.subtle)
          }.width(64).onClick(() => this.open(site.url))
        }, (site: FrequentSite) => site.url)
      }.padding({left:12,right:12})
    }.width('100%').height(90).scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off)
  }

  @Builder
  matchRow(item: SearchSuggestion) {
    Row() {
      Row() {
        Stack() {
          if (item.search) {
            Image(item.history ? $r('app.media.phone_history') : $r('app.media.phone_search'))
              .width(24).height(24).fillColor(this.colors.subtle)
          } else {
            PhoneSiteIcon({ url:item.url, diameter:32, icons:this.icons, fetch:this.fetchIcon })
          }
        }.width(56)
        Column({space:2}) {
          Text(item.search ? item.title || item.fill || item.url : item.detail || item.title || item.url).fontSize(16)
            .maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).fontColor(this.colors.ink)
          if (item.search ? !!item.detail : !!item.detail || !item.title) {
            Text(item.search ? item.detail : item.title || item.url).fontSize(14).maxLines(1)
              .textOverflow({overflow:TextOverflow.Ellipsis})
              .fontColor(item.search ? this.colors.subtle : this.colors.accent)
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).height(56)
        .onClick(() => this.open(item.url))
        .gesture(LongPressGesture().onAction(() => this.confirmRemoval(item)))
      if (item.fill && item.fill !== this.query) {
        PhoneActionButton({source:$r('app.media.phone_omnibox_refine'), label:'填入 ' + item.fill,
          activate:() => this.change(item.fill, true)})
      } else { Blank().width(12) }
    }.width('100%').height(56)
  }

  build() {
    Stack({alignContent:Alignment.TopStart}) {
      // A phone owns the entire search surface even when there are no
      // suggestions. Only a wide popup has a dismissible area outside it.
      if (this.tablet) {
        Column().width('100%').height('100%').backgroundColor(Color.Transparent)
          .onClick(() => this.dismiss()).accessibilityText('关闭搜索')
      }
      Column() {
        this.field()
        List({scroller:this.results}) {
          if (this.showingPage()) { ListItem() { this.pageActions() } }
          if (this.showSites()) { ListItem() { this.frequentSites() } }
          ForEach(this.rows(), (item: SearchSuggestion, index: number) => {
            ListItem() { this.matchRow(item) }
          }, (item: SearchSuggestion, index: number) => JSON.stringify([index,item]))
        }.width('100%').height(this.listHeight()).margin({top:this.listHeight() > 0 ? 8 : 0})
          .id('phoneOmniboxSuggestions').backgroundColor(this.colors.module).borderRadius(16).clip(true)
          .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
          .transition(TransitionEffect.translate({y:-12}).combine(TransitionEffect.OPACITY)
            .animation({duration:225, curve:Curve.FastOutSlowIn}))
      }.id('phoneOmniboxPanel').width(this.frame().width).height(this.tablet ? 'auto' : '100%')
        .padding({top:this.tablet ? 8 : 4,left:8,right:8,bottom:8})
        .position({x:this.frame().left,y:this.tablet ? -4 : 0})
        .borderRadius(this.tablet ? 24 : 0)
        .backgroundColor(this.colors.tile)
        .shadow({radius:this.tablet ? 18 : 0, offsetY:4, color:this.tablet ? '#33000000' : Color.Transparent})
    }.width('100%').height('100%')
  }
}
