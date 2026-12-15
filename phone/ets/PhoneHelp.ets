import { PhoneColors } from './PhoneThemeColors';
import { PhonePageScroll } from './PhoneMotion';
interface HelpTopic { title: string; article: string }
const topics: HelpTopic[] = [
  { title: '删除 Chromium 中的浏览数据', article: '2392709' },
  { title: '在 Chromium 中使用标签页', article: '2391819' },
  { title: '创建、查看和修改书签', article: '188842' },
  { title: '在各台设备上使用书签、密码等信息', article: '165139' },
  { title: '更改网站权限设置', article: '114662' }
];

@Component
export struct PhoneHelp {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop bottomInset: number = 0;
  @State query: string = '';
  close: () => void = () => {};
  link: (url: string) => void = () => {};
  private search(): void {
    const query = this.query.trim();
    this.link(query ? 'https://support.google.com/chrome/search?hl=zh-Hans&q=' + encodeURIComponent(query) :
      'https://support.google.com/chrome/?hl=zh-Hans');
  }
  @Builder
  row(icon: Resource, title: string, open: () => void) {
    Row({ space: 16 }) {
      Image(icon).width(24).height(24).fillColor(this.colors.subtle)
      Text(title).layoutWeight(1).fontSize(16).lineHeight(23).fontColor(this.colors.ink)
    }.width('100%').constraintSize({ minHeight: 52 }).padding({ left: 20, right: 16, top: 8, bottom: 8 })
      .accessibilityGroup(true).onClick(open)
  }
  build() {
    Column() {
      Row({ space: 12 }) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_close')).width(24).height(24).fillColor(this.colors.ink)
        }.width(48).height(48).padding(0).backgroundColor(Color.Transparent).accessibilityText('关闭帮助').onClick(this.close)
        Text('帮助').fontSize(22).fontColor(this.colors.ink)
      }.width('100%').height(56).padding({ left: 4 })
      PhonePageScroll({ endInset: this.bottomInset }) {
        Column() {
          Row({ space: 12 }) {
            Image($r('app.media.phone_search')).width(22).height(22).fillColor(this.colors.subtle)
            TextInput({ text: this.query, placeholder: '搜索帮助' }).layoutWeight(1).padding(0).height(48)
              .backgroundColor(Color.Transparent).fontSize(16).enterKeyType(EnterKeyType.Search)
              .onChange((value: string) => { this.query = value; }).onSubmit(() => this.search())
          }.padding({ left: 16, right: 16 }).width('calc(100% - 32vp)').borderRadius(28).backgroundColor(this.colors.field)
            .margin({ top: 12, bottom: 12 })
          Text(this.query ? '搜索结果' : '热门帮助资源').width('100%').padding({ left: 20, top: 12, bottom: 8 })
            .fontColor(this.colors.subtle).fontSize(14).fontWeight(FontWeight.Medium)
          ForEach(topics.filter((item: HelpTopic) => item.title.toLowerCase().includes(this.query.trim().toLowerCase())),
            (item: HelpTopic) => {
              this.row($r('app.media.phone_help_article'), item.title, () =>
                this.link('https://support.google.com/chrome/answer/' + item.article + '?hl=zh-Hans&co=GENIE.Platform%3DAndroid'))
            }, (item: HelpTopic) => item.article)
          this.row($r('app.media.phone_search'), this.query ? '在帮助中心搜索“' + this.query.trim() + '”' : '浏览所有帮助文章', () => this.search())
          Divider().margin({ top: 12, bottom: 8 })
          this.row($r('app.media.phone_feedback'), '发送反馈', () => this.link('https://github.com/nimmi114514/chromium-desktop-ohos/issues'))
        }.width('100%')
      }
    }.width('100%').height('100%').backgroundColor(this.colors.module)
  }
}
