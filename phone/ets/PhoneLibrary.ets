import { internalAddressLabel } from './PhoneLayout';
import { menuBlurOptions, PhoneColors } from './PhoneThemeColors';
import { PhonePageScroll, PhoneEdgeStretch } from './PhoneMotion';
import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';
import { PhoneSiteIcon, SiteIcons } from './PhoneSiteIcon';
import { BusinessError } from '@kit.BasicServicesKit';
// Phone secondary screens follow Android HistoryManager, BookmarkManager and DownloadHome.
export interface LibraryRow {
  group?: string;
  title: string;
  domain?: string;
  parentId?: string;
  parentTitle?: string;
  url?: string;
  id?: string;
  count?: number;
  time?: number;
  paused?: boolean;
  canResume?: boolean;
  writable?: boolean;
  editable?: boolean;
  read?: boolean;
  bytes?: number;
  totalBytes?: number;
  path?: string;
  mime?: string;
  missing?: boolean;
  completed?: number;
  status?: number;
}
export interface LibraryReply {
  request: number;
  rows: LibraryRow[];
  next: string;
}
interface BookmarkEdit {
  type: string;
  id: string;
  title: string;
}
interface BookmarkChanges {
  request: number;
  id: string;
  title?: string;
  url?: string;
  parentId?: string;
  remove?: boolean;
}
interface Folder {
  writable: boolean;
  title: string;
  id: string;
}
interface LibraryQuery {
  request: number;
  page: string;
  query: string;
  cursor: string;
  folder: string;
}

let sequence = 0;
export function nextLibraryRequest(): number { return ++sequence; }
PersistentStorage.persistProp('phoneBookmarksCompact', false);

interface LibraryScene {
  kind: string;
  folder?: Folder;
  bookmark?: LibraryRow;
  returnTo?: string;
  choose?: (folder: Folder) => void;
}

@Component
export struct PhoneLibrary {
  @Prop inTab: boolean = false;
  @Prop sideInset: number = 0;
  icons: SiteIcons = new SiteIcons();
  @Prop page: string;
  @Prop canSaveReading: boolean = false;
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop changeEvent: number;
  @Prop reply: LibraryReply;
  @Prop backEvent: number;
  takeBookmarkToEdit: () => LibraryRow | undefined = () => undefined;
  isFront: () => boolean = () => true;
  onExit: () => void = () => {};
  onOpen: (url: string) => void = () => {};
  command: (action: string, value: string) => void = () => {};
  systemBack: () => boolean = () => false;
  private paths: NavPathStack = new NavPathStack();
  @State rootScene: LibraryScene = {kind:'list'};
  @State revision: number = 0;
  @State order: string = 'manual';

  aboutToAppear(): void {
    const bookmark = this.page === 'bookmarks' ? this.takeBookmarkToEdit() : undefined;
    if (bookmark) { this.rootScene = {kind:'bookmark',bookmark:bookmark}; }
  }

  @Builder
  scene(name: string, data: LibraryScene) {
    PhoneLibraryPage({ scene:data, name:name, page:this.page, inTab:this.inTab, icons:this.icons, canSaveReading:this.canSaveReading,
      sideInset:this.sideInset, topInset:this.topInset, bottomInset:this.bottomInset, reply:this.reply, backEvent:this.backEvent,
      changeEvent:this.changeEvent + this.revision, order:$order, command:this.command, onOpen:this.onOpen,
      active:() => this.isFront() && ((this.paths.getAllPathName() || []).slice(-1)[0] || 'root') === name,
      push:(next: LibraryScene) => this.paths.pushPathByName(next.kind + '-' + nextLibraryRequest(), next),
      back:() => { if (this.paths.size()) { this.paths.pop(); } else { this.onExit(); } },
      returnTo:(target: string) => {
        if (target === 'root') { this.paths.clear(true); } else { this.paths.popToName(target); }
      }, onExit:this.onExit, changed:() => { ++this.revision; } })
  }

  @Builder
  destination(name: string, data: LibraryScene) {
    NavDestination() { this.scene(name,data) }.hideTitleBar(true)
      .onBackPressed(() => this.systemBack())
  }

