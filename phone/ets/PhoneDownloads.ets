import { phoneHaptic } from './PhoneHaptics';
import { menuBlurOptions, PhoneColors } from './PhoneThemeColors';
import { PhoneEdgeStretch, PhoneMotionFrame } from './PhoneMotion';
import { PhoneInlineSearch } from './PhonePreference';
import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';
import { common, wantConstant } from '@kit.AbilityKit';
import { fileIo, fileUri, picker, statfs } from '@kit.CoreFileKit';
import { fileManagerService } from '@kit.FileManagerServiceKit';
import { media } from '@kit.MediaKit';
import { image } from '@kit.ImageKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { LibraryReply, LibraryRow, nextLibraryRequest } from './PhoneLibrary';

// Chromium Android's downloading_fill_animation_24dp and ic_download_done_24dp_anim.
// Keep the icon in the banner. The phone has no dedicated toolbar download button.
@Component
export struct PhoneDownloadFeedback {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop complete: boolean = false;
  @State private fill: number = 0;
  @State private opacityValue: number = 1;
  @State private barStart: number = 0;
  @State private barEnd: number = 0;
  @State private pulse: number = 0;
  private mounted: boolean = false;

  aboutToAppear(): void {
    this.mounted = true;
    const ui = this.getUIContext();
    ui.postFrameCallback(new PhoneMotionFrame(() => {
      if (!this.mounted) { return; }
      if (this.complete) {
        ui.keyframeAnimateTo({iterations:1}, [
          {duration:100, curve:Curve.Linear, event:() => { this.pulse = 0.2; }},
          {duration:300, curve:Curve.Linear, event:() => { this.pulse = 0.2; }},
          {duration:500, curve:Curve.Linear, event:() => { this.pulse = 0; }}
        ]);
        return;
      }
      ui.keyframeAnimateTo({iterations:-1}, [
        {duration:800, curve:Curve.Linear, event:() => { this.fill = 20 * 2 / 3; }},
        {duration:400, curve:Curve.Linear, event:() => { this.fill = 20; this.barEnd = 16; }},
        {duration:200, curve:Curve.Linear, event:() => { this.opacityValue = 0; this.barStart = 16; }}
      ]);
    }));
  }

  aboutToDisappear(): void { this.mounted = false; }

  build() {
    Stack({alignContent:Alignment.TopStart}) {
      if (this.complete) {
        Circle().width(24).height(24).fill(this.colors.accent).opacity(this.pulse)
        Image($r('app.media.phone_download_done')).width(24).height(24).fillColor(this.colors.accent)
      } else {
        Image($r('app.media.phone_downloading_arrow')).width(24).height(24).fillColor(this.colors.accent).opacity(0.3)
        Stack({alignContent:Alignment.TopStart}) {
          Image($r('app.media.phone_downloading_arrow')).width(24).height(24).fillColor(this.colors.accent)
            .translate({y:24 - this.fill})
        }.width(24).height(24).clip(true).translate({y:this.fill - 24}).opacity(this.opacityValue)
        Rect().width(16).height(2).fill(this.colors.accent).opacity(0.3).position({x:4,y:17})
        Rect().width(16).height(2).fill(this.colors.accent).position({x:4,y:17})
          .scale({x:(this.barEnd - this.barStart) / 16,y:1,centerX:0}).translate({x:this.barStart})
      }
    }.width(24).height(24).clip(true).hitTestBehavior(HitTestMode.None)
  }
}

interface DownloadFilter { key: string; text: Resource; icon: Resource; }
const filters: DownloadFilter[] = [
  {key:'all',text:$r('app.string.phone_dl_all'),icon:$r('app.media.phone_dl_all')},
  {key:'video',text:$r('app.string.phone_dl_video'),icon:$r('app.media.phone_dl_video')},
  {key:'audio',text:$r('app.string.phone_dl_audio'),icon:$r('app.media.phone_dl_audio')},
  {key:'image',text:$r('app.string.phone_dl_image'),icon:$r('app.media.phone_dl_image')},
  {key:'site',text:$r('app.string.phone_dl_site'),icon:$r('app.media.phone_dl_site')},
  {key:'other',text:$r('app.string.phone_dl_other'),icon:$r('app.media.phone_dl_file')}
];
function kind(row: LibraryRow): string {
  const mime = row.mime || '';
  if (mime === 'multipart/related' || /\.(mhtml?|html?)$/i.test(row.title)) { return 'site'; }
  const major = mime.split('/')[0];
  if (['image','audio','video'].includes(major)) { return major; }
  if (!mime || mime === 'application/octet-stream') {
    if (/\.(png|jpe?g|webp|gif|heic|avif)$/i.test(row.title)) { return 'image'; }
    if (/\.(mp4|m4v|mov|webm|mkv)$/i.test(row.title)) { return 'video'; }
    if (/\.(mp3|m4a|flac|aac|ogg|wav)$/i.test(row.title)) { return 'audio'; }
  }
  return 'other';
}
function bytes(value: number): string {
  const units = ['B','KB','MB','GB','TB'];
  let unit = 0;
  while (value >= 1000 && unit < units.length - 1) { ++unit; value /= 1000; }
  return (unit && value < 10 ? Number(value.toFixed(1)) : Math.round(value)) + ' ' + units[unit];
}
interface DownloadLine { date: string; items: LibraryRow[]; }

