import { PhoneRuleList, RuleChange } from './PhoneSiteSettings';
import { PhoneColors } from './PhoneThemeColors';
import { PhonePageScroll, PhoneSheetPages, settingsPageSpring } from './PhoneMotion';
import { PreferenceGroup, PreferenceHeading, PhoneInlineSearch, PhoneActionButton, PreferenceRadio, PreferenceRow, PreferenceSwitch, PreferenceValue } from './PhonePreference';
import { SiteData, filterSites, siteUsage, hasRiskCounts, DnsProvider, PrivacyState, SafetyState, SiteRule, SiteSetting, dnsSummary, guideSteps, httpsSummary,
  passwordRisk, passwordSummary, preloadNames, protectionNames, cookieChoices, cookieDetails, protectionDetails, preloadDetails, secureDnsDescription } from './PhoneSecurityModel';

const safetyHelp = 'https://support.google.com/chrome/answer/9890866?hl=zh-Hans';

const guideTitle = new Map<string, string>([
  ['welcome', '查看您的主要隐私和安全设置'], ['improve', '改善搜索和浏览体验'],
  ['history', '同步历史记录'], ['protection', '安全浏览'], ['cookies', '第三方 Cookie'], ['done', '您已完成隐私指南']
]);

@Builder
function note(color: ResourceColor, label: string) {
  Text(label).width('100%').fontSize(14).lineHeight(20).fontColor(color)
    .padding({left:32,right:28,top:10,bottom:10})
}

@Component
export struct PhonePrivacy {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop page: string;
  @Prop match: string = '';
  @State private highlighted: string = '';
  private scroller: Scroller = new Scroller();
  private revealed: boolean = false;
  @Prop bottom: number;
  @Prop @Watch('dnsResult') info: PrivacyState;
  @Prop prefs: SiteSetting[];
  @Prop level: number;
  @Prop editable: boolean;
  @Prop improve: boolean = false;
  @Prop canImprove: boolean = false;
  @Prop history: boolean = false;
  @Prop canHistory: boolean = false;
  @Prop hasAccount: boolean = false;
  @Prop rules: SiteRule[] = [];
  @Prop @Watch('siteResult') added: number = 0;
  @Prop lockEnabled: boolean = false;
  @Prop lockAvailable: boolean = false;
  lock: (on: boolean) => void = () => {};
  open: (name: string) => void = () => {};
  link: (url: string) => void = () => {};
  change: (data: string) => void = () => {};
  cookieRule: (data: string) => void = () => {};
  protection: (level: number) => void = () => {};
  google: (name: string, on: boolean) => void = () => {};
  back: () => void = () => {};
  @State private adding: boolean = false;
  @State private domain: string = '';
  @State private invalid: boolean = false;
  @State private custom: boolean = false;
  @State private endpoint: string = '';
  @Link step: number;
  @State private steps: string[] = [];

  aboutToAppear(): void {
    this.initSteps();
    this.endpoint = this.info.dnsTemplate || '';
    this.highlighted = this.match;
  }

  // The link is near the bottom of Privacy. Wait for its actual layout rather
  // than estimating an offset from the number of visible optional rows.
  private revealDnsEntry(): void {
    if (this.revealed || this.highlighted !== '使用安全 DNS' || this.page !== '隐私与安全') { return; }
    const ui = this.getUIContext();
    try {
      const nodes = ui.getComponentUtils();
      const list = nodes.getRectangleById('phonePrivacyOverview');
      const row = nodes.getRectangleById('phonePrivacyDnsEntry');
      if (!row.size.height || !list.size.height) { return; }
      this.scroller.scrollTo({ xOffset: 0, yOffset: Math.max(0, ui.px2vp(row.windowOffset.y - list.windowOffset.y) - 16) });
      this.revealed = true;
    } catch (_) {}
  }

  private dnsResult(): void {
    if (this.page !== '使用安全 DNS' || this.info.dnsInvalid) { return; }
    if (!this.custom || this.info.dnsTemplate === this.endpoint.trim()) {
      this.custom = false;
      this.endpoint = this.info.dnsTemplate || '';
    }
  }

  private initSteps(): void {
    this.steps = guideSteps(this.canImprove, this.canHistory && this.history, this.editable ? this.level : -1,
      !!this.info.cookiesEditable);
  }

  private siteResult(): void {
    this.invalid = this.added < 0;
    if (this.added > 0) { this.adding = false; this.domain = ''; }
  }

  private toggle(key: string, on: boolean): void {
    const change: Record<string, boolean> = {};
    change[key] = on;
    this.change(JSON.stringify(change));
  }

  private pref(key: string): SiteSetting | undefined {
    return this.prefs.find((item:SiteSetting) => item.key === key);
  }

  @Builder
  nativeSwitch(key: string, label: string, detail: string = '') {
    if (this.pref(key)) {
      PreferenceSwitch({label:label || (this.pref(key)?.enabled ? '已启用' : '关闭'),detail:detail,
        isOn:!!this.pref(key)?.enabled,available:!!this.pref(key)?.editable,
        change:(on:boolean) => this.toggle(key,on)})
    }
  }

