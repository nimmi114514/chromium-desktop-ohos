import { PdfView, pdfService, pdfViewManager } from '@kit.PDFKit';
import { StatusBarBackToTop } from 'web_engine/src/main/ets/components/StatusBarBackToTop';
import { PhoneColors } from './PhoneThemeColors';

// Chromium supplies a random cache ID for the committed document. A URL,
// Content-Disposition filename or page title must never select a local file.
export function phonePdfPath(tempDir: string, id: string): string {
  if (!tempDir || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(id)) { return ''; }
  return tempDir + '/phone-pdf/' + id + '.pdf';
}

@Component
export struct PhonePdf {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop source: string;
  @Prop backToTop: boolean = false;
  retry: () => void = () => {};
  private controller: pdfViewManager.PdfController = new pdfViewManager.PdfController();
  private mounted: boolean = false;
  private busy: boolean = false;
  private opened: boolean = false;
  @State phase: string = 'loading';
  @State password: string = '';
  @State wrongPassword: boolean = false;

  aboutToAppear(): void {
    this.mounted = true;
    if (this.source === 'error') { this.phase = 'error'; }
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.password = '';
    // A document being parsed must be released after its promise settles.
    if (!this.busy) { this.release(); }
  }

  private release(): void {
    if (!this.opened) { return; }
    this.opened = false;
    try { this.controller.releaseDocument(); } catch (_) {}
  }

  private async load(): Promise<void> {
    if (!this.mounted || this.busy || this.source === 'loading' || this.source === 'error') { return; }
    const path = phonePdfPath(this.getUIContext().getHostContext()?.getApplicationContext().tempDir || '', this.source);
    if (!path) { this.phase = 'error'; return; }
    this.busy = true;
    this.phase = 'loading';
    const password = this.password;
    this.password = '';
    try {
      this.opened = true;
      const result = await this.controller.loadDocument(path, password);
      if (!this.mounted) { return; }
      if (result === pdfService.ParseResult.PARSE_SUCCESS) {
        this.phase = 'ready';
      } else if (result === pdfService.ParseResult.PARSE_ERROR_PASSWORD) {
        this.wrongPassword = password.length > 0;
        this.phase = 'password';
      } else {
        this.phase = 'error';
      }
    } catch (_) {
      if (this.mounted) { this.phase = 'error'; }
    } finally {
      this.busy = false;
      if (!this.mounted || this.phase !== 'ready') { this.release(); }
    }
  }

  private returnToTop(): void {
    if (this.backToTop && this.mounted && this.opened && this.phase === 'ready') {
      this.controller.goToPage(0);
    }
  }

  build() {
    Stack() {
      if (this.source !== 'loading' && this.source !== 'error') {
        PdfView({controller:this.controller, pageLayout:pdfService.PageLayout.LAYOUT_SINGLE,
          isContinuous:true, showScroll:true, pageFit:pdfService.PageFit.FIT_WIDTH})
          .width('100%').height('100%').onAppear(() => this.load())
      }
      if (this.backToTop && this.phase === 'ready') {
        StatusBarBackToTop({ onBackToTop: () => this.returnToTop() })
      }
      if (this.phase !== 'ready') {
        Column({space:16}) {
          if (this.phase === 'loading') {
            LoadingProgress().width(32).height(32).color(this.colors.accent).accessibilityText('正在加载 PDF')
          } else if (this.phase === 'password') {
            Text('此 PDF 受密码保护').fontColor(this.colors.ink).fontSize(18)
            TextInput({text:this.password, placeholder:'输入密码'})
              .type(InputType.Password).enableAutoFill(false).width('86%').constraintSize({maxWidth:360})
              .onChange((value: string) => { this.password = value; this.wrongPassword = false; })
              .onSubmit(() => { if (this.password) { this.load(); } })
            if (this.wrongPassword) { Text('密码不正确，请重试').fontColor(this.colors.subtle) }
            Button('打开').enabled(!!this.password).onClick(() => this.load())
          } else {
            Text('无法打开 PDF 文件').fontColor(this.colors.ink).fontSize(18)
            Button('重新加载').onClick(() => this.retry())
          }
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor(this.colors.page)
          .id('phonePdfStatus')
      }
    }.id('phonePdfViewer').width('100%').height('100%').clip(true)
      .backgroundColor(this.colors.page)
  }
}