@Component
struct DownloadVideoPreview {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop path: string = '';
  @State frame?: image.PixelMap = undefined;
  private generation: number = 0;

  private async readFrame(generation: number): Promise<void> {
    let generator: media.AVImageGenerator | undefined;
    let file: fileIo.File | undefined;
    try {
      file = await fileIo.open(this.path,fileIo.OpenMode.READ_ONLY);
      generator = await media.createAVImageGenerator();
      generator.fdSrc = {fd:file.fd};
      const frame = await generator.fetchFrameByTime(0,media.AVImageQueryOptions.AV_IMAGE_QUERY_NEXT_SYNC,{width:480});
      if (generation === this.generation) { this.frame = frame; }
      else { await frame.release(); }
    } catch {
      // A video without a decodable thumbnail can still be opened.
    } finally {
      try { await generator?.release(); } finally { if (file) { await fileIo.close(file); } }
    }
  }
  aboutToDisappear(): void { this.clearFrame(); }
  private clearFrame(): void {
    ++this.generation;
    const old = this.frame;
    this.frame = undefined;
    if (old) { old.release().catch(() => {}); }
  }
  build() {
    Stack() {
      if (this.frame) { Image(this.frame).draggable(false).hitTestBehavior(HitTestMode.None).width('100%').height('100%').objectFit(ImageFit.Cover) }
      Stack() {
        Image($r('app.media.phone_dl_play')).width(36).height(36).fillColor('#303030')
      }.width(60).height(60).borderRadius(30).backgroundColor(Color.White).accessibilityLevel('no')
    }.width('100%').height(200).backgroundColor(this.colors.field)
      .onVisibleAreaChange([0.01],(visible: boolean) => {
        if (visible) { this.readFrame(++this.generation).catch(() => {}); } else { this.clearFrame(); }
      })
  }
}

@CustomDialog
struct RenameDownload {
  colors: PhoneColors = new PhoneColors();
  controller?: CustomDialogController;
  @State name: string = '';
  save: (value: string) => void = () => {};
  build() {
    Column({space:16}) {
      Text('重命名').fontSize(22).width('100%').fontColor(this.colors.ink)
      TextInput({text:this.name}).id('phoneDownloadName').backgroundColor(this.colors.field)
        .fontColor(this.colors.ink).caretColor(this.colors.accent).onChange((v: string) => { this.name = v; })
      Row({space:8}) {
        Button('取消').backgroundColor(Color.Transparent).fontColor(this.colors.accent).onClick(() => this.controller?.close())
        Button('重命名').backgroundColor(this.colors.accent).fontColor(this.colors.onSelected)
          .enabled(!!this.name.trim() && !/[\/\\]/.test(this.name) && !['.','..'].includes(this.name.trim()))
          .onClick(() => { this.save(this.name.trim()); this.controller?.close(); })
      }.width('100%').justifyContent(FlexAlign.End)
    }.padding(24).backgroundColor(this.colors.module).borderRadius(24)
  }
}