  @Builder
  overview() {
    PreferenceHeading({ label: '隐私权' })
    PreferenceGroup() {
      PreferenceRow({label:'删除浏览数据',summary:'删除历史记录、Cookie、网站数据、缓存内容…',
        open:() => this.open('删除浏览数据')})
      PreferenceRow({label:'隐私指南',summary:'逐步了解重要的隐私和安全设置',
        open:() => this.open('隐私指南')})
      if (this.info.blockThirdParty !== undefined) {
        PreferenceRow({label:'第三方 Cookie',summary:this.info.blockThirdParty ? '已屏蔽第三方 Cookie' : '允许使用第三方 Cookie',
          open:() => this.open('第三方 Cookie')})
      }
      PreferenceRow({label:'发送“Do Not Track”请求',summary:this.pref('tracking')?.enabled ? '已启用' : '关闭',
        open:() => this.open('发送“Do Not Track”请求')})
      if (this.pref('optOut')) {
        PreferenceRow({label:'通用退出机制',summary:this.pref('optOut')?.enabled ? '已启用' : '关闭',
          open:() => this.open('通用退出机制')})
      }
      if (this.info.preload !== undefined) {
        PreferenceRow({label:'预加载网页',summary:preloadNames[this.info.preload],
          open:() => this.open('预加载网页')})
      }
      PreferenceSwitch({label:'离开 Chromium 时锁定无痕式标签页',
        detail:this.lockAvailable ? '使用设备屏幕锁定功能查看打开的无痕式标签页' : '请先在设备上设置屏幕锁定',
        isOn:this.lockEnabled,available:this.lockAvailable,change:(on:boolean) => this.lock(on)})
    }
    PreferenceHeading({ label: '安全' })
    PreferenceGroup() {
      PreferenceRow({label:'安全浏览',summary:protectionNames[this.level] || '',open:() => this.open('安全浏览')})
      this.nativeSwitch('leaks','发现密码遭遇数据泄露时向您发出警告','当您使用的密码遭遇数据泄露时，Chromium 会通知您')
      if (this.info.httpsMode !== undefined) {
        PreferenceRow({label:'在使用不安全的连接前询问',summary:httpsSummary(this.info.httpsMode),
          open:() => this.open('在使用不安全的连接前询问')})
      }
      if (this.info.dnsMode !== undefined) {
        PreferenceRow({label:'使用安全 DNS',summary:dnsSummary(this.info),highlighted:this.highlighted === '使用安全 DNS',
          open:() => this.open('使用安全 DNS')}).id('phonePrivacyDnsEntry')
          .onAreaChange(() => this.revealDnsEntry())
      }
      this.nativeSwitch('canMakePayment','查询付款方式','允许网站检查您是否已保存付款方式')
    }
    Row() {
      if (this.hasAccount) {
        Button('同步').fontSize(14).backgroundColor(Color.Transparent).fontColor(this.colors.accent)
          .onClick(() => this.open('账号'))
      }
      Button('Google 服务').fontSize(14).backgroundColor(Color.Transparent).fontColor(this.colors.accent)
        .onClick(() => this.open('Google 服务'))
    }.width('100%').padding({left:16,top:12})
  }

  @Builder
  cookieDetails(blocked:boolean) {
    if (blocked) {
      PreferenceHeading({ label: '阻止第三方 Cookie' })
      note(this.colors.subtle, '网站无法通过第三方 Cookie 了解您在不同网站上的浏览活动。')
      note(this.colors.subtle, '网站仍可使用自己的 Cookie，例如让您保持登录状态。')
      note(this.colors.subtle, '嵌入的内容或某些网站上的功能可能无法正常运行。您可以为信任的网站添加例外情况。')
      if (this.info.relatedSites !== undefined) {
        PreferenceGroup() {
          PreferenceSwitch({label:'允许关联网站查看您在该群组中的活动记录',
            detail:'公司可以定义一组网站，允许它们使用 Cookie 在该群组中分享您的活动记录。在无痕模式下，此设置处于关闭状态。',
            isOn:!!this.info.relatedSites,available:!!this.info.blockThirdParty && !!this.info.relatedEditable,
            change:(on:boolean) => this.toggle('relatedSites',on)})
        }
      }
    } else {
      PreferenceHeading({ label: '允许第三方 Cookie' })
      note(this.colors.subtle, '网站可以使用 Cookie 记住您的偏好设置、让您保持登录状态和提供个性化内容。')
      note(this.colors.subtle, '您访问的网站可以嵌入其他网站的内容。这些网站可以使用第三方 Cookie 了解您在不同网站上的浏览活动。')
      note(this.colors.subtle, '在无痕模式下，系统会屏蔽第三方 Cookie。')
    }
  }

