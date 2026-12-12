import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';
import { popupTransition } from './PhoneMotion';
import { nextLibraryRequest } from './PhoneLibrary';

export interface ClearPreview { request: number; sites: number; domain: string; tabs: number; historyAllowed: boolean }
interface DataType { key: string; title: string }
const dataTypes: DataType[] = [
  { key: 'history', title: '浏览记录' }, { key: 'cookies', title: 'Cookie 和网站数据' },
  { key: 'cache', title: '缓存的图片和文件' }, { key: 'tabs', title: '打开的标签页' },
  { key: 'passwords', title: '保存的密码' }, { key: 'forms', title: '自动填充表单数据' },
  { key: 'sites', title: '网站设置' }
];
const periods: string[] = ['过去 1 小时', '过去 24 小时', '过去 7 天', '过去 4 周', '所有时间', '', '过去 15 分钟'];
const periodOrder: number[] = [6, 0, 1, 2, 3, 4];

@Component
export struct PhoneDeletion {
  @Prop advanced: boolean = false;
  @Prop initialPeriod: number = 6;
  @Prop bottomInset: number = 0;
  @Prop preview: ClearPreview;
  @Prop @Watch('completed') result: number;
  @Prop signedIn: boolean = false;
  @Prop historySync: boolean = false;
  @Link busy: boolean;
  command: (action: string, value: string) => void = () => {};
  close: () => void = () => {};
  more: (period: number) => void = () => {};
  link: (url: string) => void = () => {};
  @State period: number = 6;
  @State request: number = 0;
  @State selected: string[] = ['history', 'cookies', 'cache', 'tabs'];
  @State googleExpanded: boolean = false;

