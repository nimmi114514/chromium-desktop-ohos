import type { PhoneMenuAction, SiteDialogModel } from './PhoneSiteDialog';

export const selectionAnchorLineHeight = 20;
export const selectionAnchorHeight = 1;

// The document supplies its own selection handles. A native selectable Text supplies
// the system menu with the actual selected string, including system text services.
@Component
export struct PhoneNativeSelection {
  model: SiteDialogModel = { id: 0, tab: -1, kind: 'textSelection', title: '', positive: '' };
  answer: (key: string) => void = () => {};
  share: (text: string) => void = () => {};
  search: (text: string) => void = () => {};
  expanded: boolean = false;
  copyWithText: boolean = false;
  expand?: () => void;
  onReset?: () => void;
  private resetTimer: number = -1;
  private controller: TextController = new TextController();
  private opened: boolean = false;

  aboutToDisappear(): void {
    this.opened = false;
    clearTimeout(this.resetTimer);
  }

  // ArkUI can consume Back before the page sees it. A touch outside also
  // resets the anchor, but Chromium withdraws that menu on touch-down.
  private selectionChanged(start: number, end: number): void {
    clearTimeout(this.resetTimer);
    if (!this.onReset || !this.opened || start !== -1 || end !== -1) { return; }
    this.resetTimer = setTimeout(() => {
      if (this.opened) { this.onReset?.(); }
    }, 60);
  }

  private suppliedItems(): PhoneMenuAction[] { return this.model.actions || []; }
  private custom(id: string): TextMenuItemId { return TextMenuItemId.of('chromium.' + id); }
  private itemId(op: string): TextMenuItemId {
    if (op === 'copy') { return TextMenuItemId.COPY; }
    if (op === 'cut') { return TextMenuItemId.CUT; }
    if (op === 'paste') { return TextMenuItemId.PASTE; }
    if (op === 'all') { return TextMenuItemId.SELECT_ALL; }
    return this.custom(op);
  }

  private operationOf(id: TextMenuItemId): string {
    if (id.equals(TextMenuItemId.COPY)) { return 'copy'; }
    if (id.equals(TextMenuItemId.CUT)) { return 'cut'; }
    if (id.equals(TextMenuItemId.PASTE)) { return 'paste'; }
    if (id.equals(TextMenuItemId.SELECT_ALL)) { return 'all'; }
    return '';
  }

  // Follow the system Text menu's own order: standard editing commands first
  // (copy, paste, cut, select all), then Chromium-only commands, then the
  // system services in the order ArkUI supplied them. Return one flat list so
  // ArkUI fits the toolbar and folds the overflow into its own "more" menu.
  private nativeItems(system: TextMenuItem[]): TextMenuItem[] {
    const supplied = this.suppliedItems();
    const result: TextMenuItem[] = [];
    if (this.expand) {
      // PhonePdf still uses its explicit two-step (more) menu.
      const add = (id: TextMenuItemId, label: string): void => {
        result.push(system.find(item => item.id.equals(id)) || {id, content: label});
      };
      if (this.expanded) {
        if (supplied.some(a => a.operation === 'copy')) { add(TextMenuItemId.COPY, '复制'); }
        add(TextMenuItemId.SHARE, '分享');
        add(TextMenuItemId.SEARCH, '搜索');
      } else {
        for (const action of supplied) { add(this.itemId(action.operation || 'select'), action.label); }
        if (this.model.hasLoginForm) {
          add(this.custom('vault'), '自动填充');
        }
      }
      if (this.model.selectedText) {
        for (const item of system) {
          if ([TextMenuItemId.COPY, TextMenuItemId.CUT, TextMenuItemId.PASTE, TextMenuItemId.SELECT_ALL,
               TextMenuItemId.SHARE, TextMenuItemId.SEARCH].some(id => id.equals(item.id))) { continue; }
          const showOnFirstRow = item.id.equals(TextMenuItemId.TRANSLATE);
          if (this.expanded ? !showOnFirstRow : showOnFirstRow) { result.push(item); }
        }
        if (!this.expanded) { add(this.custom('more'), '更多'); }
      }
      return result;
    }
    const itemFor = (op: string, label: string): TextMenuItem => {
      const id = this.itemId(op);
      return system.find(item => item.id.equals(id)) || {id, content: label};
    };
    const actionFor = (op: string): PhoneMenuAction | undefined =>
      supplied.find(action => (action.operation || 'select') === op);
    for (const op of ['copy', 'paste', 'cut', 'all']) {
      const action = actionFor(op);
      if (action) { result.push(itemFor(op, action.label)); }
    }
    for (const action of supplied) {
      const op = action.operation || 'select';
      if (op === 'copy' || op === 'paste' || op === 'cut' || op === 'all') { continue; }
      result.push(itemFor(op, action.label));
    }
    if (this.model.hasLoginForm) {
      result.push({id: this.custom('vault'), content: '自动填充'});
    }
    if (this.model.selectedText) {
      for (const item of system) {
        if (this.operationOf(item.id)) { continue; }
        result.push(item);
      }
    }
    return result;
  }

