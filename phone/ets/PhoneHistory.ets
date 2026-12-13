import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';
import { PhoneActionButton, PhoneInlineSearch } from './PhonePreference';
import { PhoneEdgeStretch, barTransition } from './PhoneMotion';
import { pasteboard } from '@kit.BasicServicesKit';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { LibraryReply, LibraryRow, nextLibraryRequest } from './PhoneLibrary';

export interface HistoryNotice { request: number; otherForms: boolean; }
PersistentStorage.persistProp('phoneHistoryShowInfo', true);

@Component
export struct PhoneHistoryPage {
  @Prop inTab: boolean = false;
  icons: SiteIcons = new SiteIcons();
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop reply: LibraryReply;
  @Prop notice: HistoryNotice;
  isFront: () => boolean = () => true;
  @Prop backEvent: number;
  @Prop changeEvent: number;
  @Prop engine: string = '';
  @Prop offerSync: boolean = false;
  @Prop historySyncSelected: boolean = false;
  onClear: () => void = () => {};
  onSync: () => void = () => {};
  onExit: () => void = () => {};
  onOpen: (url: string, newTab: boolean) => void = () => {};
  command: (action: string, value: string) => void = () => {};
  systemBack: () => boolean = () => false;
  private paths: NavPathStack = new NavPathStack();
  @State listRevision: number = 0;

  @Builder
  scene(search: boolean) {
    PhoneHistoryList({icons:this.icons, inTab:this.inTab, topInset:this.topInset, bottomInset:this.bottomInset, searching:search,
      reply:this.reply, notice:this.notice, backEvent:this.backEvent, changeEvent:this.changeEvent + (search ? 0 : this.listRevision),
      engine:this.engine, offerSync:this.offerSync, historySyncSelected:this.historySyncSelected,
      isFront:() => this.isFront() && (this.paths.size() > 0) === search, onClear:this.onClear, onSync:this.onSync,
      onExit:() => { if (search) { this.paths.pop(); } else { this.onExit(); } },
      onSearch:() => { if (!this.paths.size()) { this.paths.pushPathByName('search',undefined,() => { ++this.listRevision; }); } },
      onOpen:this.onOpen,command:this.command})
  }

  @Builder
  destination(name: string) {
    NavDestination() { this.scene(true) }.hideTitleBar(true).onBackPressed(() => this.systemBack())
  }

  build() {
    Navigation(this.paths) { this.scene(false) }.mode(NavigationMode.Stack).hideTitleBar(true).hideToolBar(true)
      .navDestination(this.destination).width('100%').height('100%')
  }
}

@Component
struct PhoneHistoryList {
  @Prop inTab: boolean = false;
  onSearch: () => void = () => {};
  icons: SiteIcons = new SiteIcons();
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop @Watch('receive') reply: LibraryReply;
  @Prop @Watch('updateNotice') notice: HistoryNotice;
  isFront: () => boolean = () => true;
  @Prop @Watch('backRequested') backEvent: number;
  @Prop @Watch('reload') changeEvent: number;
  @Prop engine: string = '';
  @Prop offerSync: boolean = false;
  @Prop historySyncSelected: boolean = false;
  onClear: () => void = () => {};
  onSync: () => void = () => {};
  onExit: () => void = () => {};
  onOpen: (url: string, newTab: boolean) => void = () => {};
  command: (action: string, value: string) => void = () => {};
  @State rows: LibraryRow[] = [];
  @State selected: string[] = [];
  @Prop searching: boolean = false;
  @State query: string = '';
  @State loading: boolean = true;
  @State atTop: boolean = true;
  @State otherForms: boolean = false;
  @StorageLink('phoneHistoryShowInfo') showInfo: boolean = true;
  private requestId: number = 0;
  private more: boolean = false;
  private appending: boolean = false;
  private timer: number = -1;
  private scroller: Scroller = new Scroller();
  private dateFormat: Intl.DateTimeFormat = new Intl.DateTimeFormat('zh-CN', { year: 'numeric', month: 'long', day: 'numeric' });