  @Builder
  cookies(guide: boolean) {
    if (!guide) {
      note(this.colors.subtle, '您访问的网站可以嵌入其他网站的内容，例如图片、广告和文字。由这类其他网站设置的 Cookie 称为第三方 Cookie。')
    }
    ForEach([0,1], (i: number) => {
      Row() {
        Column() {
          PreferenceRadio({label:cookieChoices[i],value:String(i),group:guide ? 'guideCookie' : 'cookies',
            detail:cookieDetails[i],
            isSelected:this.info.blockThirdParty === (i === 1),available:!!this.info.cookiesEditable,
            choose:() => this.toggle('blockThirdParty', i === 1)})
        }.layoutWeight(1)
        if (!guide) {
          PhoneActionButton({source:$r('app.media.phone_history_info'),label:cookieChoices[i] + '详情',
            activate:() => this.open(i === 0 ? '允许第三方 Cookie' : '阻止第三方 Cookie')})
        }
      }.width('100%').padding({right:guide ? 0 : 12})
    })
    if (!guide) {
      if (this.info.cookiesEditable) {
        if (this.adding) {
          Column({space:8}) {
            TextInput({text:this.domain,placeholder:'例如 example.com'}).enableAutoFill(false)
              .onChange((v:string) => { this.domain = v; this.invalid = false; })
            if (this.invalid) { note(this.colors.subtle, '请输入有效的网站地址') }
            Row() {
              Button('取消').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
                .onClick(() => { this.adding = false; this.domain = ''; })
              Button('添加').enabled(!!this.domain.trim()).fontColor(this.colors.onSelected).backgroundColor(this.colors.accent)
                .onClick(() => this.cookieRule(JSON.stringify({rulesFor:'cookies',addSite:this.domain.trim()})))
            }.width('100%').justifyContent(FlexAlign.End)
          }.width('100%').padding(20)
        } else {
          PreferenceGroup() {
            PreferenceRow({label:'添加网站例外情况',summary:this.info.blockThirdParty ? '允许指定网站使用第三方 Cookie' : '为指定网站屏蔽第三方 Cookie',
              open:() => { this.adding = true; this.invalid = false; }})
          }
        }
      }
      PhoneRuleList({rules:this.rules,change:(rule:SiteRule,value:number) =>
        this.cookieRule(JSON.stringify({rulesFor:'cookies',remove:rule.primary,secondary:rule.secondary,ruleValue:value}))})
    }
  }

  @Builder
  choices(safe: boolean, guide: boolean) {
    ForEach(guide ? [2,1] : [2,1,0], (option:number) => {
      Row() {
        Column() {
          PreferenceRadio({label:safe ? protectionNames[option] : preloadNames[option],value:String(option),
            group:guide ? 'guideSafe' : (safe ? 'protection' : 'preload'),
            isSelected:option === (safe ? this.level : this.info.preload),
            available:safe ? this.editable : !!this.info.preloadEditable,
            detail:safe ? protectionDetails[option] : preloadDetails[option],
            choose:() => {
              if (safe) { this.protection(option); }
              else { this.change(JSON.stringify({preload:option})); }
            }})
        }.layoutWeight(1)
        if (option !== 0 && !guide) {
          Divider().vertical(true).height(32).color(this.colors.outline)
          PhoneActionButton({source:$r('app.media.phone_safety_info'),label:'详细了解' + (safe ? protectionNames[option] : preloadNames[option]),
            activate:() => this.open(safe ? protectionNames[option] : preloadNames[option])})
        }
      }.width('100%').padding({right:12,top:4,bottom:4})
    })
  }

  @Builder
  protectionDetail(enhanced: boolean) {
    note(this.colors.subtle, enhanced ? '主动提供实时保护，防范危险的网站、下载内容和扩展程序。' :
      '当您访问危险的网站或下载危险的内容时，Chromium 会向您发出警告。')
    PreferenceHeading({ label: '开启后' })
    PreferenceGroup() {
      PreferenceValue({label:'网站和下载内容',detail:enhanced ?
        '基于比“标准保护”更全面的网站数据进行分析，针对危险网站（甚至是 Google 之前未知的网站）向您发出警告。' :
        'Chromium 会对照已知的不安全网站列表检查网址。'})
      PreferenceValue({label:'密码',detail:'若您使用的密码遭遇了数据泄露，向您发出警告。'})
    }
    if (enhanced) {
      PreferenceHeading({ label: '注意事项' })
      note(this.colors.subtle, '会向 Google 安全浏览服务发送网址、部分网页内容、下载内容和系统活动，以检查是否存在安全威胁。')
      note(this.colors.subtle, '如果您已登录，系统可能会暂时将这些数据与您的 Google 账号相关联。')
    }
    Button('了解详情').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
      .onClick(() => this.link('https://support.google.com/chrome/answer/13844634?hl=zh-Hans'))
  }