  build() {
    Navigation(this.paths) { this.scene('root',this.rootScene) }
      .mode(NavigationMode.Stack).hideTitleBar(true).hideToolBar(true)
      .navDestination(this.destination).width('100%').height('100%')
  }
}

@Component
struct PhoneLibraryPage {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop inTab: boolean = false;
  @Prop sideInset: number = 0;
  private listScroller: Scroller = new Scroller();
  scene: LibraryScene = {kind:'list'};
  name: string = 'root';
  active: () => boolean = () => true;
  push: (next: LibraryScene) => void = () => {};
  back: () => void = () => {};
  returnTo: (target: string) => void = () => {};
  changed: () => void = () => {};
  icons: SiteIcons = new SiteIcons();
  @Prop page: string;
  @Prop canSaveReading: boolean = false;
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop @Watch('reload') changeEvent: number;
  @State editor: string = '';
  @State draft: string = '';
  private editId: string = '';
  private original: LibraryRow = { title: '' };
  private editRequest: number = 0;
  @State editUrl: string = '';
  @State parentId: string = '';
  @State parentTitle: string = '';
  @State editError: string = '';
  @State pickerPath: Folder[] = [];
  @State pickerRows: LibraryRow[] = [];
  private pickerRequest: number = 0;
  @Prop @Watch('receive') reply: LibraryReply;
  @Prop @Watch('handleBack') backEvent: number;
  onExit: () => void = () => {};
  onOpen: (url: string) => void = () => {};
  command: (action: string, value: string) => void = () => {};
  @State rows: LibraryRow[] = [];
  private sourceRows: LibraryRow[] = [];
  @State folders: Folder[] = [];
  @StorageLink('phoneBookmarksCompact') compact: boolean = false;
  @Link @Watch('orderRows') order: string;
  @State query: string = '';
  @State searching: boolean = false;
  @State loading: boolean = true;
  @State next: string = '';
  private requestId: number = 0;
  private appending: boolean = false;
  private timer: number = -1;

