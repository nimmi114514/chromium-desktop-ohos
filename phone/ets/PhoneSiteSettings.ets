import { PhoneColors } from './PhoneThemeColors';
import { PhonePageScroll } from './PhoneMotion';
import { PreferenceGroup, PreferenceHeading, PhoneActionButton, PhoneInlineSearch, PreferenceRadio, PreferenceRow, PreferenceSwitch } from './PhonePreference';
import { accessGroupKey, accessGroups, SiteAccessGroup, SiteRule, SiteSetting, SiteZoom, promptNames, ruleValueLabel, siteChoice, siteDescriptions, siteLabels } from './PhoneSecurityModel';

@Builder
function description(color: ResourceColor, label: string) {
  Text(label).width('100%').fontSize(14).lineHeight(20)
    .padding({ left:32, right:28, top:10, bottom:10 }).fontColor(color)
}

export type RuleChange = (rule: SiteRule, value: number, precise?: boolean) => void;

@Component
export struct PhoneRuleList {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop rules: SiteRule[] = [];
  @Prop showCategory: boolean = false;
  @Prop inGroup: boolean = false;
  @State private selected: string = '';
  @State private query: string = '';
  @State private limit: number = 50;
  change: RuleChange = () => {};

  private title(rule: SiteRule): string {
    if (this.inGroup) { return rule.category === 'storageAccess' ? rule.secondary : rule.primary; }
    const pattern = rule.grant !== undefined ? rule.primary + (rule.grant ? ' · ' + rule.grant : '') :
      rule.category === 'cookies' ? rule.secondary : rule.primary +
      (rule.secondary === '*' || rule.secondary === rule.primary ? '' : ' · ' + rule.secondary);
    if (!this.showCategory) { return pattern; }
    const category = rule.category === 'cookies' ? '第三方 Cookie' : siteLabels.get(rule.category) || rule.category;
    return category + ' · ' + pattern;
  }

  private visible(): SiteRule[] {
    const filter = this.query.trim().toLowerCase();
    return this.rules.filter((rule: SiteRule) => this.title(rule).toLowerCase().includes(filter));
  }

  private choose(rule: SiteRule, value: number, precise?: boolean): void {
    this.selected = '';
    this.change(rule, value, precise);
  }

  @Builder
  editor(rule: SiteRule) {
    Column() {
      if (rule.canAllow) {
        PreferenceRadio({ group:'siteRule', value:'allow', isSelected:rule.allowed,
          label:rule.category === 'desktop' ? '桌面版视图' : '允许',
          choose:() => this.choose(rule, 1, rule.precise) })
      }
      if (rule.allowed && rule.precise !== undefined) {
        PreferenceSwitch({ label:'精确位置', isOn:!!rule.precise,
          change:(on:boolean) => this.choose(rule, 1, on) })
      }
      if (rule.grant === undefined && rule.category !== 'storageAccess') {
        PreferenceRadio({ group:'siteRule', value:'block', isSelected:rule.value === 2,
          label:rule.category === 'desktop' ? '移动版视图' : '屏蔽',
          choose:() => this.choose(rule, 2) })
      }
      Button(rule.grant === undefined ? '移除例外情况' : '撤销访问权限').fontSize(14).backgroundColor(Color.Transparent).fontColor(this.colors.accent)
        .onClick(() => this.getUIContext().showAlertDialog({
          title:rule.grant === undefined ? '重置网站设置？' : '撤销访问权限？', message:this.title(rule),
          primaryButton:{ value:'取消',action:() => {} },
          secondaryButton:{ value:rule.grant === undefined ? '重置' : '撤销',action:() => this.choose(rule, 0) }
        }))
    }.width('100%').padding({bottom:8}).backgroundColor(this.colors.module).borderRadius(4)
  }

  build() {
    if (this.rules.length) {
      PreferenceHeading({ label: this.showCategory ? '权限和内容' : '例外情况' })
      if (this.rules.length > 4 || this.query) {
        Column() {
          PhoneInlineSearch({ value:this.query, hint:'搜索网站',
            change:(value:string) => { this.query = value; this.limit = 50; } })
        }.width('100%').padding({left:16,right:16,bottom:8})
      }
      PreferenceGroup() {
        ForEach(this.visible().slice(0, this.limit), (rule: SiteRule) => {
          PreferenceRow({ label:this.title(rule),
            summary:ruleValueLabel(rule) + (rule.editable ? '' : ' · 由管理员管理'),
            open:() => {
              if (rule.editable) { this.selected = this.selected === JSON.stringify(rule) ? '' : JSON.stringify(rule); }
            } })
          if (rule.editable && this.selected === JSON.stringify(rule)) { this.editor(rule) }
        }, (rule:SiteRule) => JSON.stringify(rule))
      }
      if (!this.visible().length) { description(this.colors.subtle, '未找到匹配的网站') }
      if (this.visible().length > this.limit) {
        Button('显示更多').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
          .onClick(() => { this.limit += 50; })
      }
    }
  }
}