  @Builder
  https() {
    PreferenceGroup() {
      PreferenceSwitch({label:'在使用不安全的连接前询问',detail:'在建立连接时优先使用 HTTPS，并在网站不支持 HTTPS 时向您发出警告',
        isOn:(this.info.httpsMode || 0) > 0,available:!!this.info.httpsEditable,
        change:(on:boolean) => this.change(JSON.stringify({httpsMode:on ? (this.info.balanced ? 3 : 2) : 0}))})
    }
    if (this.info.balanced) {
      ForEach([3,2], (value: number) => {
        PreferenceRadio({label:httpsSummary(value),group:'https',value:String(value),
          detail:value === 3 ? '不适用于专用网站，例如您公司网络中的网站' : '包括专用网站',
          available:!!this.info.httpsEditable && !!this.info.httpsMode,isSelected:this.info.httpsMode === value,
          choose:() => this.change(JSON.stringify({httpsMode:value}))})
      })
    }
  }

  @Builder
  dns() {
    PreferenceGroup() {
      PreferenceSwitch({label:'使用安全 DNS',detail:secureDnsDescription,highlighted:this.highlighted === '使用安全 DNS',
        isOn:!!this.info.dnsMode,available:!!this.info.dnsEditable,
        change:(on:boolean) => { this.custom = false; this.change(JSON.stringify({dnsMode:on ? 1 : 0})); }})
    }
    if (this.info.dnsMode) {
      PreferenceRadio({label:'使用您当前的服务提供商',detail:'安全 DNS 未必一直可用',
        value:'auto',group:'dns',isSelected:!this.custom && this.info.dnsMode === 1,available:!!this.info.dnsEditable,
        choose:() => { this.custom = false; this.change(JSON.stringify({dnsMode:1})); }})
      PreferenceRadio({label:'选择其他服务提供商',value:'secure',group:'dns',
        isSelected:this.custom || this.info.dnsMode === 2,available:!!this.info.dnsEditable,choose:() => { this.custom = true; }})
      if (this.custom || this.info.dnsMode === 2) {
        Column() {
          ForEach(this.info.providers || [], (entry:DnsProvider) => {
            Row() {
              Column() {
                PreferenceRadio({label:entry.name,group:'dnsProvider',value:entry.server,
                  isSelected:!this.custom && this.info.dnsTemplate === entry.server,available:!!this.info.dnsEditable,
                  choose:() => {
                    this.custom = false; this.change(JSON.stringify({dnsMode:2,dnsTemplate:entry.server}));
                  }})
              }.layoutWeight(1)
              if (entry.policy.startsWith('https://')) {
                PhoneActionButton({source:$r('app.media.phone_safety_info'),label:'隐私权政策',activate:() => this.link(entry.policy)})
              }
            }.width('100%')
          }, (entry:DnsProvider) => entry.server)
          PreferenceRadio({label:'自定义',group:'dnsProvider',value:'custom',available:!!this.info.dnsEditable,
            isSelected:this.custom || dnsSummary(this.info) === '自定义',choose:() => { this.custom = true; }})
          if (this.custom || dnsSummary(this.info) === '自定义') {
            Row({space:8}) {
              TextInput({text:this.endpoint,placeholder:'输入 DNS 提供商网址'}).enableAutoFill(false).layoutWeight(1)
                .onChange((v:string) => { this.endpoint = v; })
              Button('保存').enabled(!!this.endpoint.trim() && !!this.info.dnsEditable)
                .fontColor(this.colors.onSelected).backgroundColor(this.colors.accent).onClick(() => {
                  this.change(JSON.stringify({dnsMode:2,dnsTemplate:this.endpoint.trim()}));
                })
            }.padding(12).width('100%')
            if (this.info.dnsInvalid) { note(this.colors.subtle, '请输入有效的 DNS 提供商网址') }
          }
        }.padding({left:24,right:16}).width('100%')
      }
    }
    if (!this.info.dnsEditable) { note(this.colors.subtle, '此设置由您的设备或管理员控制。') }
  }

  private slide(): string { return this.steps[this.step] || 'welcome'; }

  private advance(delta: number): void {
    if (this.step === 0) { this.initSteps(); }
    const next = this.step + delta;
    if (next < 0 || next >= this.steps.length) { this.step = 0; this.back(); return; }
    this.getUIContext().animateTo({curve:settingsPageSpring}, () => { this.step = next; });
  }

  private art(page: string): Resource {
    switch (page) {
      case 'improve': return $r('app.media.phone_privacy_guide_msbb');
      case 'history': return $r('app.media.phone_privacy_guide_history_sync');
      case 'cookies': return $r('app.media.phone_privacy_guide_cookies');
      case 'protection': return $r('app.media.phone_privacy_guide_sb');
      case 'done': return $r('app.media.phone_privacy_guide_done');
      default: return $r('app.media.phone_privacy_guide_welcome');
    }
  }