  // ArkUI requires a nonempty range to open a Text selection menu. For a
  // collapsed web caret only Chromium's editing commands are exposed.
  private anchorText(): string { return this.model.selectedText || '\u00a0'; }

  build() {
    // ArkUI paints the handle cores on a separate overlay. Expose the middle
    // of the first line as the menu anchor, with both handle ends clipped.
    Scroll() {
      Text(this.anchorText(), { controller: this.controller })
        .width('100%').fontSize(14).lineHeight(selectionAnchorLineHeight).clip(true)
        .opacity(0).fontColor(Color.Transparent).caretColor(Color.Transparent)
        .selectedBackgroundColor(Color.Transparent).copyOption(CopyOptions.LocalDevice)
        .onTextSelectionChange((start: number, end: number) => this.selectionChanged(start, end))
        .editMenuOptions({
          onCreateMenu: (items: TextMenuItem[]) => this.nativeItems(items),
          onMenuItemClick: (item: TextMenuItem, range: TextRange) => {
            clearTimeout(this.resetTimer);
            if (item.id.equals(this.custom('vault'))) { this.answer('vault'); return true; }
            if (item.id.equals(this.custom('more'))) { if (this.expand) { this.expand(); } return true; }
            if (item.id.equals(TextMenuItemId.SHARE) || item.id.equals(TextMenuItemId.SEARCH)) {
              const selection = this.model.selectedText || '';
              const text = range.start !== undefined && range.end !== undefined && range.start >= 0 && range.end > range.start ?
                selection.slice(range.start, range.end) : selection;
              if (item.id.equals(TextMenuItemId.SEARCH)) { this.search(text); } else { this.share(text); }
              return true;
            }
            const action = this.suppliedItems().find(a => item.id.equals(this.itemId(a.operation || 'select')));
            if (action) {
              if (this.copyWithText && item.id.equals(TextMenuItemId.COPY)) {
                setTimeout(() => this.answer(action.key), 0);
                return false;
              }
              this.answer(action.key);
              return true;
            }
            return false;
          }
        })
        .onAreaChange((_old: Area, area: Area) => {
          if (this.opened || !Number(area.width)) { return; }
          this.opened = true;
          this.controller.setTextSelection(0, this.anchorText().length, {menuPolicy: MenuPolicy.SHOW});
        })
    }.width('100%').height(selectionAnchorHeight).clip(true)
      .scrollable(ScrollDirection.Vertical).initialOffset({yOffset: selectionAnchorLineHeight / 2})
      .scrollBar(BarState.Off).enableScrollInteraction(false).backToTop(false)
      .focusable(false).hitTestBehavior(HitTestMode.BLOCK_DESCENDANTS).accessibilityLevel('no-hide-descendants')
  }
}