@Component
export struct PhoneSiteCategory {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop item: SiteSetting;
  @Prop bottom: number;
  @Prop rules: SiteRule[] = [];
  @Prop @Watch('addedSite') added: number = 0;
  @State private adding: boolean = false;
  @State private site: string = '';
  @State private domain: boolean = true;
  @State private invalid: boolean = false;
  change: (data:string) => void = () => {};
  showGroup: (group:SiteAccessGroup) => void = () => {};
  permissions: () => void = () => {};
  notifications: () => void = () => {};

  private addedSite(): void {
    if (!this.adding) { return; }
    this.invalid = this.added < 0;
    if (!this.invalid) { this.adding = false; this.site = ''; }
  }

  private toggle(on:boolean): void {
    const update:Record<string,boolean|string> = {};
    update['rulesFor'] = this.item.key;
    update[this.item.key] = on;
    this.change(JSON.stringify(update));
  }

  private exceptionSummary(): string {
    if (this.item.key === 'desktop') {
      return this.item.enabled ? '始终请求访问移动版网站' : '始终请求访问桌面版网站';
    }
    const block = this.item.enabled;
    switch (this.item.key) {
      case 'siteData': return block ? '禁止某个网站将数据保存在您的设备上' : '允许某个网站将数据保存在您的设备上';
      case 'javascript': return block ? '禁止特定网站运行 JavaScript。' : '允许特定网站运行 JavaScript。';
      case 'sound': return block ? '将某个特定网站静音。' : '允许特定网站播放声音。';
      case 'identity': return block ? '禁止使用第三方账号登录特定网站。' : '允许使用第三方账号登录特定网站。';
      case 'optimizer': return block ? '禁止网站使用 V8 优化工具。' : '允许网站使用 V8 优化工具。';
      case 'backgroundSync': return '允许特定网站进行后台同步。';
      case 'automaticDownloads': return '允许网站自动下载多个文件。';
      case 'darkWeb': return '不对特定网站应用深色主题';
      default: return '';
    }
  }

  @Builder
  exception() {
    if (this.adding) {
      Column({space:12}) {
        Text('添加网站例外情况').width('100%').fontSize(18).fontColor(this.colors.ink)
        TextInput({text:this.site,placeholder:'例如 example.com'}).enableAutoFill(false).maxLength(2048)
          .defaultFocus(true).enterKeyType(EnterKeyType.Done)
          .onChange((value:string) => { this.site = value; this.invalid = false; })
        if (this.invalid) { Text('请输入有效的网站地址').width('100%').fontSize(14).fontColor(this.colors.subtle) }
        if (this.item.key === 'desktop') {
          Row({space:12}) {
            Checkbox().select(this.domain).selectedColor(this.colors.accent).onChange((v:boolean) => { this.domain = v; })
            Text('也适用于此域名下的所有网站').fontSize(15).fontColor(this.colors.ink).layoutWeight(1)
              .onClick(() => { this.domain = !this.domain; })
          }.width('100%')
        }
        Row({space:8}) {
          Button('取消').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .onClick(() => { this.adding = false; this.site = ''; })
          Button('添加').enabled(!!this.site.trim()).fontColor(this.colors.onSelected).backgroundColor(this.colors.accent)
            .onClick(() => this.change(JSON.stringify({rulesFor:this.item.key,addSite:this.site.trim(),domain:this.domain})))
        }.width('100%').justifyContent(FlexAlign.End)
      }.width('100%').padding(16).backgroundColor(this.colors.module).borderRadius(4)
    } else {
      PreferenceRow({label:'添加网站例外情况',summary:this.exceptionSummary(),
        open:() => { this.adding = true; this.domain = true; this.invalid = false; }})
    }
  }

  private chooseDefault(on: boolean): void {
    if (!this.item.editable || this.item.enabled === on) { return; }
    if (this.item.key === 'siteData' && !on) {
      this.getUIContext().showAlertDialog({
        title:'您访问的网站可能会停止按预期运行',
        message:'您访问的大多数网站很可能会将数据保存到设备上，例如保存您的偏好设置或您与网站分享的信息，这通常是为了提升您的浏览体验。我们建议您保持此设置的开启状态。',
        primaryButton:{value:'取消',action:() => {}},
        secondaryButton:{value:'关闭',action:() => this.toggle(false)}
      });
      return;
    }
    this.toggle(on);
  }