@Component
export struct PhoneDownloads {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop inTab: boolean = false;
  private downloadsScroller: Scroller = new Scroller();
  private searchScroller: Scroller = new Scroller();
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;
  @Prop @Watch('receive') reply: LibraryReply;
  @Prop @Watch('load') changeEvent: number;
  @Prop @Watch('backEventReceived') backEvent: number;
  @Prop @Watch('visibilityChanged') front: boolean = true;
  command: (name: string, value: string) => void = () => {};
  close: () => void = () => {};
  settings: () => void = () => {};
  systemBack: () => boolean = () => false;
  private paths: NavPathStack = new NavPathStack();
  private request: number = 0;
  private watching: boolean = false;
  private checks: Map<string,fileIo.Watcher> = new Map();
  private checkTimer: number = -1;
  offerUndo: (message: Resource, finish: (undo: boolean) => void) => void = () => {};
  finishRemoval: () => void = () => {};
  private visiblePaths: Set<string> = new Set();
  private visibleCheck: number = -1;
  private checkingVisible: boolean = false;
  private renameDialog?: CustomDialogController;
  private clock: number = Date.now();
  @State rows: LibraryRow[] = [];
  @State private transfers: Map<string, LibraryRow> = new Map();
  private seenFiles: Set<string> = new Set();
  private watchGeneration: number = 0;
  @State selected: string[] = [];
  @State pending: LibraryRow[] = [];
  @State filter: string = 'all';
  @State query: string = '';
  @State loaded: boolean = false;
  @State capacity: number = 0;