  aboutToAppear(): void {
    this.load(false);
  }
  aboutToDisappear(): void { clearTimeout(this.timer); }

  private load(append: boolean): void {
    clearTimeout(this.timer);
    if (append && (!this.more || this.loading)) { return; }
    this.requestId = nextLibraryRequest();
    this.appending = append;
    this.loading = true;
    this.command('library', JSON.stringify({ request: this.requestId, page: 'history', query: this.query.trim(),
      folder: '', cursor: append ? 'next' : '' }));
  }
  private reload(): void { if (this.isFront()) { this.selected = []; this.load(false); } }
  private receive(): void {
    if (this.reply.request !== this.requestId) { return; }
    this.rows = this.appending ? this.rows.concat(this.reply.rows) : this.reply.rows;
    this.more = this.reply.next === 'next';
    this.loading = false;
  }
  private updateNotice(): void {
    if (this.notice.request === this.requestId) { this.otherForms = this.notice.otherForms; }
  }
  private changeQuery(text: string): void {
    this.query = text;
    this.selected = [];
    this.requestId = nextLibraryRequest();
    this.more = false;
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.load(false), 150);
  }
  private back(): void {
    if (this.selected.length) { this.selected = []; return; }
    if (this.inTab && this.query) { this.changeQuery(''); return; }
    this.onExit();
  }
  private filtering(): boolean { return this.searching || this.inTab && !!this.query.trim(); }
  private noticeParts(): string[] {
    const text = this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.phone_history_other_apps_and_activity').id) || '';
    return text.split('myactivity.google.com');
  }

  private day(ms: number): string {
    const day = new Date(ms);
    const today = new Date();
    const yesterday = new Date(today.getTime());
    yesterday.setDate(today.getDate() - 1);
    const prefix = day.toDateString() === today.toDateString() ? '今天 - ' :
      day.toDateString() === yesterday.toDateString() ? '昨天 - ' : '';
    return prefix + this.dateFormat.format(day);
  }
  private select(row: LibraryRow): void {
    const id = row.id || '';
    if (!id) { return; }
    this.selected = this.selected.includes(id) ? this.selected.filter((k: string) => k !== id) : this.selected.concat([id]);
  }
  private openSelected(): void {
    const entries = this.rows.filter((r: LibraryRow) => this.selected.includes(r.id || ''));
    this.selected = [];
    entries.forEach((r: LibraryRow) => { if (r.url) { this.onOpen(r.url, true); } });
  }
  private async copySelected(): Promise<void> {
    const item = this.rows.find((r: LibraryRow) => r.id === this.selected[0]);
    if (this.selected.length !== 1 || !item?.url) { return; }
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, item.url));
      this.selected = [];
      showPhoneNotice(this.getUIContext().getHostContext(), '已复制');
    } catch {
      showPhoneNotice(this.getUIContext().getHostContext(), '未能复制链接');
    }
  }
  private remove(ids: string[]): void {
    this.selected = [];
    this.command('historyRemove', JSON.stringify(ids));
  }

  @Builder
  historyToolbar() {
    Row() {
      if (this.searching || this.selected.length) {
        PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回', activate: () => this.back(), tint: $r('app.color.phone_subtle') })
      }
      if (this.selected.length) {
        Text(String(this.selected.length)).fontSize(20).fontColor($r('app.color.phone_ink')).layoutWeight(1)
        if (this.rows.some((r: LibraryRow) => r.editable && this.selected.includes(r.id || ''))) {
          PhoneActionButton({ source: $r('app.media.phone_history_delete'), label: '移除所选记录', activate: () => this.remove(this.selected), tint: $r('app.color.phone_subtle') })
        }
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_more')).width(24).height(24).fillColor($r('app.color.phone_subtle'))
        }.width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('更多选项')
          .bindMenu(this.selected.length === 1 ? [
            { value: '在新标签页中打开', action: () => this.openSelected() },
            { value: '复制链接', action: () => { this.copySelected(); } }
          ] : [{ value: '在新标签页中打开', action: () => this.openSelected() }])
      } else if (this.searching) {
        TextInput({ text: this.query, placeholder: '搜索您的历史记录' }).id('phoneHistorySearch')
          .padding(0).fontSize(18).fontColor($r('app.color.phone_ink')).placeholderColor($r('app.color.phone_subtle'))
          .height(48).layoutWeight(1).backgroundColor(Color.Transparent).onChange((v: string) => this.changeQuery(v))
          .onVisibleAreaChange([0.01], (visible: boolean) => {
            if (visible && this.searching) {
              try { this.getUIContext().getFocusController().requestFocus('phoneHistorySearch'); } catch {}
            }
          })
        if (this.query) { PhoneActionButton({ source: $r('app.media.phone_close'), label: '清除搜索内容', activate: () => this.changeQuery(''), tint: $r('app.color.phone_subtle') }) }
      } else {
        Text('历史记录').fontSize(22).fontColor($r('app.color.phone_ink')).margin({ left: this.inTab ? 25 : 12 }).layoutWeight(1)
        if (this.rows.length && this.atTop) {
          PhoneActionButton({ source: $r('app.media.phone_history_info'), label: this.showInfo ? '隐藏信息' : '显示信息', activate: () => { this.showInfo = !this.showInfo; }, tint: this.showInfo ? $r('app.color.phone_accent') : $r('app.color.phone_subtle') })
        }
        if (!this.inTab) {
          PhoneActionButton({ source: $r('app.media.phone_search'), label: '搜索', activate:this.onSearch, tint: $r('app.color.phone_subtle') })
          PhoneActionButton({ source: $r('app.media.phone_close'), label: '关闭', activate: this.onExit, tint: $r('app.color.phone_subtle') })
        }
      }
    }.width('100%').height(56).padding({ left: 4, right: 4 })
      .backgroundColor(this.selected.length ? $r('app.color.phone_tile') : $r('app.color.phone_bookmark_surface'))
  }

  @Builder
  historyHeader() {
    Column() {
      if (this.showInfo) {
        Text() {
          if (this.otherForms || this.historySyncSelected) {
            Span(this.noticeParts()[0])
            Span('myactivity.google.com').fontColor($r('app.color.phone_accent'))
              .onClick(() => this.onOpen('https://myactivity.google.com/myactivity/?utm_source=chrome_h', true))
            Span(this.noticeParts()[1])
          } else {
            Span($r('app.string.phone_history_other_apps'))
          }
        }.width('100%').padding({ left: 16, right: 16, top: 6, bottom: 16 }).fontSize(14)
          .lineHeight(22).fontColor($r('app.color.phone_subtle'))
      }
      if (this.rows.some((r: LibraryRow) => r.editable)) {
        Text('删除浏览数据…').width('100%').padding(16).fontSize(14).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.phone_accent')).onClick(this.onClear)
        Divider().margin({ bottom: 8 })
      }
      if (this.offerSync) {
        Column({ space: 8 }) {
          Text('在其他设备上查看您的历史记录').fontSize(16).fontColor($r('app.color.phone_ink'))
          Text('同步历史记录和标签页，即可在其他设备上接着浏览。').fontSize(14).fontColor($r('app.color.phone_subtle'))
          Button('开启').onClick(this.onSync)
        }.width('calc(100% - 32vp)').alignItems(HorizontalAlign.Start).padding(16)
          .backgroundColor($r('app.color.phone_tile')).borderRadius(16)
      }
    }.width('100%')
  }

  @Builder
  historyRow(item: LibraryRow) {
    Row() {
      Row({ space: 20 }) {
        Stack() {
          if (this.selected.includes(item.id || '')) {
            Text('✓').fontSize(20).fontColor($r('app.color.phone_on_selected')).textAlign(TextAlign.Center)
              .width(36).height(36).borderRadius(18).backgroundColor($r('app.color.phone_accent'))
          } else {
            PhoneSiteIcon({ url: item.url || '', diameter: 36, history: true, icons: this.icons,
              fetch: (url: string) => this.command('favicon', url) })
          }
        }.width(36).height(36)
        Column() {
          Text(item.title || item.domain || item.url || '').fontSize(16).lineHeight(24)
            .fontColor($r('app.color.phone_ink')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(item.domain || '').fontSize(14).lineHeight(20).fontColor($r('app.color.phone_subtle'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).ellipsisMode(EllipsisMode.START)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.padding({ left: 16 }).height(64).layoutWeight(1)
        .gesture(GestureGroup(GestureMode.Exclusive,
          LongPressGesture().onAction(() => this.select(item)),
          TapGesture().onAction(() => {
            if (this.selected.length) { this.select(item); }
            else if (item.url) { this.onOpen(item.url, false); }
          })))
        .accessibilityGroup(true)
      if (item.editable && !this.selected.length) {
        Button({ type: ButtonType.Normal }) {
          Image($r('app.media.phone_history_remove')).width(20).height(20).fillColor($r('app.color.phone_subtle'))
        }.width(56).height(56).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('移除：' + (item.title || item.domain)).onClick(() => this.remove([item.id || '']))
      }
    }.width('100%').height(64)
      .backgroundColor(this.selected.includes(item.id || '') ? $r('app.color.phone_tile') : Color.Transparent)
  }

  private backRequested(): void { if (this.isFront()) { this.back(); } }

  build() {
    Column() {
      Column() {
        this.historyToolbar()
      }.height(this.topInset + 56).width('100%').padding({top:this.topInset})
        .backgroundColor(this.selected.length ? $r('app.color.phone_tile') : $r('app.color.phone_bookmark_surface'))
      if (this.inTab) {
        PhoneInlineSearch({value:this.query,hint:'搜索您的历史记录',change:(text: string) => this.changeQuery(text)})
          .margin({bottom:8})
      }
      if (this.rows.length) {
        PhoneEdgeStretch({ scroller: this.scroller }) {
          List({ scroller: this.scroller }) {
            if (!this.filtering()) { ListItem() { this.historyHeader() } }
            ForEach(this.rows, (item: LibraryRow, index: number) => {
              ListItem() {
                Column() {
                  if (index === 0 || new Date(item.time || 0).toDateString() !== new Date(this.rows[index - 1].time || 0).toDateString()) {
                    Text(this.day(item.time || 0)).width('100%').padding({ left: 16, right: 16, top: 12, bottom: 10 })
                      .fontSize(14).fontColor($r('app.color.phone_subtle')).accessibilityLevel('yes')
                  }
                  this.historyRow(item)
                }.width('100%')
              }
            }, (item: LibraryRow) => item.id || '')
          }.edgeEffect(EdgeEffect.None).layoutWeight(1).width('100%').onScrollIndex((first: number, last: number) => {
            this.atTop = first === 0;
            if (last >= this.rows.length - 5) { this.load(true); }
          }).contentEndOffset(this.bottomInset)
        }
      } else if (!this.loading) {
        PhoneEdgeStretch({}) {
          Column() {
            if (!this.filtering()) { Image($r('app.media.phone_empty_history')).width(130).height(130) }
            Text(this.filtering() ? (this.engine ? '找不到这个页面。请检查拼写，或尝试在 ' + this.engine + ' 上进行搜索。' :
              '找不到这个页面。请检查拼写，或尝试进行网页搜索。') : '您的历史记录会显示在此处')
              .fontSize(this.filtering() ? 16 : 20).textAlign(TextAlign.Center).margin({ top: 18 }).fontColor($r('app.color.phone_ink'))
            if (!this.filtering()) {
              Text('您可以查看自己访问过的网页，也可将网页从历史记录中删除').fontSize(14)
                .textAlign(TextAlign.Center).margin({ top: 8 }).fontColor($r('app.color.phone_subtle'))
            }
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding({ left: 16, right: 16, bottom: 56 })
        }
      } else { Blank() }
    }.width('100%').height('100%').backgroundColor($r('app.color.phone_bookmark_surface'))
  }
}