  aboutToAppear(): void {
    if (this.scene.folder) { this.folders = [this.scene.folder]; }
    if (this.scene.kind === 'bookmark' && this.scene.bookmark) {
      this.openBookmark(this.scene.bookmark); return;
    }
    if (this.scene.kind === 'pickFolder') {
      this.editor = 'pickFolder';
      this.pickerPath = this.folders;
      this.loadPicker(); return;
    }
    if (this.scene.kind === 'rename' || this.scene.kind === 'folder') {
      this.editor = this.scene.kind;
      this.editId = this.scene.bookmark?.id || '';
      this.draft = this.scene.bookmark?.title || '';
      return;
    }
    this.searching = this.scene.kind === 'search';
    this.load();
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer);
  }

  private receive(): void {
    if (this.editRequest && this.reply.request === this.editRequest) {
      this.editRequest = 0;
      if (this.reply.next === 'invalid') { this.editError = '请检查网址和文件夹'; return; }
      if (this.reply.next === 'unavailable') {
        showPhoneNotice(this.getUIContext().getHostContext(), '这条书签已移除或无法编辑');
      }
      this.changed();
      this.closeEditor();
      return;
    }
    if (this.editor === 'pickFolder' && this.reply.request === this.pickerRequest) {
      if (this.reply.next === 'loading') {
        clearTimeout(this.timer);
        this.timer = setTimeout(() => this.loadPicker(), 180);
      } else { this.pickerRows = this.reply.rows.filter((row: LibraryRow) => row.count !== undefined && !!row.writable); }
      return;
    }
    if (this.reply.request !== this.requestId) { return; }
    if (this.reply.next === 'loading') {
      clearTimeout(this.timer);
      this.timer = setTimeout(() => this.load(), 180);
      return;
    }
    this.sourceRows = this.appending ? this.sourceRows.concat(this.reply.rows) : this.reply.rows;
    this.orderRows();
    this.next = this.reply.next;
    this.loading = false;
  }

  private load(append: boolean = false): void {
    clearTimeout(this.timer);
    this.loading = true;
    this.requestId = nextLibraryRequest();
    this.appending = append;
    const params: LibraryQuery = {
      request: this.requestId, page: this.page, query: this.query.trim(),
      cursor: append ? this.next : '', folder: this.folders.length ? this.folders[this.folders.length - 1].id : ''
    };
    this.command('library', JSON.stringify(params));
  }

  private orderRows(): void {
    if (this.page !== 'bookmarks' || (!this.folders.length && !this.query)) { this.rows = this.sourceRows; return; }
    this.rows = this.sourceRows.slice().sort((a: LibraryRow, b: LibraryRow) => {
      if (this.order === 'az') { return a.title.localeCompare(b.title); }
      if (this.order === 'za') { return b.title.localeCompare(a.title); }
      return 0;
    });
  }

  private search(value: string): void {
    this.query = value;
    this.requestId = nextLibraryRequest();
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.load(), 150);
  }

  private reload(): void {
    if (!this.editor) { this.load(); }
  }

  private openBookmark(row: LibraryRow): void {
    this.original = row;
    this.editId = row.id || '';
    this.draft = row.title;
    this.editUrl = row.url || '';
    this.parentId = row.parentId || '';
    this.parentTitle = row.parentTitle || '';
    this.editError = '';
    this.editor = 'bookmark';
  }

  private closeEditor(): void {
    this.back();
  }

  private finishBookmark(remove: boolean = false): void {
    if (this.editRequest) { return; }
    const changes: BookmarkChanges = { id: this.editId, request: nextLibraryRequest() };
    if (remove) { changes.remove = true; }
    else {
      if (!this.draft.trim() || !this.editUrl.trim()) {
        this.editError = !this.draft.trim() ? '请输入名称' : '请输入网址';
        return;
      }
      if (this.draft.trim() !== this.original.title) { changes.title = this.draft.trim(); }
      if (this.editUrl.trim() !== this.original.url) { changes.url = this.editUrl.trim(); }
      if (this.parentId !== this.original.parentId) { changes.parentId = this.parentId; }
      if (changes.title === undefined && changes.url === undefined && changes.parentId === undefined) {
        this.closeEditor(); return;
      }
    }
    this.editRequest = changes.request;
    this.command('finishBookmarkEdit', JSON.stringify(changes));
  }

  private loadPicker(): void {
    this.pickerRows = [];
    const params: LibraryQuery = { request: nextLibraryRequest(), page:'bookmarks', query:'', cursor:'',
      folder:this.pickerPath.length ? this.pickerPath[this.pickerPath.length - 1].id : '' };
    this.pickerRequest = params.request;
    this.command('library', JSON.stringify(params));
  }

  private edit(type: string, id: string, title: string): void {
    this.push({kind:type, bookmark:{id:id,title:title}});
  }

  private saveEdit(type: string, id: string, title: string): void {
    const edit: BookmarkEdit = { type, id, title };
    this.command('bookmarkEdit', JSON.stringify(edit));
    if (this.editor) { this.back(); }
  }

  private confirmDelete(row: LibraryRow): void {
    AlertDialog.show({
      title: '删除书签', message: row.title,
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '删除', action: () => this.saveEdit('remove', row.id || '', '') }
    });
  }

  private handleBack(): void {
    if (this.active()) { this.goBack(); }
  }

  private goBack(): void {
    if (this.editor === 'bookmark') { this.finishBookmark(); return; }
    if (this.query && !this.searching && !this.editor) {
      this.query = ''; this.getUIContext().getFocusController().clearFocus(); this.load(); return;
    }
    this.back();
  }

  private openPicker(folder?: Folder): void {
    const editor = this.editor === 'bookmark';
    this.push({kind:'pickFolder', folder:folder, returnTo:editor ? this.name : this.scene.returnTo,
      choose:editor ? (selected: Folder) => {
        this.parentId = selected.id; this.parentTitle = selected.title;
      } : this.scene.choose });
  }

  private title(): string {
    if (this.folders.length) { return this.folders[this.folders.length - 1].title; }
    return this.page === 'bookmarks' ? '书签' : '下载内容';
  }

  private date(time: number): string {
    const d = new Date(time);
    const today = new Date();
    if (today.toDateString() === d.toDateString()) { return '今天'; }
    today.setDate(today.getDate() - 1);
    if (today.toDateString() === d.toDateString()) { return '昨天'; }
    return (d.getFullYear() === new Date().getFullYear() ? '' : d.getFullYear() + '年') +
      (d.getMonth() + 1) + '月' + d.getDate() + '日';
  }

  private host(url: string): string {
    if (/^(chrome|about):/i.test(url)) { return internalAddressLabel(url); }
    return url.replace(/^https?:\/\//i, '').split('/')[0];
  }

  private detail(row: LibraryRow): string {
    if (row.count !== undefined) { return row.count + ' 项'; }
    if (this.page === 'downloads') {
      const bytes = row.bytes || 0;
      const size = bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + ' MB' :
        Math.ceil(bytes / 1024) + ' KB';
      return (row.paused ? '已暂停 · ' : row.status === 0 ? '正在下载 · ' : row.status === 2 ? '已取消 · ' :
        row.status === 3 ? '已中断 · ' : '') + size + ' · ' + this.host(row.url || '');
    }
    return this.host(row.url || '');
  }

  private selectRow(row: LibraryRow): void {
    if (row.count !== undefined && row.id) {
      this.push({kind:'list',folder:{title:row.title,id:row.id,writable:!!row.writable}});
    } else if (this.page === 'downloads') {
      if (row.status === 1 && row.id) { this.command('downloadOpen', row.id); }
    } else if (row.url) {
      if (row.read === false) { this.command('readingRead', row.url); }
      this.onOpen(row.url);
    }
  }

  @Builder
  imageIcon(icon: Resource, size: number) {
    Image(icon).width(size).height(size).objectFit(ImageFit.Contain).fillColor(this.colors.ink)
  }

  @Builder
  iconButton(icon: Resource, name: string, click: () => void) {
    Button({ type: ButtonType.Circle }) {
      this.imageIcon(icon, 24)
    }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
      .accessibilityText(name).onClick(click)
  }

  @Builder
  searchBox() {
    Row({ space: 10 }) {
      if (this.page !== 'bookmarks') { this.imageIcon($r('app.media.phone_search'), 20) }
      TextInput({ text: this.query, placeholder: this.page === 'bookmarks' ? '搜索书签' : '搜索' + this.title() })
        .id('librarySearch').placeholderColor(this.colors.subtle).fontColor(this.colors.ink)
          .onVisibleAreaChange([0.01], (visible: boolean) => {
            if (visible && this.searching && this.page !== 'bookmarks') {
              try {
                this.getUIContext().getFocusController().requestFocus('librarySearch');
              } catch (e) {
                // The window can hide between the visibility callback and the focus request.
                console.warn('Focus request unavailable, code ' + (e as BusinessError).code);
              }
            }
          }).height(40).padding(0).fontSize(16).layoutWeight(1)
        .backgroundColor(Color.Transparent).onChange((text: string) => this.search(text))
    }.width('100%').height(40).padding({ left: 16, right: 12 }).borderRadius(20)
      .backgroundColor(this.colors.field)
  }

  build() {
    Column() {
      if (this.editor === 'bookmark' || this.editor === 'pickFolder') { this.bookmarkEditor() }
      else { this.libraryPage() }
    // The navigation transition must cover both gutters as well as the list.
    }.width('100%').height('100%').padding({top:this.topInset, left:this.sideInset, right:this.sideInset})
      .backgroundColor(this.page === 'bookmarks' ? this.colors.bookmarkSurface : this.colors.toolbar)
  }

  @Builder
  bookmarkField(label: string, value: string, change: (text: string) => void) {
    Column() {
      Text(label).fontSize(12).fontColor(this.colors.subtle)
      TextInput({text:value}).height(48).width('100%').fontSize(16).padding(0)
        .backgroundColor(Color.Transparent).borderRadius(0).fontColor(this.colors.ink)
        .accessibilityText(label).onChange(change)
      Divider().color(this.colors.subtle)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder
  bookmarkEditor() {
    Row() {
      this.iconButton($r('app.media.phone_back'), '返回', () => this.goBack())
      Text(this.editor === 'bookmark' ? '编辑书签' : (this.pickerPath.length ?
        this.pickerPath[this.pickerPath.length - 1].title : '选择文件夹'))
        .layoutWeight(1).fontSize(22).fontColor(this.colors.ink).maxLines(1)
      if (this.editor === 'bookmark') {
        Button({type:ButtonType.Circle}) { this.imageIcon($r('app.media.phone_bookmark_delete'), 24) }
          .id('phoneDeleteBookmark').width(48).height(48).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('删除书签').onClick(() => this.finishBookmark(true))
      }
    }.width('100%').height(56).padding({left:4,right:4})
    if (this.editor === 'bookmark') {
      PhonePageScroll({ alignment: Alignment.TopStart }) {
        Column() {
          this.bookmarkField('名称', this.draft, (v: string) => { this.draft = v; this.editError = ''; })
          Blank().height(24)
          this.bookmarkField('网址', this.editUrl, (v: string) => { this.editUrl = v; this.editError = ''; })
          if (this.editError) { Text(this.editError).fontSize(14).fontColor(this.colors.ink) }
          Text('文件夹').fontSize(12).fontColor(this.colors.subtle).margin({top:18,bottom:6})
          Row({space:16}) {
            Stack() { this.imageIcon($r('app.media.phone_folder'), 24) }
              .width(48).height(48).borderRadius(12).backgroundColor(this.colors.folderTile)
            Text(this.parentTitle).fontSize(16).layoutWeight(1).fontColor(this.colors.ink)
          }.width('100%').height(64).onClick(() => {
            this.openPicker();
          })
        }.width('100%').padding({top:22,left:16,right:16,bottom:this.bottomInset}).alignItems(HorizontalAlign.Start)
      }
    } else {
      PhoneEdgeStretch({ scroller: this.listScroller }) {
        List({ scroller: this.listScroller }) {
          ForEach(this.pickerRows, (row: LibraryRow) => {
            ListItem() {
              Row({space:16}) {
                this.imageIcon($r('app.media.phone_folder'), 24)
                Text(row.title).fontSize(16).layoutWeight(1).fontColor(this.colors.ink)
                this.imageIcon($r('app.media.phone_theme_chevron'), 24)
              }.height(64).padding({left:16,right:16}).width('100%').onClick(() => {
                this.openPicker({id:row.id || '',title:row.title,writable:true});
              })
            }
          }, (row: LibraryRow) => row.id || '')
        }.edgeEffect(EdgeEffect.None).layoutWeight(1).width('100%')
      }
      Row({space:12}) {
        Button('取消').onClick(() => this.returnTo(this.scene.returnTo || 'root'))
        Button('移至此处').enabled(this.pickerPath.length > 0).onClick(() => {
          const folder = this.pickerPath[this.pickerPath.length - 1];
          this.scene.choose?.(folder); this.returnTo(this.scene.returnTo || 'root');
        })
      }.width('100%').justifyContent(FlexAlign.End).padding({left:16,right:16,bottom:16 + this.bottomInset})
    }
  }

  @Builder
  libraryPage() {
      Row() {
        if (this.searching || this.editor || this.folders.length || this.page === 'downloads') {
          this.iconButton($r('app.media.phone_back'), '返回', () => this.goBack())
        }
        if (this.searching && this.page !== 'bookmarks') {
          Row() { this.searchBox() }.layoutWeight(1)
        } else {
          Text(this.title()).margin({ left: this.folders.length || this.page === 'downloads' ? 0 : this.inTab ? 25 : 12 })
            .fontSize(22).fontWeight(FontWeight.Normal).layoutWeight(1)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.colors.ink)
          if (this.page === 'bookmarks' && !this.editor) {
            Button({ type: ButtonType.Circle }) { this.imageIcon($r('app.media.phone_sort'), 24) }
              .width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('排序和视图')
              .bindMenu([
                { value: '手动排序', action: () => { this.order = 'manual'; } },
                { value: '按名称升序', action: () => { this.order = 'az'; } },
                { value: '按名称降序', action: () => { this.order = 'za'; } },
                { value: this.compact ? '切换为视觉视图' : '切换为紧凑视图', action: () => { this.compact = !this.compact; } }
              ], menuBlurOptions(this.colors))
          }
          if (this.page === 'bookmarks' && this.folders.length && this.folders[this.folders.length - 1].id === 'reading') {
            this.iconButton($r('app.media.phone_add'), '将当前网页添加到阅读清单', () => {
              if (this.canSaveReading) { this.command('readingSave', ''); this.reload(); }
            })
          } else if (this.page === 'bookmarks') {
            Button({ type: ButtonType.Circle }) { this.imageIcon($r('app.media.phone_folder_add'), 24) }
              .width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('新建文件夹')
              .enabled(this.folders.length > 0 && this.folders[this.folders.length - 1].writable)
              .onClick(() => this.edit('folder', this.folders[this.folders.length - 1].id, ''))
          } else if (this.page !== 'bookmarks') {
            this.iconButton($r('app.media.phone_search'), '搜索', () => {
              this.push({kind:'search',folder:this.scene.folder});
            })
          }
        }
        if (!this.inTab && this.page !== 'downloads' && !this.searching && !this.editor) {
          this.iconButton($r('app.media.phone_close'), '关闭', () => this.onExit())
        }
      }.width('100%').height(56).padding({ left: 4, right: 4 }).backgroundColor(this.page === 'bookmarks' ? this.colors.bookmarkSurface : this.colors.toolbar)
      Column() { this.libraryBody() }.width('100%').layoutWeight(1).clip(true)
        .backgroundColor(this.page === 'bookmarks' ? this.colors.bookmarkSurface : this.colors.page)
  }

  @Builder
  libraryBody() {
      if (this.editor) {
        Column({ space: 12 }) {
          Text(this.editor === 'rename' ? '重命名' : '新建文件夹').width('100%').fontSize(20)
            .fontColor(this.colors.ink)
          TextInput({ text: this.draft, placeholder: '名称' }).onChange((value: string) => { this.draft = value; })
          Row({ space: 8 }) {
            Button('取消').onClick(() => this.back())
            Button('保存').enabled(!!this.draft.trim()).onClick(() =>
              this.saveEdit(this.editor, this.editId, this.draft.trim()))
          }.width('100%').justifyContent(FlexAlign.End)
        }.padding(16)
      } else if (this.page === 'bookmarks') {
        Row() { this.searchBox() }.width('100%').padding({ left: 14, right: 14, bottom: 16 })
      }
      if (this.editor) {
        Blank()
      } else if (this.rows.length === 0 && !this.loading) {
        PhoneEdgeStretch({}) {
          Column({ space: 16 }) {
            if (!this.query) {
              Image(this.page === 'bookmarks' ?
                $r('app.media.phone_empty_bookmarks') : $r('app.media.phone_empty_downloads')).width(130).height(130)
            }
            Text(this.query ? '没有匹配结果' :
              this.page === 'bookmarks' ? (this.folders.length && this.folders[this.folders.length - 1].id === 'reading' ? '阅读清单为空' : '此文件夹为空') : '暂无下载内容')
              .fontSize(18).fontColor(this.colors.ink)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        }
      } else {
        PhoneEdgeStretch({ scroller: this.listScroller }) {
          List({ scroller: this.listScroller }) {
            ForEach(this.rows, (row: LibraryRow, index: number) => {
              ListItem() {
                Column() {
                  if (row.time !== undefined && (index === 0 ||
                    this.date(row.time) !== this.date(this.rows[index - 1].time || 0))) {
                    Text(this.date(row.time)).width('100%').height(40).padding({ left: 16 })
                      .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.colors.subtle)
                  }
                  Row() {
                    Row({ space: 16 }) {
                    if (row.count !== undefined) {
                      Stack({ alignContent: Alignment.TopStart }) {
                        Image(row.id === 'reading' ? $r('app.media.phone_reading_list') : $r('app.media.phone_folder')).width(this.compact ? 20 : 24).height(this.compact ? 20 : 24).margin({ left: this.compact ? 7 : 14, top: this.compact ? 7 : 14 })
                          .fillColor(this.colors.folderInk)
                        Text(String(row.count)).width('100%').textAlign(TextAlign.End).align(Alignment.BottomEnd)
                          .fontSize(14).fontColor(this.colors.folderInk).padding({ right: 12, top: this.compact ? 25 : 52 })
                      }.width(this.compact ? 48 : 80).height(this.compact ? 48 : 80).borderRadius(16).backgroundColor(this.colors.folderTile)
                    } else if (this.page === 'downloads') {
                      Stack() { this.imageIcon($r('app.media.phone_download'), 24) }.width(40).height(40)
                        .borderRadius(12).backgroundColor(this.colors.field)
                    } else {
                      if (this.page === 'bookmarks' && !this.compact) {
                        Stack() {
                          PhoneSiteIcon({ url: row.url || '', diameter: 32, icons: this.icons,
                            fetch: (url: string) => this.command('favicon', url) })
                        }.width(80).height(80).borderRadius(12).backgroundColor(this.colors.tile)
                      } else {
                      PhoneSiteIcon({ url: row.url || '', diameter: 36, icons: this.icons,
                        fetch: (url: string) => this.command('favicon', url) })
                      }
                    }
                    Column({ space: 3 }) {
                      Text(row.title || this.host(row.url || '')).fontSize(16).width('100%').maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.colors.ink)
                      if (row.count === undefined) {
                      Text(this.detail(row)).fontSize(14).width('100%').maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.colors.subtle)
                      }
                    }.layoutWeight(1)
                    }.height(this.page === 'bookmarks' ? (this.compact ? 60 : 92) : 64).layoutWeight(1).padding({ left: this.page === 'bookmarks' ? 6 : 16, right: 8 }).onClick(() => this.selectRow(row))
                    if (this.page === 'downloads' && (row.status === 0 || row.canResume)) {
                      Button({ type: ButtonType.Circle }) { this.imageIcon($r('app.media.phone_more'), 24) }
                        .width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('下载选项')
                        .bindMenu([
                          { value: row.paused || row.status !== 0 ? '继续下载' : '暂停下载', action: () =>
                            this.command(row.paused || row.status !== 0 ? 'resumeDownload' : 'pauseDownload', row.id || '') },
                          { value: '取消下载', enabled: row.status === 0, action: () => this.command('cancelDownload', row.id || '') }
                        ], menuBlurOptions(this.colors))
                    } else if (row.read !== undefined) {
                      Button({ type: ButtonType.Circle }) { this.imageIcon($r('app.media.phone_more'), 24) }
                        .width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('阅读清单选项')
                        .bindMenu([
                          { value: row.read ? '标记为未读' : '标记为已读', action: () =>
                            this.command(row.read ? 'readingUnread' : 'readingRead', row.url || '') },
                          { value: '从阅读清单中移除', action: () => this.command('readingRemove', row.url || '') }
                        ], menuBlurOptions(this.colors))
                    } else if (row.editable && this.page === 'bookmarks') {
                      Button({ type: ButtonType.Circle }) { this.imageIcon($r('app.media.phone_more'), 24) }
                        .width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('书签选项')
                        .bindMenu([
                          { value: row.url ? '编辑' : '重命名', action: () => {
                            if (row.url) { this.push({kind:'bookmark',bookmark:row}); } else { this.edit('rename', row.id || '', row.title); }
                          } },
                          { value: '删除', action: () => this.confirmDelete(row) }
                        ], menuBlurOptions(this.colors))
                    }
                  }.width(this.page === 'bookmarks' ? 'calc(100% - 20vp)' : '100%').padding({ right: 4 })
                    .margin({ top: this.page === 'bookmarks' ? 1 : 0, bottom: this.page === 'bookmarks' ? 1 : 0 })
                    .borderRadius(this.page === 'bookmarks' ? 16 : 0)
                    .backgroundColor(Color.Transparent)
                }.width('100%')
              }
            }, (row: LibraryRow) => row.id || (row.url + String(row.time)))
            if (this.next) {
              ListItem() {
                Button('加载更多').width('100%').enabled(!this.loading).onClick(() => this.load(true))
              }
            }
          }.edgeEffect(EdgeEffect.None).layoutWeight(1).width('100%')
            .contentEndOffset(this.bottomInset)
        }
      }
  }
}