  aboutToAppear(): void {
    this.visibilityChanged();
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    statfs.getTotalSize(context.filesDir).then((size: number) => { this.capacity = size; }).catch(() => {});
  }
  aboutToDisappear(): void {
    this.finishRemoval();
    this.stopWatching();
  }
  private visibilityChanged(): void {
    if (!this.front) {
      if (this.pending.length) { this.finishRemoval(); }
      this.stopWatching();
      return;
    }
    if (!this.watching) {
      this.watching = true;
      this.command('watchDownloads','start');
      // File Manager can remove a shared file via a different mount. That
      // change does not always generate a watcher event in the app sandbox.
      this.visibleCheck = setInterval(() => { this.verifyVisibleFiles(); },2500);
    }
    this.load();
  }
  private stopWatching(): void {
    ++this.watchGeneration;
    this.seenFiles.clear();
    if (this.watching) { this.watching = false; this.command('watchDownloads','stop'); }
    clearTimeout(this.checkTimer);
    clearInterval(this.visibleCheck);
    this.checks.forEach((watcher: fileIo.Watcher) => { try { watcher.stop(); } catch {} });
    this.checks.clear();
  }
  private load(): void {
    if (!this.watching) { return; }
    this.request = nextLibraryRequest();
    this.command('library', JSON.stringify({request:this.request,page:'downloads',query:'',cursor:'',folder:''}));
  }
  private checkFiles(): void {
    clearTimeout(this.checkTimer);
    this.checkTimer = setTimeout(() => { if (this.watching) { this.command('watchDownloads','check'); } },120);
  }
  private markVisible(row: LibraryRow, visible: boolean): void {
    if (!row.path) { return; }
    if (visible) { this.visiblePaths.add(row.path); } else { this.visiblePaths.delete(row.path); }
  }
  private async verifyVisibleFiles(): Promise<void> {
    if (!this.watching || this.checkingVisible) { return; }
    this.checkingVisible = true;
    const generation = this.watchGeneration;
    try {
      for (const path of Array.from(this.visiblePaths)) {
        let present = false;
        try { present = await fileIo.access(path); } catch {}
        if (generation !== this.watchGeneration) { return; }
        if (present) { this.seenFiles.add(path); continue; }
        if (this.watching) { this.checkFiles(); }
        break;
      }
    } finally { this.checkingVisible = false; }
  }
  private trackDirectories(rows: LibraryRow[]): void {
    const folders = new Set<string>();
    rows.forEach((row: LibraryRow) => { if (row.path) { folders.add(row.path.slice(0,row.path.lastIndexOf('/'))); } });
    this.checks.forEach((watcher: fileIo.Watcher, path: string) => {
      if (!folders.has(path)) { try { watcher.stop(); } catch {} this.checks.delete(path); }
    });
    folders.forEach((path: string) => {
      if (this.checks.has(path)) { return; }
      // MOVED_FROM, DELETE, DELETE_SELF, MOVE_SELF. Some document providers only
      // expose a file grant. Foreground and open also request a manager check.
      try {
        const watcher = fileIo.createWatcher(path,0x40 | 0x200 | 0x400 | 0x800,() => this.checkFiles());
        watcher.start(); this.checks.set(path,watcher);
      } catch {}
    });
  }
  private receive(): void {
    if (!this.watching || this.reply.request !== this.request) { return; }
    // Restored records are optimistic until Chromium finishes its disk check.
    // Announce only a file we have actually seen in this visible session.
    const previous = new Set(this.rows.filter((row: LibraryRow) => !!row.path && this.seenFiles.has(row.path))
      .map((row: LibraryRow) => row.id || ''));
    if (this.reply.rows.some((row: LibraryRow) => row.missing && previous.has(row.id || '') &&
       !this.pending.some((p: LibraryRow) => p.id === row.id))) {
      this.toast('文件已被移除');
    }
    const next = this.reply.rows.filter((row: LibraryRow) => !row.missing);
    const transfers = new Map<string, LibraryRow>();
    next.forEach((row: LibraryRow) => { if (row.status === 0 && row.id) { transfers.set(row.id, row); } });
    this.transfers = transfers;
    this.rows = next;
    this.trackDirectories(this.rows);
    const paths = new Set(this.rows.map((row: LibraryRow) => row.path || ''));
    this.visiblePaths.forEach((path: string) => { if (!paths.has(path)) { this.visiblePaths.delete(path); } });
    this.seenFiles.forEach((path: string) => { if (!paths.has(path)) { this.seenFiles.delete(path); } });
    const ids = new Set(this.rows.map((row: LibraryRow) => row.id || ''));
    this.selected = this.selected.filter((id: string) => ids.has(id));
    if (this.filter !== 'all' && !this.rows.some((row: LibraryRow) => kind(row) === this.filter)) { this.filter = 'all'; }
    this.loaded = true;
  }
  private toast(message: string): void { showPhoneNotice(this.getUIContext().getHostContext(), message); }
  private visibleRows(search: boolean): LibraryRow[] {
    const query = this.query.trim().toLowerCase();
    return this.rows.filter((row: LibraryRow) => !this.pending.some((p: LibraryRow) => p.id === row.id) &&
      (this.filter === 'all' || kind(row) === this.filter) &&
      (!(search || this.inTab) || !query || (row.title + ' ' + (row.url || '')).toLowerCase().includes(query)));
  }
  private chips(): DownloadFilter[] {
    const kinds = new Set(this.visibleTypes());
    return kinds.size > 1 ? filters.filter((f: DownloadFilter) => f.key === 'all' || kinds.has(f.key)) : [];
  }
  private visibleTypes(): string[] {
    return this.rows.filter((r: LibraryRow) => !this.pending.some((p: LibraryRow) => p.id === r.id)).map(kind);
  }
  private date(ms: number): string {
    if (ms >= this.clock - 30 * 60 * 1000) { return this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.phone_dl_now').id); }
    const date = new Date(ms);
    const today = new Date();
    const yesterday = new Date(); yesterday.setDate(today.getDate() - 1);
    const prefix = date.toDateString() === today.toDateString() ? '今天 - ' : date.toDateString() === yesterday.toDateString() ? '昨天 - ' : '';
    return prefix + new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'long',day:'numeric'}).format(date);
  }
  private lines(search: boolean): DownloadLine[] {
    const lines: DownloadLine[] = [];
    let lastDate = '';
    this.visibleRows(search).forEach((row: LibraryRow) => {
      const recent = row.status === 0 || row.canResume || (row.completed || 0) > this.clock - 30 * 60 * 1000;
      const date = this.date(recent ? this.clock : row.time || 0);
      const previous = lines[lines.length - 1];
      if (date === lastDate && previous && previous.items.length === 1 && this.isImage(previous.items[0]) && this.isImage(row)) {
        previous.items.push(row);
      } else { lines.push({date:date === lastDate ? '' : date,items:[row]}); }
      lastDate = date;
    });
    return lines;
  }
  private isImage(row: LibraryRow): boolean { return !!row.path && row.status === 1 && kind(row) === 'image'; }
  // ArkUI removes the menu anchor when a ForEach key changes. Keep live
  // counters outside the key, but rebuild when actions or layout change.
  private lineKey(line: DownloadLine): string {
    const item = line.items[0];
    if (item.status !== 0) { return JSON.stringify(line); }
    return JSON.stringify([line.date, item.id, item.title, item.mime, item.paused, item.canResume, item.status]);
  }
  private current(row: LibraryRow): LibraryRow {
    return row.status === 0 ? this.transfers.get(row.id || '') || row : row;
  }
  private detail(row: LibraryRow): string {
    const size = row.bytes ? bytes(row.bytes) : '';
    if (row.paused) { return '已暂停' + (size ? ' · ' + size : ''); }
    if (row.status === 3) { return '下载失败'; }
    if (row.status === 0) { return size + (row.totalBytes && row.totalBytes > 0 ? ' / ' + bytes(row.totalBytes) : ''); }
    return [size,(row.url || '').replace(/^https?:\/\/(www\.)?/i,'').split('/')[0]].filter((s: string) => !!s).join(' · ');
  }
  private backEventReceived(): void { if (this.front) { this.back(); } }
  private back(): void {
    if (this.selected.length) { this.selected = []; }
    else if (this.inTab && this.query) { this.query = ''; }
    else if (this.paths.size()) { this.paths.pop(); this.query = ''; }
    else { this.close(); }
  }
  private toggle(row: LibraryRow, longPress: boolean = false): void {
    if (!row.id) { return; }
    if (longPress) { phoneHaptic(); }
    this.selected = this.selected.includes(row.id) ? this.selected.filter((id: string) => id !== row.id) : this.selected.concat([row.id]);
  }
  private async present(row: LibraryRow): Promise<boolean> {
    if (!row.path) { return false; }
    try { if (await fileIo.access(row.path)) { return true; } } catch {}
    this.toast('无法找到文件'); this.checkFiles(); return false;
  }
  private async open(row: LibraryRow): Promise<void> {
    if (this.selected.length) { this.toggle(row); return; }
    if (row.status === 1 && await this.present(row)) { this.command('downloadOpen',row.id || ''); }
  }
  private async share(items: LibraryRow[]): Promise<void> {
    if (!items.length) { return; }
    try {
      let data: systemShare.SharedData | undefined;
      for (const row of items) {
        if (!await this.present(row)) { return; }
        const record: systemShare.SharedRecord = {uri:fileUri.getUriFromPath(row.path!),
          utd:uniformTypeDescriptor.getUniformDataTypeByMIMEType(row.mime || 'application/octet-stream') || uniformTypeDescriptor.UniformDataType.FILE};
        if (data) { data.addRecord(record); } else { data = new systemShare.SharedData(record); }
      }
      if (data) { await new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext,{}); }
    } catch { this.toast('无法分享文件'); }
  }
  private async openWith(row: LibraryRow): Promise<void> {
    if (!await this.present(row)) { return; }
    try {
      await (this.getUIContext().getHostContext() as common.UIAbilityContext).startAbility({
        action:'ohos.want.action.viewData',uri:fileUri.getUriFromPath(row.path!),type:row.mime,
        flags:wantConstant.Flags.FLAG_AUTH_READ_URI_PERMISSION
      });
    } catch { this.toast('找不到可打开此文件的应用'); }
  }
  private rename(row: LibraryRow): void {
    this.renameDialog = new CustomDialogController({builder:RenameDownload({colors:this.colors,name:row.title,save:(name: string) => {
      if (name !== row.title) { this.command('renameDownload',JSON.stringify({id:row.id,name:name})); }
    }}),autoCancel:true,customStyle:true});
    this.renameDialog.open();
  }
  private remove(items: LibraryRow[]): void {
    if (!items.length) { return; }
    this.finishRemoval();
    this.pending = items;
    this.selected = [];
    const message = items.length === 1 ? $r('app.string.phone_dl_deleted', items[0].title) :
      $r('app.string.phone_dl_deleted_many', String(items.length));
    this.offerUndo(message, (undo: boolean) => {
      if (undo) { this.pending = []; } else { this.commitRemoval(); }
    });
  }
  private commitRemoval(): void {
    const items = this.pending;
    if (items.length) {
      this.pending = [];
      const ids = new Set(items.map((r: LibraryRow) => r.id || ''));
      this.rows = this.rows.filter((row: LibraryRow) => !ids.has(row.id || ''));
      this.deleteFiles(items);
    }
  }
  private documentUri(path: string): string {
    return 'file://docs' + path.split('/').map((part: string) => encodeURIComponent(part)).join('/');
  }
  private async trashDocument(row: LibraryRow): Promise<boolean> {
    try {
      await fileManagerService.deleteToTrash(this.documentUri(row.path!));
    } catch {
      try { await fileIo.unlink(row.path!); } catch { return false; }
    }
    this.command('forgetTrashedDownload',row.id || '');
    return true;
  }
  private async deleteFiles(items: LibraryRow[]): Promise<void> {
    const denied: LibraryRow[] = [];
    for (const row of items) {
      if (row.path?.startsWith('/storage/Users/') && canIUse('SystemCapability.FileManagement.FileManagerService.Core')) {
        if (!await this.trashDocument(row)) { denied.push(row); }
      } else { this.command('deleteDownload',row.id || ''); }
    }
    if (!denied.length) { return; }
    this.load();
    if (!this.watching || !this.front) { return; }
    // A grant for a document outside the app's download folder can expire.
    // Only ask for the files the user selected. Cancel leaves them intact.
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const uris = denied.map((row: LibraryRow) => this.documentUri(row.path!));
    try {
      const granted = await new picker.DocumentViewPicker(context).select({multiAuthMode:true,multiUriArray:uris});
      const paths = new Set(granted.map((uri: string) => new fileUri.FileUri(uri).path));
      let failed = false;
      for (const row of denied) {
        if (paths.has(row.path!) && !await this.trashDocument(row)) { failed = true; }
      }
      if (failed) { this.toast('系统未授予删除权限，可在文件管理中删除'); }
    } catch { /* The file remains available if the user dismisses the picker. */ }
    this.load();
  }
  private choices(row: LibraryRow): MenuElement[] {
    const options: MenuElement[] = [];
    if (row.path) {
      if (row.mime === 'application/pdf') { options.push({value:'打开方式…',action:() => { this.openWith(row); }}); }
      options.push({value:'分享',action:() => { this.share([row]); }});
      options.push({value:'重命名',action:() => this.rename(row)});
    } else if (row.status === 0 || row.canResume) {
      const resume = !!row.paused || row.status !== 0;
      options.push({value:resume ? '继续下载' : '暂停下载',action:() => this.command(resume ? 'resumeDownload' : 'pauseDownload',row.id || '')});
      if (row.status === 0) { options.push({value:'取消下载',action:() => this.command('cancelDownload',row.id || '')}); }
    }
    options.push({value:'删除',action:() => this.remove([row])});
    return options;
  }
  private chosen(): LibraryRow[] { return this.rows.filter((row: LibraryRow) => this.selected.includes(row.id || '')); }

  @Builder
  actionIcon(icon: Resource, label: string, id: string, click: () => void) {
    Button({type:ButtonType.Circle}) { Image(icon).width(24).height(24).fillColor(this.colors.subtle) }
      .id(id).height(48).width(48).padding(0).backgroundColor(Color.Transparent).accessibilityText(label).onClick(click)
  }
  @Builder
  downloadToolbar(search: boolean) {
    Row() {
      if (this.selected.length || search) { this.actionIcon($r('app.media.phone_back'),'返回','downloadBack',() => this.back()) }
      if (this.selected.length) {
        Text(String(this.selected.length)).id('downloadSelectionCount').fontSize(20).layoutWeight(1).fontColor(this.colors.ink)
        if (this.chosen().every((row: LibraryRow) => !!row.path)) {
          this.actionIcon($r('app.media.phone_share'),'分享','downloadShare',() => { this.share(this.chosen()); })
        }
        this.actionIcon($r('app.media.phone_bookmark_delete'),'删除','downloadDelete',() => this.remove(this.chosen()))
      } else if (search) {
        TextInput({text:this.query,placeholder:$r('app.string.phone_dl_search')}).id('phoneDownloadSearch')
          .height(48).layoutWeight(1).padding(0).fontSize(18).backgroundColor(Color.Transparent)
          .onChange((s: string) => { this.query = s; })
          .onVisibleAreaChange([0.01],(visible: boolean) => { if (visible) { try { this.getUIContext().getFocusController().requestFocus('phoneDownloadSearch'); } catch {} } })
        if (this.query) { this.actionIcon($r('app.media.phone_close'),'清除搜索内容','downloadResetQuery',() => { this.query = ''; }) }
      } else {
        Text($r('app.string.phone_dl_title')).fontSize(22).margin({left:this.inTab ? 25 : 12}).layoutWeight(1).fontColor(this.colors.ink)
        this.actionIcon($r('app.media.phone_settings'),'设置','downloadSettings',this.settings)
        if (!this.inTab) {
          this.actionIcon($r('app.media.phone_search'),'搜索','downloadSearchAction',() => { if (!this.paths.size()) { this.paths.pushPathByName('search',undefined); } })
          this.actionIcon($r('app.media.phone_close'),'关闭','downloadClose',this.close)
        }
      }
    }.height(56 + this.topInset).width('100%').padding({left:4,right:4,top:this.topInset})
      .backgroundColor(this.selected.length ? this.colors.tile : this.colors.toolbar)
  }
  @Builder
  more(row: LibraryRow) {
    Button({type:ButtonType.Circle}) { Image($r('app.media.phone_more')).width(24).height(24).fillColor(this.colors.subtle) }
      .id('downloadMore-'+row.id).width(48).height(48).padding(0).backgroundColor(Color.Transparent)
      .accessibilityText('更多选项，'+row.title).bindMenu(this.choices(row), menuBlurOptions(this.colors))
  }
  @Builder
  itemIcon(row: LibraryRow) {
    if (this.selected.includes(row.id || '')) {
      Text('✓').width(36).height(36).textAlign(TextAlign.Center).fontSize(22).borderRadius(18)
        .fontColor(this.colors.onSelected).backgroundColor(this.colors.accent)
    } else {
      Image(kind(row) === 'other' && /pdf|document|text\//.test(row.mime || '') ? $r('app.media.phone_dl_document') :
        (filters.find((f: DownloadFilter) => f.key === kind(row)) || filters[5]).icon)
        .width(24).height(24).fillColor(this.colors.subtle)
    }
  }
  @Builder
  row(row: LibraryRow) {
    Row() {
      Row({space:16}) {
        Stack() { this.itemIcon(row) }.width(36).height(36).borderRadius(18).backgroundColor(this.colors.field)
        Column({space:2}) {
          Text(row.title).fontSize(16).lineHeight(22).fontColor(this.colors.ink).maxLines(2).textOverflow({overflow:TextOverflow.Ellipsis})
          Text(this.detail(this.current(row))).fontSize(14).lineHeight(20).fontColor(this.colors.subtle).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
          if (row.status === 0 && (this.current(row).totalBytes || 0) > 0) {
            Progress({value:this.current(row).bytes || 0,total:this.current(row).totalBytes || 1,type:ProgressType.Linear}).height(2).width('100%')
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.constraintSize({minHeight:64}).layoutWeight(1).padding({left:16,top:8,bottom:8})
        .id('downloadItem-'+row.id).accessibilityGroup(true)
        .onVisibleAreaChange([0.01],(visible: boolean) => this.markVisible(row,visible))
        .gesture(GestureGroup(GestureMode.Exclusive,LongPressGesture().onAction(() => this.toggle(row, true)),
          TapGesture().onAction(() => { this.open(row); })))
      if (!this.selected.length) { this.more(row) }
    }.width('100%').padding({right:4})
      .backgroundColor(this.selected.includes(row.id || '') ? this.colors.tile : Color.Transparent)
  }
  @Builder
  video(row: LibraryRow) {
    Column() {
      Stack({alignContent:Alignment.TopStart}) {
        DownloadVideoPreview({path:row.path!}).hitTestBehavior(HitTestMode.None)
        if (this.selected.includes(row.id || '')) { Stack() { this.itemIcon(row) }.padding(8) }
      }.width('100%').id('downloadItem-'+row.id).accessibilityGroup(true).accessibilityText(row.title)
      .onVisibleAreaChange([0.01],(visible: boolean) => this.markVisible(row,visible))
        .gesture(GestureGroup(GestureMode.Exclusive,LongPressGesture().onAction(() => this.toggle(row, true)),
          TapGesture().onAction(() => { this.open(row); })))
      Row() {
        Column({space:2}) {
          Text(row.title).fontSize(16).fontColor(this.colors.ink).maxLines(2).textOverflow({overflow:TextOverflow.Ellipsis})
          Text(this.detail(row)).fontSize(14).fontColor(this.colors.subtle).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({left:16,top:11,bottom:11})
          .gesture(GestureGroup(GestureMode.Exclusive,LongPressGesture().onAction(() => this.toggle(row, true)),
            TapGesture().onAction(() => { this.open(row); })))
        if (!this.selected.length) { this.more(row) }
      }.width('100%')
    }.borderRadius(12).clip(true).backgroundColor(this.colors.module).margin({left:16,right:16,top:4,bottom:4})
  }
  @Builder
  photo(row: LibraryRow, wide: boolean) {
    Stack({alignContent:Alignment.TopStart}) {
      Image(fileUri.getUriFromPath(row.path!)).draggable(false).hitTestBehavior(HitTestMode.None).width('100%').height('100%').objectFit(ImageFit.Cover)
      if (this.selected.includes(row.id || '')) { Stack() { this.itemIcon(row) }.padding(8) }
    }.layoutWeight(1).aspectRatio(wide ? 2 : 1).clip(true).borderRadius(8)
      .id('downloadItem-'+row.id).accessibilityGroup(true).accessibilityText(row.title)
      .onVisibleAreaChange([0.01],(visible: boolean) => this.markVisible(row,visible))
      .gesture(GestureGroup(GestureMode.Exclusive,LongPressGesture().onAction(() => this.toggle(row, true)),
        TapGesture().onAction(() => { this.open(row); })))
  }
  @Builder
  content(search: boolean) {
    Column() {
      this.downloadToolbar(search)
      PhoneEdgeStretch({ scroller: search ? this.searchScroller : this.downloadsScroller }) {
        List({ scroller: search ? this.searchScroller : this.downloadsScroller }) {
          if (this.inTab) {
            ListItem() {
              PhoneInlineSearch({value:this.query,hint:$r('app.string.phone_dl_search'),
                change:(text: string) => { this.query = text; this.selected = []; }})
            }.padding({left:14, right:14, bottom:2})
          }
          if (!search) {
            if (this.capacity > 0) {
              ListItem() { Text($r('app.string.phone_dl_storage',bytes(this.rows.reduce((sum: number,row: LibraryRow) => sum + (row.bytes || 0),0)),bytes(this.capacity)))
                .fontSize(12).fontColor(this.colors.subtle).width('100%').padding({left:16,top:8,bottom:8}) }
            }
            if (this.chips().length > 0) {
              ListItem() {
                Scroll() { Row({space:8}) {
                  ForEach(this.chips(), (f: DownloadFilter) => {
                    Button({type:ButtonType.Capsule}) {
                      Row({space:6}) {
                        if (this.filter === f.key) { Text('✓').fontSize(16).fontColor(this.colors.onSelected) }
                        else { Image(f.icon).height(18).width(18).fillColor(this.colors.subtle) }
                        Text(f.text).fontSize(14).fontColor(this.filter === f.key ? this.colors.onSelected : this.colors.ink)
                      }
                    }.height(32).padding({left:12,right:12}).accessibilityText(f.text)
                      .backgroundColor(this.filter === f.key ? this.colors.selected : this.colors.field)
                      .onClick(() => { this.filter = f.key; this.selected = []; })
                  }, (f: DownloadFilter) => f.key)
                }.padding({left:16,right:16}) }.width('100%').scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off)
              }
            }
          }
          ForEach(this.lines(search),(line: DownloadLine) => {
            ListItem() { Column() {
              if (line.date) { Text(line.date).width('100%').fontSize(16).fontColor(this.colors.ink).padding({left:16,top:16,bottom:8}) }
              if (this.isImage(line.items[0])) {
                Row({space:4}) { ForEach(line.items,(item: LibraryRow) => { this.photo(item,line.items.length === 1) },(item: LibraryRow) => item.id || '') }
                  .width('100%').padding({left:16,right:16,top:2,bottom:2})
              } else if (line.items[0].path && kind(line.items[0]) === 'video') { this.video(line.items[0]) }
              else { this.row(line.items[0]) }
            }.width('100%') }
          }, (line: DownloadLine) => this.lineKey(line))
        }.edgeEffect(EdgeEffect.None).width('100%').layoutWeight(this.visibleRows(search).length ? 1 : 0)
          .height(this.visibleRows(search).length ? '100%' : 'auto').contentEndOffset(this.visibleRows(search).length ? this.bottomInset : 0)
        if (!this.visibleRows(search).length) {
          Column({space:12}) {
            if (this.loaded) {
              Image($r('app.media.phone_empty_downloads')).width(130).height(130)
              Text((search || this.inTab) && this.query ? $r('app.string.phone_dl_none') : $r('app.string.phone_dl_empty')).fontSize(20).fontColor(this.colors.ink).textAlign(TextAlign.Center)
              if (!(search || this.inTab) || !this.query) { Text($r('app.string.phone_dl_hint')).fontSize(14).fontColor(this.colors.subtle).textAlign(TextAlign.Center) }
            }
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding({left:24,right:24,bottom:this.bottomInset})
        }
      }
    }.height('100%').width('100%').backgroundColor(this.colors.page)
  }
  @Builder
  destination(name: string) {
    NavDestination() { this.content(true) }.hideTitleBar(true).onBackPressed(() => this.systemBack())
  }
  build() {
    Navigation(this.paths) { this.content(false) }.mode(NavigationMode.Stack).hideTitleBar(true).hideToolBar(true)
      .navDestination(this.destination).width('100%').height('100%')
  }
}