  aboutToAppear(): void { this.range(this.initialPeriod); }
  private range(period: number): void {
    this.period = period;
    this.request = nextLibraryRequest();
    this.command('previewDeletion', JSON.stringify({ request: this.request, period: period }));
  }
  private submit(): void {
    if (this.busy || !this.selected.length || this.preview.request !== this.request) { return; }
    this.busy = true;
    const types = this.selected.filter((key: string) => key !== 'history' || this.preview.historyAllowed);
    this.command('clearBrowsingData', JSON.stringify({ period: this.period, types: types }));
  }
  private completed(): void {
    if (!this.busy) { return; }
    this.busy = false;
    if (this.result < 0) {
      showPhoneNotice(this.getUIContext().getHostContext(), '部分浏览数据未能删除');
    } else {
      this.close();
      showPhoneNotice(this.getUIContext().getHostContext(), '已删除浏览数据');
    }
  }
  private historySummary(): string {
    if (this.preview.request !== this.request) { return '正在计算…'; }
    if (!this.preview.historyAllowed) { return '您的组织不允许删除浏览记录'; }
    if (this.preview.sites === 0) { return '没有访问过的网站'; }
    return this.preview.sites === 1 ? this.preview.domain : this.preview.domain + ' + ' + (this.preview.sites - 1) + ' 个网站';
  }
  private tabSummary(): string {
    return this.preview.request !== this.request ? '正在计算…' : (this.preview.tabs ? '此设备上的 ' + this.preview.tabs + ' 个标签页' : '此设备上没有要关闭的标签页');
  }
  @Builder
  timeRange() {
    Row() {
      Text('时间范围').fontSize(16).fontColor($r('app.color.phone_ink')).layoutWeight(1)
      Select(periodOrder.map((index: number): SelectOption => ({ value: periods[index] })))
        .value(periods[this.period]).selected(periodOrder.indexOf(this.period)).font({ size: 14 })
        .accessibilityText('时间范围，' + periods[this.period]).onSelect((index: number) => this.range(periodOrder[index]))
    }.width('100%').height(56)
  }
  @Builder
  summary(icon: Resource, title: string, detail: string) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).fillColor($r('app.color.phone_subtle'))
      Column({ space: 3 }) {
        Text(title).fontSize(16).fontColor($r('app.color.phone_ink')).width('100%')
        if (detail) { Text(detail).fontSize(14).fontColor($r('app.color.phone_subtle')).width('100%') }
      }.layoutWeight(1)
    }.width('100%').padding({ top: 8, bottom: 8 })
  }
  @Builder
  textAction(label: string, action: () => void) {
    Button(label).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.phone_accent'))
      .backgroundColor(Color.Transparent).height(44).padding({ left: 12, right: 12 }).onClick(action)
  }
  @Builder
  submitButton() {
    Button(this.busy ? '正在删除…' : '删除数据').fontSize(14).fontWeight(FontWeight.Medium)
      .backgroundColor($r('app.color.phone_accent')).fontColor($r('app.color.phone_on_selected'))
      .height(42).enabled(!this.busy && this.preview.request === this.request &&
          this.selected.some((key: string) => key !== 'history' || this.preview.historyAllowed)).onClick(() => this.submit())
  }
  @Builder
  dialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => { if (!this.busy) { this.close(); } })
      Column() {
        Scroll() {
          Column() {
            Text('删除浏览数据').fontSize(24).width('100%').fontColor($r('app.color.phone_ink')).margin({ bottom: 12 })
            this.timeRange()
            Divider().margin({ top: 4, bottom: 6 })
            this.summary($r('app.media.phone_history'), this.historySummary(), this.historySync ? '已同步的设备上的更多网域' : '')
            this.summary($r('app.media.phone_tabs'), this.tabSummary(), '')
            this.summary($r('app.media.phone_history_delete'), 'Cookie、缓存和其他网站数据', '')
            Row() { this.textAction('更多选项', () => this.more(this.period)) }.width('100%')
            if (this.signedIn) {
              Text() {
                Span('搜索记录').fontColor($r('app.color.phone_accent')).onClick(() => this.link('https://myactivity.google.com/product/search'))
                Span('和')
                Span('其他形式的活动记录').fontColor($r('app.color.phone_accent')).onClick(() => this.link('https://myactivity.google.com/'))
                Span('可能会保存在您的 Google 账号中')
              }.width('100%').fontSize(14).lineHeight(20).fontColor($r('app.color.phone_subtle')).margin({ top: 4 })
            }
            Row({ space: 8 }) { this.textAction('取消', this.close); this.submitButton() }
              .width('100%').margin({ top: 12 }).justifyContent(FlexAlign.End)
          }.width('100%').padding(24)
        }.scrollBar(BarState.Auto)
      }.width('calc(100% - 48vp)').constraintSize({ maxWidth: 400, maxHeight: '90%' }).borderRadius(28)
        .clip(true).backgroundColor($r('app.color.phone_module')).enabled(!this.busy).transition(popupTransition())
    }.width('100%').height('100%')
  }
  @Builder
  options() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_back')).width(24).height(24).fillColor($r('app.color.phone_ink'))
        }.width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('返回').onClick(this.close)
        Text('删除浏览数据').fontSize(22).fontColor($r('app.color.phone_ink')).margin({ left: 12 })
      }.width('100%').height(56).padding({ left: 4 })
      Scroll() {
        Column() {
          this.timeRange()
          Divider()
          ForEach(dataTypes, (item: DataType) => {
            Row({ space: 12 }) {
              Checkbox().select(this.selected.includes(item.key) && (item.key !== 'history' || this.preview.historyAllowed)).selectedColor($r('app.color.phone_accent'))
                .accessibilityText(item.title).onChange((on: boolean) => this.toggle(item.key, on))
              Column({ space: 2 }) {
                Text(item.title).fontSize(16).fontColor($r('app.color.phone_ink'))
                if (item.key === 'history' || item.key === 'tabs') {
                  Text(item.key === 'history' ? this.historySummary() : this.tabSummary()).fontSize(14).fontColor($r('app.color.phone_subtle'))
                }
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                .onClick(() => this.toggle(item.key, !this.selected.includes(item.key)))
            }.height(60).width('100%').enabled(item.key !== 'history' || this.preview.historyAllowed)
          }, (item: DataType) => item.key)
          Divider()
          Row() {
            Text('管理其他 Google 数据').layoutWeight(1).fontSize(16).fontColor($r('app.color.phone_ink'))
            Image(this.googleExpanded ? $r('app.media.phone_up') : $r('app.media.phone_down')).width(24).height(24)
              .fillColor($r('app.color.phone_subtle'))
          }.height(56).onClick(() => { this.googleExpanded = !this.googleExpanded; })
          if (this.googleExpanded) {
            this.textAction('Google 密码管理工具', () => this.link('https://passwords.google.com/'))
            this.textAction('搜索记录', () => this.link('https://myactivity.google.com/product/search'))
            this.textAction('我的活动', () => this.link('https://myactivity.google.com/'))
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 20, right: 20 })
      }.width('100%').layoutWeight(1).align(Alignment.Top)
      Divider()
      Row() { this.submitButton() }.width('100%').justifyContent(FlexAlign.End)
        .padding({ left: 16, right: 16, top: 12, bottom: this.bottomInset + 12 })
    }.width('100%').height('100%').backgroundColor($r('app.color.phone_bookmark_surface')).enabled(!this.busy)
  }
  private toggle(key: string, on: boolean): void {
    if (on === this.selected.includes(key)) { return; }
    this.selected = on ? this.selected.concat([key]) : this.selected.filter((item: string) => item !== key);
  }
  build() {
    if (this.advanced) { this.options() } else { this.dialog() }
  }
}