  @LocalBuilder
  guidePage(page: string) {
    PhonePageScroll() {
      Column() {
        Image(this.art(page)).width('100%').constraintSize({maxWidth:300}).height(180)
          .objectFit(ImageFit.Contain).accessibilityLevel('no')
        Text(guideTitle.get(page) || '').fontSize(24).textAlign(TextAlign.Center)
          .fontColor(this.colors.ink).margin({left:24,right:24,top:8,bottom:16})
        if (page === 'welcome') {
          note(this.colors.subtle, '只需几步，即可选择适合您的隐私和安全设置。')
          note(this.colors.subtle, '您所做的更改会立即保存。您可以随时返回设置进行调整。')
        } else if (page === 'improve') {
          PreferenceGroup() {
            PreferenceSwitch({label:'改善搜索和浏览体验',detail:'向 Google 发送您访问的网页的网址',
              isOn:this.improve,available:this.canImprove,change:(on:boolean) => this.google('improve',on)})
          }
          PreferenceHeading({ label: '开启后' })
          note(this.colors.subtle, 'Google 可以根据您访问的网页，提供更实用的搜索建议和浏览体验。')
        } else if (page === 'history') {
          PreferenceGroup() {
            PreferenceSwitch({label:'历史记录',isOn:this.history,available:this.canHistory,
              change:(on:boolean) => this.google('typedUrls',on)})
          }
          PreferenceHeading({ label: '开启后' })
          note(this.colors.subtle, '在您登录的设备上访问浏览历史记录。')
        } else if (page === 'protection') {
          this.choices(true,true)
        } else if (page === 'cookies') {
          this.cookies(true)
        } else {
          note(this.colors.subtle, '您还可以在以下位置管理其他隐私和安全设置。')
          PreferenceGroup() {
            PreferenceRow({label:'Google 服务',open:() => this.open('Google 服务')})
            PreferenceRow({label:'安全检查',open:() => this.open('安全检查')})
          }
        }
      }.width('100%').padding({top:16,bottom:16})
    }
  }

  @Builder
  guide() {
    Column() {
      Column() {
        PhoneSheetPages({route:this.steps.slice(0, this.step + 1).join('/'), fit:false,
          crossfade:true, page:this.guidePage})
      }.layoutWeight(1)
      Row() {
        if (this.step > 0) {
          Button('上一步').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
            .onClick(() => this.advance(-1))
        }
        Blank()
        Row({space:6}) {
          ForEach(this.steps, (page:string) => {
            Circle().width(8).height(8).fill(this.slide() === page ? this.colors.accent : this.colors.outline)
              .stroke(Color.Transparent).strokeWidth(0)
          })
        }.accessibilityGroup(true).accessibilityText('第 ' + (this.step + 1) + ' 步，共 ' + this.steps.length + ' 步')
        Blank()
        Button(this.step === 0 ? '开始使用' : this.slide() === 'done' ? '完成' : '下一步')
          .fontColor(this.colors.onSelected).backgroundColor(this.colors.accent).onClick(() => this.advance(1))
      }.width('100%').padding({left:16,right:16,top:12,bottom:12 + this.bottom})
    }.width('100%').height('100%')
  }

  build() {
    if (this.page === '隐私指南') {
      this.guide()
    } else {
      PhonePageScroll({scroller:this.scroller,endInset:this.bottom}) {
        Column() {
          if (this.page === '隐私与安全') {
            this.overview()
          } else if (this.page === '第三方 Cookie') {
            this.cookies(false)
          } else if (this.page === '允许第三方 Cookie' || this.page === '阻止第三方 Cookie') {
            this.cookieDetails(this.page === '阻止第三方 Cookie')
          } else if (this.page === '发送“Do Not Track”请求') {
            PreferenceGroup() {
              this.nativeSwitch('tracking','')
            }
            note(this.colors.subtle, '如果您启用了“不跟踪”，您的浏览流量中将会包含一项请求。具体影响取决于网站是否会回应该请求以及如何解读该请求。')
            note(this.colors.subtle, '例如，某些网站在收到该请求后，可能会向您展示相应的广告（这些广告并不是根据您访问过的其他网站而展示的）。许多网站仍会出于一些目的收集并使用您的浏览数据，例如，为了提高安全性，为了提供相关内容、广告和推荐内容，以及为了生成报告统计信息。')
          } else if (this.page === '通用退出机制') {
            PreferenceGroup() {
              this.nativeSwitch('optOut','')
            }
            note(this.colors.subtle, '请求网站不要出售或分享您的个人信息。')
          } else if (this.page === '安全浏览') {
            this.choices(true,false)
          } else if (this.page === '增强型保护' || this.page === '标准保护') {
            this.protectionDetail(this.page === '增强型保护')
          } else if (this.page === '预加载网页') {
            note(this.colors.subtle, '如果 Chromium 预加载它认为您可能会访问的网页，您便可更快速地浏览和搜索')
            this.choices(false,false)
          } else if (this.page === '标准预加载' || this.page === '扩展型预加载') {
            PreferenceHeading({ label: '开启后' })
            note(this.colors.subtle, this.page === '标准预加载' ? '预加载 Chromium 认为您可能会访问的网页。' :
              '更频繁地预加载 Chromium 认为您可能会访问的网页。此设置可能会消耗更多数据流量。')
            PreferenceHeading({ label: '注意事项' })
            note(this.colors.subtle, '如果您允许使用 Cookie，Chromium 便可能会使用 Cookie 进行预加载。')
            note(this.colors.subtle, this.page === '标准预加载' ?
              '当某个 Google 网站或应用请求以私密方式预加载其网页上的链接时，Chromium 会通过 Google 服务器（而不使用 Cookie）加密和预加载网页。' :
              '当某个网站或应用请求以私密方式预加载其网页上的链接时，Chromium 会通过 Google 服务器（而不使用 Cookie）加密和预加载网页。')
          } else if (this.page === '在使用不安全的连接前询问') {
            this.https()
          } else if (this.page === '使用安全 DNS') {
            this.dns()
          }
        }.id(this.page === '隐私与安全' ? 'phonePrivacyOverview' : 'phonePrivacyDetail-' + this.page)
          .width('100%').padding({top:8,bottom:16})
          .onTouch((event: TouchEvent) => { if (event.type === TouchType.Down) { this.highlighted = ''; } })
      }
    }
  }
}

