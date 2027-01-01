import { phoneHaptic } from './PhoneHaptics';
import { menuBlurOptions, PhoneColors } from './PhoneThemeColors';
import { common } from '@kit.AbilityKit';
import { ClipboardSuggestion, detectClipboard, readClipboard, requestClipboardRead,
  clipboardLifetime } from 'web_engine/src/main/ets/utils/PhoneClipboard';
import { pasteboard } from '@kit.BasicServicesKit';
import { HomeProvider, ImageSourceKind } from './PhoneHomeSearch';
import { internalAddressLabel, OmniboxBounds, omniboxBounds, omniboxPage, omniboxTileGap } from './PhoneLayout';
import { settingsPageSpring } from './PhoneMotion';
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
  @Link @Watch('queryChanged') query: string;
  @Prop @Watch('refreshClipboard') clipboardTab: number = -1;
  @State private clipboard: ClipboardSuggestion | undefined = undefined;
  @State private completion: string = '';
  @State private completionSelecting: boolean = false;
  private composing: boolean = false;
  private composeBase: string = '';
  private composeFull: boolean = false;
  private armedForQuery: string = '';
  private advancingCompletion: boolean = false;
  private pastePending: boolean = false;
  private pasteTimer: number = -1;
  private applyingSelection: boolean = false;
  private expectedStart: number = -1;
  private expectedEnd: number = -1;
  private clipboardEpoch: number = 0;
  private clipboardExpiry: number = -1;
  private readingClipboard: boolean = false;
  private board?: pasteboard.SystemPasteboard;
  private boardChanged = (): void => { this.refreshClipboard(); };
  selectClipboard: (item: ClipboardSuggestion) => void = () => {};
  @Link @Watch('suggestionsChanged') suggestions: SearchSuggestion[];
  @Prop tablet: boolean;
  @Prop largeScreen: boolean;
  @Prop landscape: boolean;
  @Prop viewport: number;
  @Prop availableHeight: number;
  @Prop anchorLeft: number;
  @Prop anchorWidth: number;
  @Prop startY: number;
  @Prop startWidth: number;
  @Prop home: boolean;
  @Prop currentTab: number;
  @Prop currentUrl: string;
  @Prop currentTitle: string;
  @Prop hint: string;
  @Prop @Watch('contextChanged') privateMode: boolean;
  @Prop voice: boolean;
  @Prop provider: HomeProvider;
  @Prop @Watch('contextChanged') preview: string;
  @Prop sites: FrequentSite[];
  icons: SiteIcons = new SiteIcons();
  private input: TextInputController | undefined = canIUse('SystemCapability.ArkUI.ArkUI.Full') ?
    new TextInputController() : undefined;
  private results: Scroller = new Scroller();
  private mounted: boolean = false;
  fetchIcon: (url: string) => void = () => {};
  suggest: (text: string) => void = () => {};
  submit: () => void = () => {};
  accept: (text: string) => void = () => {};
  open: (url: string) => void = () => {};
  dismiss: () => void = () => {};
  share: (tab: number, address: string) => void = () => {};
  remove: (url: string) => void = () => {};
  notice: (message: string) => void = () => {};
  startVoice: () => void = () => {};
  selectImage: (kind: ImageSourceKind) => void = () => {};
  dropImage: () => void = () => {};

  aboutToAppear(): void {
    this.mounted = true;
    this.composing = false;
    this.composeBase = '';
    this.composeFull = false;
    this.armedForQuery = '';
    this.advancingCompletion = false;
    this.pastePending = false;
    clearTimeout(this.pasteTimer);
    this.pasteTimer = -1;
    this.clearCompletion();
    this.refreshClipboard();
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.composing = false;
    this.composeBase = '';
    this.composeFull = false;
    this.armedForQuery = '';
    this.advancingCompletion = false;
    this.pastePending = false;
    clearTimeout(this.pasteTimer);
    this.pasteTimer = -1;
    this.clearCompletion();
    this.refreshClipboard();
  }

  private clipboardEligible(): boolean {
    return this.mounted && this.clipboardTab >= 0 && !this.query && !this.privateMode && !this.preview;
  }

  private async refreshClipboard(): Promise<void> {
    const epoch = ++this.clipboardEpoch;
    this.clipboard = undefined;
    clearTimeout(this.clipboardExpiry);
    if (!this.clipboardEligible()) {
      try { this.board?.off('update', this.boardChanged); } catch (_) {}
      this.board = undefined;
      return;
    }
    try {
      if (!this.board) {
        this.board = pasteboard.getSystemPasteboard();
        try { this.board.on('update', this.boardChanged); } catch (_) {}
      }
      const item = await detectClipboard(this.board);
      if (!item || epoch !== this.clipboardEpoch || !this.clipboardEligible()) { return; }
      this.clipboard = item;
      this.clipboardExpiry = setTimeout(() => {
        if (epoch === this.clipboardEpoch) {
          this.clipboardEpoch++;
          this.clipboard = undefined;
        }
      }, clipboardLifetime(item.change));
    } catch (_) {}
  }

  private async useClipboard(reveal: boolean): Promise<void> {
    const board = this.board;
    const item = this.clipboard;
    if (!board || !item || this.readingClipboard || !this.clipboardEligible()) { return; }
    if (reveal && item.text) {
      this.clipboard = { change: item.change, link: item.link, text: '' };
      return;
    }
    const epoch = this.clipboardEpoch;
    this.readingClipboard = true;
    try {
      const allowed = await requestClipboardRead(this.getUIContext().getHostContext() as common.UIAbilityContext);
      if (epoch !== this.clipboardEpoch || !this.clipboardEligible()) { return; }
      if (!allowed) {
        this.notice('请在系统设置中允许 Chromium 读取剪贴板');
        return;
      }
      const result = await readClipboard(board, item.change);
      if (epoch !== this.clipboardEpoch || !this.clipboardEligible()) { return; }
      if (board.getChangeCount() !== item.change) { this.refreshClipboard(); return; }
      if (!result) {
        this.clipboard = undefined;
        this.notice('没有可用的剪贴板内容');
        return;
      }
      // Metadata can miss a bare domain or mistake text for a URL. Let the
      // user confirm any changed action or destination before submitting it.
      if (reveal || result.link !== item.link || (item.text && item.text !== result.text)) {
        this.clipboard = result;
      } else {
        this.selectClipboard(result);
      }
    } catch (_) {
      if (epoch === this.clipboardEpoch) { this.notice('无法读取剪贴板'); }
    } finally {
      this.readingClipboard = false;
    }
  }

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
    if (!text || !this.query) { this.results.scrollTo({ xOffset: 0, yOffset: 0 }); }
    this.clearCompletion();
    this.armedForQuery = '';
    this.query = text;
    this.suggest(text);
    if (placeCursor) {
      setTimeout(() => { if (this.query === text) { this.focusInput(text.length); } }, 0);
    }
  }

  private contextChanged(): void {
    this.clearCompletion();
    this.armedForQuery = '';
    this.composing = false;
    this.composeBase = '';
    this.composeFull = false;
    this.refreshClipboard();
  }

  private queryChanged(): void {
    if (!this.advancingCompletion) { this.clearCompletion(); }
    this.refreshClipboard();
  }

  private suggestionsChanged(): void {
    this.refreshCompletion();
  }

  private clearCompletion(): void {
    if (this.completion) { this.completion = ''; }
    this.completionSelecting = false;
    this.applyingSelection = false;
    this.expectedStart = -1;
    this.expectedEnd = -1;
  }

  private completionAllowed(): boolean {
    return this.mounted && !this.tablet && !this.privateMode && !this.preview && !this.composing &&
      !!this.query && this.armedForQuery === this.query;
  }

  // Complete only from history/bookmark rows, and only when the last input was
  // a single character the user typed at the end.
  private completionFor(rows: SearchSuggestion[]): string {
    const typed = this.query;
    if (!typed || this.tablet || this.privateMode || this.preview || this.composing) { return ''; }
    if (/\s$/.test(typed)) { return ''; }
    const prefix = typed.toLowerCase();
    for (let i = 0; i < rows.length; i++) {
      if (rows[i].search) { continue; }
      const fill = rows[i].fill || '';
      if (fill.length > typed.length && fill.slice(0, typed.length).toLowerCase() === prefix) {
        return fill.slice(typed.length);
      }
      // Chromium's formatted fill keeps http(s):// while the user normally
      // types a bare hostname. Complete the display form in that case.
      const plain = fill.replace(/^https?:\/\//i, '');
      if (plain !== fill && plain.length > typed.length &&
        plain.slice(0, typed.length).toLowerCase() === prefix) {
        return plain.slice(typed.length);
      }
    }
    return '';
  }

  private refreshCompletion(): void {
    if (!this.completionAllowed()) {
      if (this.completion) { this.clearCompletion(); }
      return;
    }
    const next = this.completionFor(this.rows());
    if (next === this.completion) { return; }
    if (!next) {
      this.clearCompletion();
      return;
    }
    this.completion = next;
    this.completionSelecting = true;
    this.applyingSelection = true;
    this.expectedStart = this.query.length;
    this.expectedEnd = this.query.length + next.length;
    setTimeout(() => this.showCompletionSelection(next, 0), 0);
  }

  // The input shows typed text plus the completion suffix. Select the suffix so
  // typing replaces it and Backspace removes it, without changing the query
  // that Chromium classifies and suggests for.
  private revealTypedInput(): void {
    try {
      const controller = this.input;
      if (!controller || !this.query) { return; }
      controller.scrollToVisible({ start: 0, end: this.query.length });
    } catch (_) {}
  }

  private showCompletionSelection(suffix: string, attempt: number): void {
    if (!this.mounted || this.completion !== suffix || !this.completionSelecting) {
      this.applyingSelection = false;
      return;
    }
    const full = this.query + suffix;
    const start = this.query.length;
    try {
      const controller = this.input;
      if (!controller) {
        this.clearCompletion();
        return;
      }
      controller.setTextSelection(start, full.length, { menuPolicy: MenuPolicy.HIDE });
      if (suffix) { this.revealTypedInput(); }
      // The text state can reach the component after this callback; confirm the
      // selection was not clamped and retry briefly when it was.
      setTimeout(() => {
        if (!this.mounted || this.completion !== suffix || !this.completionSelecting) {
          this.applyingSelection = false;
          return;
        }
        try {
          const range = controller.getSelection();
          if (range && range.start === start && range.end === full.length) {
            if (suffix) { this.revealTypedInput(); }
            this.applyingSelection = false;
            if (!suffix) { this.completionSelecting = false; }
            return;
          }
        } catch (_) {}
        if (attempt >= 3) {
          this.clearCompletion();
          return;
        }
        this.showCompletionSelection(suffix, attempt + 1);
      }, 16);
    } catch (_) {
      this.clearCompletion();
    }
  }

  private oneCodePoint(text: string): boolean {
    if (!text) { return false; }
    let count = 0;
    for (let i = 0; i < text.length; i++) {
      const high = text.charCodeAt(i);
      if (high >= 0xD800 && high <= 0xDBFF && i + 1 < text.length) {
        const low = text.charCodeAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) { i += 1; }
      }
      count += 1;
      if (count > 1) { return false; }
    }
    return count === 1;
  }

  private firstCodePoint(text: string): string {
    if (!text) { return ''; }
    let end = 1;
    const high = text.charCodeAt(0);
    if (high >= 0xD800 && high <= 0xDBFF && text.length > 1) {
      const low = text.charCodeAt(1);
      if (low >= 0xDC00 && low <= 0xDFFF) { end = 2; }
    }
    return text.slice(0, end);
  }

  // Cancel the native replacement when the user types the first character of
  // the selected completion. Keep the displayed text intact and move the
  // query/completion boundary forward by that character instead.
  private willChange(info: EditableTextChangeValue): boolean {
    if (!this.mounted || this.tablet || this.privateMode || this.preview || this.composing) { return true; }
    if (!this.completion || !this.completionSelecting || this.pastePending) { return true; }
    if (info.previewText && info.previewText.value) { return true; }
    const options = info.options;
    if (!options || !options.oldContent || !options.rangeBefore) { return true; }
    const base = this.query;
    const suffix = this.completion;
    const display = base + suffix;
    const start = options.rangeBefore.start !== undefined ? options.rangeBefore.start : -1;
    const end = options.rangeBefore.end !== undefined ? options.rangeBefore.end : -1;
    if (options.oldContent !== display || start !== base.length || end !== display.length) { return true; }
    const first = this.firstCodePoint(suffix);
    const inserted = info.content.slice(base.length);
    if (!first || info.content.slice(0, base.length) !== base || inserted !== first) { return true; }
    if (!this.oneCodePoint(inserted)) { return true; }
    this.advanceCompletion(first);
    return false;
  }

  private advanceCompletion(character: string): void {
    const base = this.query;
    const suffix = this.completion;
    if (!suffix || !character) { return; }
    const nextQuery = base + character;
    const rest = suffix.slice(character.length);
    const full = nextQuery + rest;
    this.advancingCompletion = true;
    this.query = nextQuery;
    this.advancingCompletion = false;
    this.armedForQuery = rest ? nextQuery : '';
    this.completion = rest;
    this.completionSelecting = true;
    this.applyingSelection = true;
    this.expectedStart = nextQuery.length;
    this.expectedEnd = full.length;
    this.suggest(nextQuery);
    setTimeout(() => this.showCompletionSelection(rest, 0), 0);
  }

  private replacesWholeText(options?: TextChangeOptions): boolean {
    if (!options || !options.oldContent) { return false; }
    const start = options.rangeBefore && options.rangeBefore.start !== undefined ? options.rangeBefore.start : -1;
    const end = options.rangeBefore && options.rangeBefore.end !== undefined ? options.rangeBefore.end : -1;
    return start === 0 && end === options.oldContent.length;
  }

  private inputChanged(value: string, previewText?: PreviewText, options?: TextChangeOptions): void {
    const pasted = this.pastePending;
    this.pastePending = false;
    clearTimeout(this.pasteTimer);
    this.pasteTimer = -1;
    if (previewText && previewText.value) {
      if (!this.composing) {
        this.composing = true;
        this.composeBase = this.query;
        this.composeFull = this.replacesWholeText(options);
      }
      this.clearCompletion();
      this.armedForQuery = '';
      this.change(value, false);
      return;
    }
    if (this.composing) {
      const base = this.composeBase;
      const whole = this.composeFull;
      this.composing = false;
      this.composeBase = '';
      this.composeFull = false;
      let qualifying = this.oneCodePoint(value) && whole;
      if (!qualifying && value.length > base.length && value.slice(0, base.length) === base) {
        qualifying = this.oneCodePoint(value.slice(base.length));
      }
      this.change(value, false);
      if (!pasted && qualifying) { this.armedForQuery = value; }
      return;
    }
    const base = this.query;
    const suffix = this.completion;
    const display = base + suffix;
    if (value === display) {
      // Ignore the echo of our own programmatic completion text.
      return;
    }
    if (suffix && value === base) {
      // Backspace removed the selected suffix; keep the typed query.
      this.clearCompletion();
      this.armedForQuery = '';
      return;
    }
    const oldContent = options ? options.oldContent : display;
    const beforeStart = options && options.rangeBefore && options.rangeBefore.start !== undefined ?
      options.rangeBefore.start : -1;
    const beforeEnd = options && options.rangeBefore && options.rangeBefore.end !== undefined ?
      options.rangeBefore.end : -1;
    const afterStart = options && options.rangeAfter && options.rangeAfter.start !== undefined ?
      options.rangeAfter.start : -1;
    const afterEnd = options && options.rangeAfter && options.rangeAfter.end !== undefined ?
      options.rangeAfter.end : -1;
    let qualifying = false;
    if (!pasted && oldContent === display) {
      if (options) {
        // ArkUI reports the inserted text range in rangeAfter, not the
        // collapsed caret. Typing at the end gives [oldLength, newLength].
        const atEnd = afterStart >= 0 && afterEnd === value.length;
        const fullSelect = beforeStart === 0 && beforeEnd === oldContent.length && oldContent.length > 0;
        const replaceSuffix = suffix !== '' && beforeStart === base.length && beforeEnd === display.length;
        const appendSuffix = suffix !== '' && beforeStart === display.length && beforeEnd === display.length;
        const appendBase = suffix === '' && beforeStart === base.length && beforeEnd === base.length;
        if (atEnd && fullSelect && this.oneCodePoint(value)) {
          qualifying = true;
        } else if (atEnd && replaceSuffix && value.length > base.length &&
          value.slice(0, base.length) === base && this.oneCodePoint(value.slice(base.length))) {
          qualifying = true;
        } else if (atEnd && appendSuffix && value.length > display.length &&
          value.slice(0, display.length) === display && this.oneCodePoint(value.slice(display.length))) {
          qualifying = true;
        } else if (atEnd && appendBase && value.length > base.length &&
          value.slice(0, base.length) === base && this.oneCodePoint(value.slice(base.length))) {
          qualifying = true;
        }
      } else {
        const appendedBase = value.length > base.length && value.slice(0, base.length) === base &&
          this.oneCodePoint(value.slice(base.length));
        const appendedDisplay = value.length > display.length && value.slice(0, display.length) === display &&
          this.oneCodePoint(value.slice(display.length));
        qualifying = suffix !== '' ? appendedBase || appendedDisplay : appendedBase;
      }
    }
    this.change(value, false);
    if (qualifying) { this.armedForQuery = value; }
  }

  private selectionChanged(start: number, end: number): void {
    if (!this.completion) { return; }
    if (this.applyingSelection) { return; }
    if (start === this.expectedStart && end === this.expectedEnd) { return; }
    this.commitCompletionForUser();
  }

  private touched(): void {
    if (this.completion) {
      this.commitCompletionForUser();
    } else {
      this.completionSelecting = false;
    }
  }

  private blurred(): void {
    if (!this.mounted) { return; }
    if (this.completion) { this.commitCompletionForUser(); }
    this.armedForQuery = '';
  }

  private pasteStarted(): void {
    this.pastePending = true;
    clearTimeout(this.pasteTimer);
    this.pasteTimer = setTimeout(() => {
      this.pastePending = false;
      this.pasteTimer = -1;
    }, 200);
  }

  private commitCompletionForUser(): void {
    if (!this.completion) { return; }
    this.change(this.query + this.completion, false);
  }

  private submitCurrent(): void {
    if (this.completion) { this.accept(this.query + this.completion); }
    else { this.submit(); }
  }

  private showingPage(): boolean {
    return !this.home && !this.query && !this.preview && omniboxPage(this.currentUrl, this.privateMode);
  }

  private showSites(): boolean {
    return this.showingPage() && !this.privateMode && this.sites.length > 0;
  }

  private rows(): SearchSuggestion[] {
    if (this.privateMode || this.preview) { return []; }
    return this.suggestions.filter((row: SearchSuggestion) =>
      !(this.showingPage() && row.url === this.currentUrl));
  }

  // Android's sw600dp resources narrow the icon column only when the
  // large display is hosting a window too narrow for the tablet toolbar.
  private iconWidth(): number {
    return this.largeScreen && !this.tablet ? 40 : 56;
  }

  private suggestionHeight(): number {
    // Keep the backdrop full height. Only the results scroll above the IME.
    const gap = this.tablet ? 8 : 4;
    return Math.max(0, this.availableHeight - 8 - 56 - gap - 8);
  }

  private showAttachments(): boolean {
    return !this.privateMode && this.provider.google && this.provider.images;
  }

  private pageLabel(): string {
    return internalAddressLabel(this.currentUrl).replace(/^https?:\/\//i, '');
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

  // Anchor to the tapped fakebox or expand the existing tablet address bar.
  private focusTransition(): TransitionEffect {
    const width = this.frame().width;
    const start = this.tablet ? this.anchorWidth : this.startWidth;
    const scale = start > 0 && width > 0 ? Math.min(1, start / width) : 1;
    return TransitionEffect.asymmetric(
      TransitionEffect.translate({y: this.tablet ? 0 : this.startY})
        .combine(TransitionEffect.scale({x: scale, y: this.startY > 0 && !this.tablet ? 1.12 : 1}))
        .animation({curve: settingsPageSpring}),
      TransitionEffect.OPACITY.animation({curve: settingsPageSpring}));
  }

  // Offer only sources that the current search provider can actually use.
  @Builder
  attachmentMenu() {
    Menu() {
      MenuItem({startIcon:$r('app.media.phone_dl_image'), content:'图库'})
        .onClick(() => this.selectImage('gallery'))
      MenuItem({startIcon:$r('app.media.phone_permission_camera'), content:'摄像头'})
        .onClick(() => this.selectImage('camera'))
      MenuItem({startIcon:$r('app.media.phone_dl_file'), content:'文件'})
        .onClick(() => this.selectImage('file'))
      if (this.voice && !this.query && !this.preview) {
        MenuItem({startIcon:$r('app.media.phone_omnibox_mic'), content:'语音搜索'})
          .onClick(() => this.startVoice())
      }
    }.width(250)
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
      if (this.showAttachments()) {
        Button({type:ButtonType.Circle}) {
          Image($r('app.media.phone_add')).width(24).height(24).fillColor(this.colors.ink)
        }.id('phoneOmniboxAdd').width(48).height(48).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('添加更多搜索条件').bindMenu(this.attachmentMenu(), menuBlurOptions(this.colors))
      } else {
        this.leadingIcon()
      }
      if (this.preview) {
        Stack({alignContent: Alignment.TopEnd}) {
          Image('data:image/jpeg;base64,' + this.preview).width(36).height(36).objectFit(ImageFit.Cover).borderRadius(8)
          Image($r('app.media.phone_omnibox_clear')).width(16).height(16).fillColor(this.colors.ink)
            .backgroundColor(this.colors.page).borderRadius(8)
        }.margin({right:8}).accessibilityText('移除图片').onClick(() => { this.dropImage(); this.focusInput(); })
      }
      TextInput({ text: this.query + this.completion, controller: this.input, placeholder: this.preview ? '添加搜索字词' : this.hint })
        .id('phoneOmnibox').layoutWeight(1).height(48).padding({left:4}).borderRadius(0)
        .backgroundColor(Color.Transparent).fontColor(this.colors.ink).fontSize(16)
        .placeholderColor(this.colors.subtle)
        .caretColor(this.completionSelecting ? Color.Transparent : this.colors.accent)
        .selectionMenuHidden(this.completionSelecting)
        .enableAutoFill(false).type(this.preview ? InputType.Normal : InputType.URL)
        .enterKeyType(this.preview ? EnterKeyType.Search : EnterKeyType.Go)
        .onVisibleAreaChange([0.01], (visible: boolean) => { if (visible) { this.focusInput(); } })
        .onWillChange((info: EditableTextChangeValue) => this.willChange(info))
        .onChange((value: string, previewText?: PreviewText, options?: TextChangeOptions) =>
          this.inputChanged(value, previewText, options))
        .onPaste((content: string) => this.pasteStarted())
        .onTextSelectionChange((start: number, end: number) => this.selectionChanged(start, end))
        .onTouch((event: TouchEvent) => { if (event.type === TouchType.Down) { this.touched(); } })
        .onBlur(() => this.blurred())
        .onSubmit(() => this.submitCurrent())
      if (this.query) {
        PhoneActionButton({source:$r('app.media.phone_omnibox_clear'), label:'清除文字',
          activate: () => this.change('', true)})
      }
      if (this.preview) {
        PhoneActionButton({source:$r('app.media.phone_search'), label:'搜索', activate:this.submit})
      } else if (!this.query && !this.privateMode && this.voice && !this.showAttachments()) {
        PhoneActionButton({source:$r('app.media.phone_omnibox_mic'), label:'语音搜索', activate:this.startVoice})
      }
    }.width('calc(100% - 16vp)').height(56).borderRadius(16).padding({left:4,right:4})
      .backgroundColor(this.colors.module).transition(this.focusTransition())
  }

  @Builder
  addressIcon(address: string) {
    if (/^chrome:\/\//i.test(address)) {
      Image($r('app.media.phone_image_preview_globe')).width(24).height(24).fillColor(this.colors.subtle)
    } else {
      PhoneSiteIcon({url:address, diameter:32, icons:this.icons, fetch:this.fetchIcon})
    }
  }

  @Builder
  pageActions() {
    Row() {
      Row() {
        Stack() {
          if (this.privateMode) {
            Image($r('app.media.phone_menu_incognito')).width(24).height(24).fillColor(this.colors.subtle)
          } else {
            this.addressIcon(this.currentUrl)
          }
        }.width(this.iconWidth())
        Column() {
          if (this.currentTitle && this.currentTitle !== this.currentUrl) {
            Text(this.currentTitle).fontSize(16).lineHeight(24).maxLines(1).fontColor(this.colors.ink)
              .textOverflow({overflow:TextOverflow.Ellipsis})
          }
          Text(this.pageLabel()).fontSize(14).lineHeight(20).maxLines(1).fontColor(this.colors.accent)
            .textOverflow({overflow:TextOverflow.Ellipsis})
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).height('100%').accessibilityGroup(true).onClick(() => this.open(this.currentUrl))
      PhoneActionButton({source:$r('app.media.phone_share'), label:'分享链接',
        activate:() => this.share(this.currentTab, this.currentUrl)})
      PhoneActionButton({source:$r('app.media.phone_omnibox_copy'), label:'复制链接', activate:() => this.copyAddress()})
      PhoneActionButton({source:$r('app.media.phone_omnibox_edit'), label:'编辑网址', activate:() => this.change(this.currentUrl, true)})
    }.height(60).width('calc(100% - 16vp)').id('phoneOmniboxPage')
      .backgroundColor(this.colors.module).borderRadius(16)
  }

  @Builder
  frequentSites() {
    Scroll() {
      Row({space:omniboxTileGap(this.frame().width, this.largeScreen, this.landscape)}) {
        ForEach(this.sites, (site: FrequentSite) => {
          Column({space:8}) {
            PhoneSiteIcon({url:site.url, diameter:48, tile:true, tileBackground:this.colors.module,
              icons:this.icons, fetch:this.fetchIcon})
            Text(site.title || site.url.replace(/^https?:\/\//i, '').split('/')[0])
              .width('100%').textAlign(TextAlign.Center).fontSize(12).lineHeight(16).maxLines(1)
              .textOverflow({overflow:TextOverflow.Ellipsis}).fontColor(this.colors.ink)
          }.width(80).height(86).padding({top:8,left:4,right:4}).accessibilityGroup(true)
            .onClick(() => this.open(site.url))
        }, (site: FrequentSite) => JSON.stringify([site.url, site.title]))
      }.padding({left:20,right:20,top:5,bottom:12})
    }.id('phoneOmniboxSites').width('100%').scrollable(ScrollDirection.Horizontal)
      .align(Alignment.Start).scrollBar(BarState.Off)
  }

  @Builder
  clipboardRow() {
    Row() {
      Row() {
        Stack() {
          Image(this.clipboard?.link ? $r('app.media.phone_image_preview_globe') : $r('app.media.phone_search'))
            .width(24).height(24).fillColor(this.colors.subtle)
        }.width(this.iconWidth())
        Column({space:2}) {
          Text(this.clipboard?.link ? '您复制的链接' : '您复制的文字').fontSize(16).maxLines(1).fontColor(this.colors.ink)
            .textOverflow({overflow:TextOverflow.Ellipsis})
          if (this.clipboard?.text) {
            Text(this.clipboard?.text).fontSize(14).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
              .fontColor(this.clipboard?.link ? this.colors.accent : this.colors.subtle)
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).height(56).accessibilityGroup(true).onClick(() => this.useClipboard(false))
      PhoneActionButton({source:this.clipboard?.text ? $r('app.media.phone_omnibox_conceal') : $r('app.media.phone_omnibox_reveal'),
        label:this.clipboard?.text ? '隐藏剪贴板内容' : '显示剪贴板内容', activate:() => this.useClipboard(true)})
    }.width('calc(100% - 16vp)').height(60).id('phoneOmniboxClipboard')
      .margin({top:this.showingPage() ? 13 : 0}).backgroundColor(this.colors.module).borderRadius(16)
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
            this.addressIcon(item.url)
          }
        }.width(this.iconWidth())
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
        Scroll(this.results) {
          Column() {
            if (this.showingPage()) { this.pageActions() }
            if (this.clipboard) { this.clipboardRow() }
            if (this.showSites()) { this.frequentSites() }
            if (this.rows().length) {
              Column() {
                ForEach(this.rows(), (item: SearchSuggestion) => {
                  this.matchRow(item)
                }, (item: SearchSuggestion, index: number) => JSON.stringify([index,item]))
              }.width('calc(100% - 16vp)').backgroundColor(this.colors.module).borderRadius(16).clip(true)
                .margin({top:!this.showSites() && (this.showingPage() || this.clipboard) ? 13 : 0})
            }
          }.width('100%')
        }.width('100%').constraintSize({maxHeight:this.suggestionHeight()})
          .margin({top:this.tablet ? 8 : 4}).id('phoneOmniboxSuggestions').align(Alignment.Top)
          .scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
          .transition(TransitionEffect.translate({y:-12}).combine(TransitionEffect.OPACITY)
            .animation({curve:settingsPageSpring}))
      }.id('phoneOmniboxPanel').width(this.frame().width).height(this.tablet ? 'auto' : '100%')
        .padding({top:8,bottom:8})
        .position({x:this.frame().left,y:this.tablet ? -4 : 0})
        .borderRadius(this.tablet ? 24 : 0)
        .backgroundColor(this.colors.tile)
        .shadow({radius:this.tablet ? 18 : 0, offsetY:4, color:this.tablet ? '#33000000' : Color.Transparent})
    }.width('100%').height('100%')
  }
}
