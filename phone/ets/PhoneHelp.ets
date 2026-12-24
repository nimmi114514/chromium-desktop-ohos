import { PhoneColors } from './PhoneThemeColors';
import { PhonePageScroll } from './PhoneMotion';
import { PhoneActionButton, PreferenceGroup, PreferenceHeading } from './PhonePreference';
import { WIDE_CONTENT_WIDTH } from './PhoneLayout';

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
    Button({ type: ButtonType.Normal }) {
      Row({ space: 16 }) {
        Image(icon).width(24).height(24).fillColor(this.colors.accent)
        Text(title).layoutWeight(1).fontSize(16).lineHeight('24fp').fontColor(this.colors.ink)
      }.width('100%')
    }.width('100%').constraintSize({ minHeight: 56 }).padding(16)
      .borderRadius(4).backgroundColor(this.colors.module).accessibilityText(title).onClick(open)
  }

  build() {
    Column() {
      Row() {
        PhoneActionButton({ source: $r('app.media.phone_back'), label: '返回', activate: this.close })
        Text('帮助').fontSize(22).fontColor(this.colors.ink).layoutWeight(1)
      }.width('100%').height(56)
      Column() {
        Row({ space: 16 }) {
          Image($r('app.media.phone_search')).width(24).height(24).fillColor(this.colors.ink)
          TextInput({ text: this.query, placeholder: '搜索帮助' }).layoutWeight(1).padding(0).height(48)
            .backgroundColor(Color.Transparent).fontSize(16).fontColor(this.colors.ink)
            .placeholderColor(this.colors.subtle).enterKeyType(EnterKeyType.Search).enableAutoFill(false)
            .onChange((value: string) => { this.query = value; }).onSubmit(() => this.search())
          if (this.query) {
            PhoneActionButton({ source: $r('app.media.phone_close'), label: '清空搜索查询',
              activate: () => { this.query = ''; } })
          }
        }.id('phoneHelpSearch').height(48).padding({ left: 16, right: this.query ? 0 : 16 })
          .width('calc(100% - 32vp)').borderRadius(24).backgroundColor(this.colors.module)
          .margin({ top: 4, bottom: 12 })
        PhonePageScroll({ endInset: this.bottomInset }) {
          Column() {
            PreferenceHeading({ label: this.query.trim() ? '搜索结果' : '热门帮助资源' })
            PreferenceGroup() {
              ForEach(topics.filter((item: HelpTopic) => item.title.toLowerCase().includes(this.query.trim().toLowerCase())),
                (item: HelpTopic) => {
                  this.row($r('app.media.phone_help_article'), item.title, () =>
                    this.link('https://support.google.com/chrome/answer/' + item.article + '?hl=zh-Hans&co=GENIE.Platform%3DAndroid'))
                }, (item: HelpTopic) => item.article)
              this.row($r('app.media.phone_search'), this.query.trim() ?
                '在帮助中心搜索“' + this.query.trim() + '”' : '浏览所有帮助文章', () => this.search())
            }
            Blank().height(16).flexGrow(0)
            PreferenceGroup() {
              this.row($r('app.media.phone_feedback'), '发送反馈', () => this.link('https://github.com/nimmi114514/chromium-desktop-ohos/issues'))
            }
          }.width('100%').padding({ bottom: 16 })
        }
      }.width('100%').constraintSize({ maxWidth: WIDE_CONTENT_WIDTH }).layoutWeight(1)
    }.id('phoneHelp').width('100%').height('100%').backgroundColor(this.colors.ntp)
  }
}