@Component
export struct PhoneSafety {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop page: string;
  @Prop bottom: number;
  @Prop level: number;
  @Prop @Watch('statusChanged') status: SafetyState;
  @Prop available: boolean;
  @State private expanded: string = '';
  @State private timedOut: boolean = false;
  private retries: number = 0;
  private timer: number = -1;
  private waiting: boolean = false;
  open: (name: string) => void = () => {};
  link: (url: string) => void = () => {};
  request: (command: string) => void = () => {};

  aboutToDisappear(): void { this.observe(false); }

  private observe(visible:boolean): void {
    if (this.waiting === visible) { return; }
    this.waiting = visible;
    clearTimeout(this.timer);
    if (visible) { this.check(false); }
  }

  private check(refresh:boolean): void {
    clearTimeout(this.timer);
    this.timedOut = false;
    this.retries = 0;
    this.query(refresh);
  }

  private query(refresh:boolean): void {
    if (!this.waiting) { return; }
    this.timer = setTimeout(() => { this.timedOut = true; }, 10000);
    this.request(refresh ? 'refresh' : '');
  }

  private statusChanged(): void {
    clearTimeout(this.timer);
    if (!this.waiting) { return; }
    this.timedOut = !!this.status.busy && ++this.retries >= 40;
    if (this.status.busy && !this.timedOut) {
      this.timer = setTimeout(() => this.query(false), 1500);
    }
  }

  private passwordTitle(): string {
    if (this.timedOut) { return '无法获取密码检查结果'; }
    return this.available ? passwordSummary(this.status) : '正在检查密码…';
  }

  private toggle(key:string): void {
    this.getUIContext().animateTo({curve:settingsPageSpring}, () => { this.expanded = this.expanded === key ? '' : key; });
  }

  @Builder
  moduleRow(key: string, title: string, summary: string, icon: Resource, action: string, risk: boolean = false) {
    Column() {
      Row({space:16}) {
        if (key === 'passwords' && this.status.busy && !this.timedOut) {
          LoadingProgress().width(24).height(24).color(this.colors.accent)
        } else {
          Image(risk ? $r('app.media.phone_safety_warn') : icon).width(24).height(24)
            .fillColor(risk ? '#D93025' : this.colors.subtle).accessibilityLevel('no')
        }
        Text(title).fontSize(16).fontColor(this.colors.ink).layoutWeight(1)
        Image($r('app.media.phone_down')).width(24).height(24).fillColor(this.colors.subtle)
          .rotate({angle:this.expanded === key ? 180 : 0}).accessibilityLevel('no')
      }.width('100%').constraintSize({minHeight:64}).padding({left:16,right:16,top:12,bottom:12})
        .id('phoneSafety-' + key).accessibilityGroup(true).accessibilityText(title).onClick(() => this.toggle(key))
      if (this.expanded === key) {
        Column({space:12}) {
          Text(summary).width('100%').fontSize(14).lineHeight(20).fontColor(this.colors.subtle)
          Button(action).fontSize(14).fontColor(this.colors.accent).backgroundColor(this.colors.field)
            .onClick(() => this.open(action))
        }.alignItems(HorizontalAlign.Start).width('100%').padding({left:56,right:16,bottom:16})
      }
    }.width('100%').backgroundColor(this.colors.module).borderRadius(4)
  }

  @Builder
  tip(title:string, summary:string, target:string) {
    Row({space:16}) {
      Image($r('app.media.phone_safety_tips')).width(18).height(18).fillColor(this.colors.subtle)
      Column({space:4}) {
        Text(title).width('100%').fontSize(16).fontColor(this.colors.ink)
        Text(summary).width('100%').fontSize(14).lineHeight(20).fontColor(this.colors.subtle)
      }.layoutWeight(1)
    }.width('100%').padding(16).backgroundColor(this.colors.module).borderRadius(4)
      .accessibilityGroup(true).onClick(() => this.link(target))
  }