  @Builder
  controls() {
    if (this.item.key === 'antiAbuse') {
      PreferenceGroup() {
        PreferenceSwitch({ label:siteChoice(this.item.key, true),isOn:this.item.enabled,
          available:this.item.editable,change:(on:boolean) => this.chooseDefault(on) })
      }
      PreferenceHeading({ label: '开启时' })
      description(this.colors.subtle, '您访问的网站可将少量信息保存在 Chromium 中，主要用于验证您不是机器人')
      description(this.colors.subtle, '随着您继续浏览，所访问的网站可从 Chromium 中获取上一个网站提供的相关信息来验证您可能是真实的用户')
      description(this.colors.subtle, '由于网站要求您验证自己是真实用户的情况随之减少，浏览体验将变得更加流畅。')
      PreferenceHeading({ label: '注意事项' })
      description(this.colors.subtle, '处于启用状态时，此设置不会识别您的身份，也不会允许网站查看您的浏览记录。不过，在验证过程中，网站可能会分享少量信息')
    } else {
      if (siteDescriptions.get(this.item.key)?.detail) {
        description(this.colors.subtle, siteDescriptions.get(this.item.key)?.detail || '')
      }
      ForEach([true,false], (on:boolean) => {
        PreferenceRadio({ group:'site-' + this.item.key, value:String(on), isSelected:this.item.enabled === on,
          available:this.item.editable, choose:() => this.chooseDefault(on), label:siteChoice(this.item.key,on) })
      }, (on:boolean) => String(on))
    }
    if (!this.item.editable) { description(this.colors.subtle, '此设置由管理员管理') }
    if (this.item.enabled && this.item.prompt !== undefined) {
      PreferenceHeading({ label: '请求的显示方式' })
      ForEach(promptNames, (label:string,index:number) => {
        PreferenceRadio({label:label,group:'prompt-' + this.item.key,value:String(index),
          isSelected:this.item.prompt === index,available:this.item.editable && !!this.item.promptEditable,
          choose:() => this.change(JSON.stringify({rulesFor:this.item.key,prompt:index}))})
      }, (label:string) => label)
    }
  }

  build() {
    PhonePageScroll({ endInset:this.bottom }) {
      Column() {
        this.controls()
        PreferenceGroup() {
          if (this.item.key === 'desktop' && this.item.enabled) {
            Row({space:14}) {
              Checkbox().select(!!this.item.narrow).selectedColor(this.colors.accent).hitTestBehavior(HitTestMode.None)
              Text('当窗口狭窄时，请求使用移动版视图').fontColor(this.colors.ink).fontSize(16).layoutWeight(1)
            }.width('100%').padding(16).borderRadius(4).backgroundColor(this.colors.module)
              .accessibilityGroup(true).accessibilityChecked(!!this.item.narrow).enabled(!!this.item.windowEditable)
              .onClick(() => this.change(JSON.stringify({rulesFor:'desktop',narrow:!this.item.narrow})))
          }
          if (this.item.key === 'notifications') {
            PreferenceRow({label:'系统通知设置',open:() => this.notifications()})
          } else if (['location','microphone','camera','bluetooth','scanning','clipboard'].includes(this.item.key)) {
            PreferenceRow({label:'系统权限设置',open:() => this.permissions()})
          }
          if (this.item.canAdd) { this.exception() }
          ForEach(accessGroups(this.rules), (group:SiteAccessGroup) => {
            PreferenceRow({ label:group.name,summary:group.summary + ' · ' + group.count + ' 个网站',
              open:() => this.showGroup(group) })
          }, (group:SiteAccessGroup) => JSON.stringify(group))
        }
        PhoneRuleList({ rules:this.rules.filter((rule:SiteRule) => !accessGroupKey(rule)), change:(rule:SiteRule,value:number,precise?:boolean) =>
          this.change(JSON.stringify({rulesFor:this.item.key,remove:rule.primary,secondary:rule.secondary,ruleValue:value,precise:precise})) })
      }.width('100%').padding({top:8,bottom:16})
    }
  }
}

@Component
export struct PhoneZoomSites {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop items: SiteZoom[] = [];
  @Prop bottom: number;
  @State private query: string = '';
  reset: (host:string) => void = () => {};
  open: () => void = () => {};

  build() {
    PhonePageScroll({endInset:this.bottom}) {
      Column() {
        PreferenceGroup() {
          PreferenceRow({label:'默认缩放设置',open:() => this.open()})
        }
        PreferenceHeading({ label: '已保存的网站缩放级别' })
        if (!this.items.length) { description(this.colors.subtle, '尚未保存任何网站的缩放级别') }
        if (this.items.length > 4 || this.query) {
          Column() {
            PhoneInlineSearch({value:this.query,hint:'搜索网站',change:(text:string) => { this.query = text; }})
          }.width('100%').padding(16)
        }
        PreferenceGroup() {
          ForEach(this.items.filter((item:SiteZoom) => item.host.includes(this.query.trim().toLowerCase())), (item:SiteZoom) => {
            Row({space:12}) {
              Text(item.host).fontSize(16).fontColor(this.colors.ink).layoutWeight(1)
              Text(item.percent + '%').fontSize(14).fontColor(this.colors.subtle)
              PhoneActionButton({source:$r('app.media.phone_close'),label:'重置缩放',activate:() => this.reset(item.host)})
            }.width('100%').backgroundColor(this.colors.module).borderRadius(4).padding({left:16,right:4,top:6,bottom:6})
          }, (item:SiteZoom) => JSON.stringify(item))
        }
        if (this.items.length) {
          Button('删除已保存的缩放级别').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .onClick(() => this.getUIContext().showAlertDialog({
              title:'要删除已保存的缩放级别？',message:'这会将列表中所有网站的缩放级别重置为默认值。',
              primaryButton:{value:'取消',action:() => {}},secondaryButton:{value:'删除',action:() => this.reset('*')}
            }))
        }
      }.width('100%').padding({top:8,bottom:16})
    }
  }
}