  @Builder
  dashboard() {
    Row({space:16}) {
      Image($r('app.media.phone_safety_shield')).width(36).height(36).fillColor(this.colors.accent)
      Text('查看 Chromium 的安全设置、密码检查结果和网站权限。')
        .layoutWeight(1).fontSize(14).lineHeight(20).fontColor(this.colors.subtle)
    }.width('100%').padding({left:32,right:32,top:16,bottom:8})
    PreferenceHeading({ label: '安全状况概览' })
    PreferenceGroup() {
      this.moduleRow('passwords',this.passwordTitle(),
        '检查重复使用和安全性较低的密码，并查看已有的密码泄露警告。',
        hasRiskCounts(this.status) && !passwordRisk(this.status) ? $r('app.media.phone_safety_check') : $r('app.media.phone_safety_lock'),
        '密码检查',passwordRisk(this.status))
      this.moduleRow('protection',this.level < 0 ? '安全浏览' : this.level === 0 ? '安全浏览功能已关闭' : '安全浏览功能已开启',
        protectionNames[this.level] || '安全浏览',$r('app.media.phone_safety_shield'),'安全浏览',this.level === 0)
      this.moduleRow('permissions',this.status.revoked?.length ? '已移除 ' + this.status.revoked.length + ' 个网站的权限' :
        (this.status.revoked ? '没有需要检查的权限' : '网站权限'),
        '查看 Chromium 为不常访问的网站移除的权限。',$r('app.media.phone_safety_info'),
        this.status.revoked?.length ? '已移除的权限' : '网站设置')
    }
    PreferenceHeading({ label: '了解 Chromium 如何保障您的安全' })
    PreferenceGroup() {
      this.tip('Chromium 的安全工具','借助 Chromium 中的工具，您可以安全地浏览并掌控个人数据的安全',safetyHelp)
      this.tip('Chromium 无痕模式','无痕模式可实现私密浏览，与您共用设备的其他人无法知晓您浏览了什么内容',
        'https://support.google.com/chrome/?p=incognito')
      this.tip('安全浏览','在检测到不安全的网站和下载内容时，Chromium 会向您发出警告',
        'https://support.google.com/chrome?p=safe_browsing_preferences')
    }
  }

  build() {
    Column() {
      PhonePageScroll({endInset:this.bottom}) {
        Column() {
          if (this.page === '密码检查') {
            PreferenceHeading({ label: this.passwordTitle() })
            if (hasRiskCounts(this.status)) {
              PreferenceGroup() {
                PreferenceValue({label:'已泄露的密码',detail:String(this.status.compromised || 0)})
                PreferenceValue({label:'重复使用的密码',detail:String(this.status.reused || 0)})
                PreferenceValue({label:'安全性较低的密码',detail:String(this.status.weak || 0)})
              }
            }
            note(this.colors.subtle, '重新检查会分析已保存密码的安全性和重复使用情况。泄露警告来自已记录的检查结果。')
            if (this.timedOut || (this.available && !this.status.busy)) {
              Button('重新检查').fontColor(this.colors.onSelected).backgroundColor(this.colors.accent).margin(16).onClick(() => this.check(true))
            }
            PreferenceGroup() {
              PreferenceRow({label:'Google 密码管理工具',open:() => this.open('Google 密码管理工具')})
              PreferenceRow({label:'检查 Google 账号中的密码',summary:'passwords.google.com',
                open:() => this.link('https://passwords.google.com/checkup/start')})
            }
          } else if (this.page === '已移除的权限') {
            note(this.colors.subtle, '为保护您的隐私，Chromium 移除了您最近未访问的网站的权限。')
            if (this.status.revoked?.length === 0) { note(this.colors.subtle, '没有需要检查的权限') }
            PreferenceGroup() {
              ForEach(this.status.revoked || [], (origin:string) => {
                PreferenceRow({label:origin,summary:'重新允许',open:() => {
                  this.getUIContext().showAlertDialog({
                    title:'要重新授予权限吗？',message:'将恢复 Chromium 自动为 ' + origin + ' 移除的所有权限。',
                    primaryButton:{value:'取消',action:() => {}},
                    secondaryButton:{value:'重新允许',action:() => this.request(JSON.stringify({restore:origin}))}
                  });
                }})
              })
              PreferenceRow({label:'网站设置',open:() => this.open('网站设置')})
            }
          } else {
            this.dashboard()
          }
        }.width('100%').padding({top:8,bottom:16})
      }
    }.width('100%').height('100%')
      .onVisibleAreaChange([0.01], (visible:boolean) => this.observe(visible))
  }
}

@Component
export struct PhoneSites {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop items: SiteData[];
  @Prop host: string = '';
  @Prop bottom: number = 0;
  @Prop busy: boolean = false;
  @State private query: string = '';
  @State private byStorage: boolean = false;
  @State private limit: number = 50;
  private scroll: Scroller = new Scroller();
  select: (host:string) => void = () => {};
  clear: (host:string) => void = () => {};
  @Prop storageOnly: boolean = false;
  change: RuleChange = () => {};
  resetHost: (host:string) => void = () => {};
  resetZoom: (host:string) => void = () => {};

  aboutToAppear(): void { this.byStorage = this.storageOnly; }

  private clearAll(): void {
    this.getUIContext().showAlertDialog({
      title:'删除所有网站数据？',message:'这将删除所有网站存储的数据和 Cookie。您可能会退出部分网站的登录状态。已保存的密码不会被删除。',
      primaryButton:{value:'取消',action:() => {}},secondaryButton:{value:'全部删除',action:() => this.clear('*')}
    });
  }

  private matching(): SiteData[] { return filterSites(this.storageOnly ? this.items.filter((site:SiteData) =>
    site.bytes > 0 || site.cookies > 0) : this.items, this.query, this.byStorage); }

  private restart(): void {
    this.limit = 50;
    if (!this.busy) { this.scroll.scrollTo({xOffset:0,yOffset:0,animation:false}); }
  }

  @Builder
  detail(site: SiteData) {
    PreferenceHeading({ label: '用量' })
    if (site.cookies || site.bytes) {
      PreferenceGroup() {
        PreferenceValue({label:site.host,detail:siteUsage(site)})
      }
      Button('删除数据').margin(12).backgroundColor(this.colors.field).fontColor(this.colors.accent)
        .onClick(() => {
          this.getUIContext().showAlertDialog({
            title:'要删除网站数据吗？',
            message:'将删除 ' + site.host + ' 的 Cookie 和网站数据。您可能会退出该网站的登录状态。',
            primaryButton:{value:'取消',action:() => {}},
            secondaryButton:{value:'删除',action:() => this.clear(site.host)}
          });
        })
    } else { note(this.colors.subtle, '未存储任何数据') }
    if (site.zoom) {
      PreferenceGroup() {
        PreferenceRow({label:'缩放',summary:site.zoom + '% · 重置为默认值',open:() => this.resetZoom(site.host)})
      }
    }
    PhoneRuleList({rules:site.rules,showCategory:true,change:(rule:SiteRule,value:number,precise?:boolean) =>
      this.change(rule,value,precise)})
    if (site.rules.some((rule:SiteRule) => rule.editable) || site.zoom) {
      Button('重置权限和设置').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
        .onClick(() => this.getUIContext().showAlertDialog({
          title:'重置网站设置？',message:'将重置 ' + site.host + ' 的权限、网站例外情况和缩放级别。已保存的网站数据会保留。',
          primaryButton:{value:'取消',action:() => {}},secondaryButton:{value:'重置',action:() => this.resetHost(site.host)}
        }))
    }
  }

  build() {
    Column() {
      if (!this.host) {
        Row({space:8}) {
          Column() {
            PhoneInlineSearch({value:this.query,hint:'搜索网站',change:(v:string) => {
              this.query = v; this.restart();
            }})
          }.layoutWeight(1)
          Button(this.byStorage ? '按用量排序' : '按名称排序').fontSize(14).fontColor(this.colors.accent)
            .backgroundColor(Color.Transparent).onClick(() => { this.byStorage = !this.byStorage; this.restart(); })
        }.width('100%').padding(16)
      }
      if (this.busy) {
        LoadingProgress().width(32).height(32).margin(24).color(this.colors.accent)
      } else {
        Column() {
          PhonePageScroll({scroller:this.scroll,endInset:this.bottom}) {
            Column() {
              if (this.host) {
                ForEach(this.items.filter((item:SiteData) => item.host === this.host), (item:SiteData) => {
                  this.detail(item)
                }, (item:SiteData) => JSON.stringify(item))
                if (!this.items.some((item:SiteData) => item.host === this.host)) {
                  note(this.colors.subtle, '没有此网站的存储数据或权限例外情况')
                }
              } else {
                if (this.storageOnly && this.matching().length && !this.query) {
                  Button('删除所有网站数据').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
                    .onClick(() => this.clearAll())
                }
                PreferenceGroup() {
                  ForEach(this.matching().slice(0,this.limit), (item:SiteData) => {
                    PreferenceRow({label:item.host,summary:siteUsage(item),open:() => this.select(item.host)})
                  }, (item:SiteData) => item.host + '|' + siteUsage(item))
                }
                if (this.matching().length > this.limit) {
                  Button('显示更多').backgroundColor(Color.Transparent).fontColor(this.colors.accent)
                    .onClick(() => { this.limit += 50; })
                } else if (this.matching().length === 0) {
                  note(this.colors.subtle, this.query ? '未找到匹配的网站' : '没有网站数据')
                }
              }
            }.padding({top:8,bottom:16}).width('100%')
          }
        }.layoutWeight(1).width('100%')
      }
    }.width('100%').height('100%')
  }
}
