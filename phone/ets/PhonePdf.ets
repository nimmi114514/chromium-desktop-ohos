import { PdfView, pdfService, pdfViewManager } from '@kit.PDFKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { StatusBarBackToTop } from 'web_engine/src/main/ets/components/StatusBarBackToTop';
import { showPhoneNotice } from 'web_engine/src/main/ets/utils/PhoneNotice';
import deviceInfo from '@ohos.deviceInfo';
import { PhonePdfScroll } from './PhonePdfScroll';
import { PhonePdfRange, PhonePdfSelection } from './PhonePdfRange';
import { PhoneNativeSelection, selectionAnchorHeight } from './PhoneNativeSelection';
import type { SiteDialogModel } from './PhoneSiteDialog';
import { selectionMenuPlacement } from './PhoneLayout';
import { fadeSurface, PhoneMotionFrame, toolbarSpring } from './PhoneMotion';
import { PhoneColors } from './PhoneThemeColors';

// Chromium supplies a random cache ID for the committed document. A URL,
// Content-Disposition filename or page title must never select a local file.
export function phonePdfPath(tempDir: string, id: string): string {
  if (!tempDir || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(id)) { return ''; }
  return tempDir + '/phone-pdf/' + id + '.pdf';
}

// Android PdfUtils.getPageNumberFromUrl reads the first "page" parameter
// in the fragment. Our tabs keep the original URL instead of a PDF wrapper.
export function phonePdfPageNumber(address: string): number {
  const hash = address.indexOf('#');
  if (hash < 0) { return 0; }
  for (const item of address.slice(hash + 1).split('&')) {
    if (item === 'page') { return 0; }
    if (!item.startsWith('page=')) { continue; }
    try {
      const value = decodeURIComponent(item.slice(5).replace(/\+/g, ' ')).trim();
      if (!/^\+?\d+$/.test(value)) { return 0; }
      const page = Number(value);
      return page > 0 && page <= 2147483647 ? page : 0;
    } catch (_) { return 0; }
  }
  return 0;
}

interface PdfHandle {
  x: number;
  top: number;
  bottom: number;
}

@Component
export struct PhonePdf {
  @Consume('phoneColors') colors: PhoneColors;
  @Prop source: string;
  @Prop @Watch('queuePageGaps') dark: boolean = false;
  @Prop @Watch('followPage') address: string = '';
  @Prop @Watch('visibilityChanged') backToTop: boolean = false;
  retry: () => void = () => {};
  onReady: (source: string) => void = () => {};
  private controller: pdfViewManager.PdfController = new pdfViewManager.PdfController();
  onAction: (source: string, command: string, text: string) => void = () => {};
  private scroll?: PhonePdfScroll;
  private mounted: boolean = false;
  private busy: boolean = false;
  private opened: boolean = false;
  @State phase: string = 'loading';
  @State password: string = '';
  @State wrongPassword: boolean = false;
  @State private pageCount: number = 0;
  @State private pageIndex: number = 0;
  @State private indicatorVisible: boolean = false;
  @State private scrollFraction: number = 0;
  private hideIndicator: number = -1;
  private canCopy?: boolean;
  private touchX: number = 0;
  private touchY: number = 0;
  private viewWidth: number = 0;
  @State private viewHeight: number = 0;
  @State private copyX: number = 0;
  @State private copyY: number = 0;
  @State private selection: string = '';
  @State private startHandle: PdfHandle | undefined = undefined;
  @State private endHandle: PdfHandle | undefined = undefined;
  @State private dragging: boolean = false;
  @State private menuRevision: number = 0;
  private expanded: boolean = false;
  private range?: PhonePdfRange;
  private candidate?: PhonePdfRange;
  private resolving: boolean = false;
  private held: boolean = false;
  private extending: boolean = false;
  private tapPending: boolean = false;
  @State private margins: pdfViewManager.ViewRect[] = [];
  @State private pageGaps: pdfViewManager.ViewRect[] = [];
  private gapTimer: number = -1;
  @State private dragLines: pdfViewManager.ViewRect[] = [];
  private selectionPages: pdfViewManager.PageRects[] = [];
  @State private menuHidden: boolean = false;
  private settleTimer: number = -1;
  private pressTimer: number = -1;
  private pressRevision: number = 0;
  private path: string = '';
  private origin?: PdfHandle;
  @State private selectionVisible: boolean = false;
  private zoomRevision: number = 0;

  aboutToAppear(): void {
    this.mounted = true;
    if (this.source === 'error') { this.phase = 'error'; }
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.cancelPress();
    this.password = '';
    this.clearSelection();
    clearTimeout(this.hideIndicator);
    // A document being parsed must be released after its promise settles.
    if (!this.busy) { this.release(); }
  }

  private release(): void {
    clearTimeout(this.gapTimer);
    this.stopMotion();
    this.scroll?.cancel(true);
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
      this.scroll = new PhonePdfScroll(this.controller, this.getUIContext());
      this.listenForScroll();
      const result = await this.controller.loadDocument(path, password);
      if (!this.mounted) { return; }
      if (result === pdfService.ParseResult.PARSE_SUCCESS) {
        this.phase = 'ready';
        if (password) { this.canCopy = false; }
        this.setupReader(path);
        this.onReady?.(this.source);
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

  private setupReader(path: string): void {
    // A failed optional viewer action must not turn a parsed PDF into an error.
    try {
      this.controller.registerTextSelectedListener((value: pdfViewManager.TextSelectedParam) => {
        this.selectText(value.text, path);
      });
    } catch (_) {}
    try {
      this.pageCount = this.controller.getPageCount();
      this.controller.registerPageChangedListener((index: number) => {
        if (!this.mounted || !Number.isInteger(index) || index < 0 || index >= this.pageCount) { return; }
        this.selectionMoved();
        this.pageIndex = index;
        this.showPageNumber();
      });
    } catch (_) {}
    this.path = path;
    this.followPage();
    this.queuePageGaps();
    this.showPageNumber();
  }

  private listenForScroll(): void {
    try {
      this.controller.registerScrollListener((scroll: pdfViewManager.ScrollParam) => {
        if (!this.mounted || !Number.isFinite(scroll.offsetY)) { return; }
        const old = this.scroll?.metrics;
        this.scroll?.update(scroll);
        if (!old || old.pdfWidth !== scroll.pdfWidth || old.pdfHeight !== scroll.pdfHeight ||
          old.viewWidth !== scroll.viewWidth || old.viewHeight !== scroll.viewHeight) {
          this.updateMargins(this.scroll?.metrics);
        }
        if (old && old.offsetY === scroll.offsetY && old.offsetX === scroll.offsetX &&
          old.pdfWidth === scroll.pdfWidth && old.pdfHeight === scroll.pdfHeight &&
          old.viewWidth === scroll.viewWidth && old.viewHeight === scroll.viewHeight) { return; }
        this.queuePageGaps();
        this.selectionMoved();
        if (this.pageCount < 2 || old?.offsetY === scroll.offsetY) { return; }
        this.scrollFraction = Math.max(0, Math.min(1, scroll.offsetY));
        this.showPageNumber();
      });
    } catch (_) {}
  }

  // PdfView paints an opaque gray surface inside its own viewport. Only
  // cover the unused space outside the document, excluding the scrollbar.
  private updateMargins(s?: pdfViewManager.ScrollParam): void {
    if (!s || (s.pdfWidth >= s.viewWidth && s.pdfHeight >= s.viewHeight)) {
      if (this.margins.length) { this.margins = []; }
      return;
    }
    const ui = this.getUIContext();
    const width = ui.px2vp(s.viewWidth);
    const height = ui.px2vp(s.viewHeight);
    const x = ui.px2vp(Math.max(0, Math.floor((s.viewWidth - s.pdfWidth) / 2)));
    const y = ui.px2vp(Math.max(0, Math.floor((s.viewHeight - s.pdfHeight) / 2)));
    const margins: pdfViewManager.ViewRect[] = [];
    if (x > 0) {
      margins.push({left: 0, top: 0, right: x, bottom: height},
        {left: width - x, top: 0, right: width, bottom: height});
    }
    if (y > 0) {
      margins.push({left: x, top: 0, right: width - x, bottom: y},
        {left: x, top: height - y, right: width - x, bottom: height});
    }
    this.margins = margins;
  }

  private queuePageGaps(): void {
    // PdfView's scroll notifications can precede the surface by a few frames.
    // Never leave a screen-space divider over moving text.
    clearTimeout(this.gapTimer);
    if (this.pageGaps.length) { this.pageGaps = []; }
    if (!this.dark || this.pageCount < 2 || !this.mounted || deviceInfo.sdkApiVersion < 26) { return; }
    this.gapTimer = setTimeout(() => {
      this.gapTimer = -1;
      const s = this.scroll?.metrics;
      if (!this.mounted || this.phase !== 'ready' || !this.dark || !s) { return; }
      try { this.pageGaps = this.visiblePageGaps(s); } catch (_) {}
    }, 80);
  }

  private visiblePageGaps(s: pdfViewManager.ScrollParam): pdfViewManager.ViewRect[] {
    const ui = this.getUIContext();
    const gaps: pdfViewManager.ViewRect[] = [];
    // The default continuous PdfView spacing is 10 px at zoom 1.
    const spacing = 10 * this.controller.getPageZoom();
    const at = (y: number): number => this.controller.getPageIndexFromViewPoint({x: s.viewWidth / 2, y});
    const first = at(Math.max(0, (s.viewHeight - s.pdfHeight) / 2) + 1);
    const start = Math.max(0, (first < 0 ? this.pageIndex : first) - 1);
    const origin = new pdfService.PdfPoint();
    origin.x = 0;
    origin.y = 0;
    // Map each lower edge separately. Documents may mix page sizes and
    // rotations. Check its neighbours before covering any pixels.
    for (let i = start; i < Math.min(this.pageCount - 1, start + 32); ++i) {
      const edge = this.controller.pdfPointToViewPoint(i, origin).y;
      if (edge >= s.viewHeight) { break; }
      const top = Math.max(0, Math.round(edge));
      const bottom = Math.min(s.viewHeight, Math.round(edge + spacing));
      if (!(bottom > top) || (top > 0 && at(top - 1) !== i) ||
        (bottom < s.viewHeight - 1 && at(bottom + 1) !== i + 1)) { continue; }
      gaps.push({left: 0, right: ui.px2vp(s.viewWidth), top: ui.px2vp(top), bottom: ui.px2vp(bottom)});
    }
    return gaps;
  }

  private followPage(): void {
    if (!this.mounted || this.phase !== 'ready' || !this.pageCount) { return; }
    const page = phonePdfPageNumber(this.address);
    if (!page) { return; }
    this.stopMotion();
    this.clearSelection();
    try { this.controller.goToPage(Math.min(page, this.pageCount) - 1); } catch (_) {}
  }

  // AndroidX FastScroller shows the page indicator alongside its thumb and
  // starts fading it out 1300 ms after the last scroll.
  private showPageNumber(): void {
    if (this.pageCount < 2) { return; }
    this.indicatorVisible = true;
    clearTimeout(this.hideIndicator);
    this.hideIndicator = setTimeout(() => { this.indicatorVisible = false; }, 1300);
  }

  private visibilityChanged(): void {
    if (!this.backToTop) { this.stopMotion(); this.clearSelection(); }
  }

  private stopMotion(): void {
    this.cancelPress();
    this.zoomRevision++;
    this.scroll?.cancel();
  }

  // AndroidX PdfView.zoomTo keeps the point under the second tap stationary.
  private doubleTap(x: number, y: number): void {
    if (!this.mounted || this.phase !== 'ready') { return; }
    this.stopMotion();
    this.selectionMoved();
    const s = this.scroll?.metrics;
    const ui = this.getUIContext();
    const revision = this.zoomRevision;
    try {
      const current = this.controller.getPageZoom();
      if (!s || !(current > 0)) {
        this.controller.setPageFit(pdfService.PageFit.FIT_WIDTH);
        return;
      }
      // PDFKit takes the scrollbar gutter out of the viewport after load.
      // The initial zoom returned by loadDocument still includes that gutter.
      const fit = current * s.viewWidth / s.pdfWidth;
      const target = Math.max(this.controller.getMinZoom(), Math.min(this.controller.getMaxZoom(),
        Math.abs(current - fit) < 0.01 ? fit * 2 : fit));
      const px = ui.vp2px(x);
      const py = ui.vp2px(y);
      const started = Date.now();
      const frame = new PhoneMotionFrame(() => {
        if (revision !== this.zoomRevision || !this.mounted) { return; }
        const t = Math.min(1, (Date.now() - started) / 200);
        const value = current + (target - current) * toolbarSpring.interpolate(t);
        const scale = value / current;
        const x = this.zoomOffset(s.offsetX, s.pdfWidth, s.viewWidth, scale, px);
        const y = this.zoomOffset(s.offsetY, s.pdfHeight, s.viewHeight, scale, py);
        try {
          this.controller.setPageZoom(value);
          this.controller.setViewOffset(x, y, t === 1);
        } catch (_) { return; }
        if (t < 1) { ui.postFrameCallback(frame); }
      });
      ui.postFrameCallback(frame);
    } catch (_) {}
  }

  private zoomOffset(offset: number, size: number, viewport: number, scale: number, pivot: number): number {
    const extent = size * scale - viewport;
    if (extent <= 0.5) { return 0; }
    const start = size > viewport ? offset * (size - viewport) : (size - viewport) / 2;
    return Math.max(0, Math.min(1, ((start + pivot) * scale - pivot) / extent));
  }

  private clearSelection(): void {
    clearTimeout(this.settleTimer);
    this.settleTimer = -1;
    this.extending = false;
    this.menuHidden = false;
    if (!this.selection) { return; }
    this.menuRevision++;
    this.selection = '';
    this.expanded = false;
    this.dragLines = [];
    this.dragging = false;
    this.origin = undefined;
    this.range = undefined;
    if (this.selectionPages.length) {
      try { this.controller.setHighlightRects([]); } catch (_) {
        try { this.controller.clearSearch(); } catch (_) {}
      }
      this.selectionPages = [];
    }
    this.startHandle = undefined;
    this.endHandle = undefined;
    this.selectionVisible = false;
  }

  // Keep the selection in page coordinates, just like AndroidX PdfView.
  // Only the visible lines and the action menu depend on the viewport.
  private selectionMoved(): void {
    if (!this.selection) { return; }
    if (!this.range) { this.clearSelection(); return; }
    if (this.dragging) { this.finishDrag(); }
    this.tapPending = false;
    if (!this.menuHidden) {
      this.menuHidden = true;
      this.menuRevision++;
    }
    // The scroll callback can precede the actual rendered page by several
    // frames. No page geometry is projected into ArkUI while it is moving.
    clearTimeout(this.settleTimer);
    this.settleTimer = setTimeout(() => {
      this.settleTimer = -1;
      if (!this.mounted || !this.range) { return; }
      this.positionHandles();
      this.menuHidden = false;
    }, 110);
  }

  private applySelection(value: PhonePdfSelection): void {
    // Updating PDFKit's page highlights clears the old tint before the next
    // paint. Keep the moving range in the same ArkUI frame as the handles.
    this.selection = value.text;
    this.selectionPages = value.rects;
    this.positionHandles();
  }

  private positionHandles(): void {
    const ui = this.getUIContext();
    const lines: pdfViewManager.ViewRect[] = [];
    let start: PdfHandle | undefined = undefined;
    let end: PdfHandle | undefined = undefined;
    const pages = this.selectionPages;
    for (const page of pages) {
      for (const rect of page.rectArray) {
        let v: pdfViewManager.ViewRect;
        try { v = this.controller.pdfRectToViewRect(page.pageIndex, rect); }
        catch (_) { continue; }
        const top = ui.px2vp(Math.min(v.top, v.bottom));
        const bottom = ui.px2vp(Math.max(v.top, v.bottom));
        const left = ui.px2vp(Math.min(v.left, v.right));
        const right = ui.px2vp(Math.max(v.left, v.right));
        if (!(bottom > top && right > left && bottom > 0 && top < this.viewHeight &&
          right > 0 && left < this.viewWidth)) { continue; }
        lines.push({left, top, right, bottom});
        // Never move an offscreen endpoint to the next visible line.
        if (page === pages[0] && rect === page.rectArray[0] && left >= 0 && top >= 0) {
          start = {x: left, top, bottom};
        }
        if (page === pages[pages.length - 1] && rect === page.rectArray[page.rectArray.length - 1] &&
          right <= this.viewWidth && bottom <= this.viewHeight) {
          end = {x: right, top, bottom};
        }
      }
    }
    if (this.dragging) { this.dragLines = lines; }
    this.selectionVisible = lines.length > 0;
    this.startHandle = start;
    this.endHandle = end;
    if (!lines.length) { return; }
    const first = lines[0];
    const last = lines[lines.length - 1];
    this.copyX = Math.max(4, Math.min((first.left + last.right) / 2 - 40, this.viewWidth - 84));
    this.copyY = selectionMenuPlacement(first.top - 14, last.bottom + 14, 0, this.viewHeight, 48).center - 22;
  }

  private allowSelection(path: string): boolean {
    // PDFKit exposes encryption but not the individual copy permission.
    // Keep protected selections inside PdfView. Do not extract page text.
    if (this.canCopy === undefined) {
      try { this.canCopy = new pdfService.PdfDocument().isEncrypted(path) === false; }
      catch (_) { this.canCopy = false; }
    }
    return this.canCopy === true;
  }

  private cancelPress(): void {
    this.pressRevision++;
    if (this.pressTimer >= 0) { clearTimeout(this.pressTimer); this.pressTimer = -1; }
    this.candidate = undefined;
    this.resolving = false;
    this.held = false;
  }

  // A tap dismisses the selection on release. A drag only pans the page,
  // unless it continues the very same touch that started the selection.
  private documentTouch(event: TouchEvent): void {
    const touch = event.touches[0];
    const single = event.touches.length === 1;
    if (event.type === TouchType.Down) {
      this.zoomRevision++;
      this.tapPending = single && !!this.selection;
    }
    if (this.extending) {
      if (event.type === TouchType.Move && single) {
        if (Math.hypot(touch.x - this.touchX, touch.y - this.touchY) >= 2) {
          const ui = this.getUIContext();
          this.adjust({x: ui.vp2px(touch.x), y: ui.vp2px(touch.y)});
        }
        return;
      }
      this.finishDrag();
      this.tapPending = false;
    }
    if (event.type === TouchType.Move && single &&
      Math.hypot(touch.x - this.touchX, touch.y - this.touchY) >= 8) { this.tapPending = false; }
    if (event.type === TouchType.Cancel || event.touches.length > 1) { this.tapPending = false; }
    if (event.type === TouchType.Up && this.tapPending) { this.clearSelection(); this.tapPending = false; }
    this.scroll?.touch(event, false);
    this.trackPress(event);
  }

  // Resolve glyphs off the UI thread. Slow reads may outlive the long-press
  // recognizer deadline, so the pending read and its result own one gesture.
  private trackPress(event: TouchEvent): void {
    const touch = event.touches[0];
    if (event.type === TouchType.Move && event.touches.length === 1 &&
      Math.hypot(touch.x - this.touchX, touch.y - this.touchY) < 8) { return; }
    this.cancelPress();
    if (event.type !== TouchType.Down || !touch || event.touches.length !== 1 || !this.path) { return; }
    this.touchX = touch.x;
    this.touchY = touch.y;
    if (deviceInfo.sdkApiVersion < 26 || this.canCopy === false) { return; }
    const revision = this.pressRevision;
    this.pressTimer = setTimeout(() => {
      this.pressTimer = -1;
      if (!this.mounted || revision !== this.pressRevision || !this.allowSelection(this.path)) { return; }
      try {
        const ui = this.getUIContext();
        const point: pdfViewManager.Point = {x: ui.vp2px(this.touchX), y: ui.vp2px(this.touchY)};
        const page = this.controller.getPageIndexFromViewPoint(point);
        if (page < 0) { return; }
        const hit = this.controller.viewPointToPDFPoint(page, point);
        const edge = this.controller.viewPointToPDFPoint(page, {x: point.x + ui.vp2px(4), y: point.y});
        this.resolving = true;
        PhonePdfRange.hit(this.path, page, hit, Math.hypot(edge.x - hit.x, edge.y - hit.y)).then(
          (range?: PhonePdfRange) => {
            if (!this.mounted || revision !== this.pressRevision) { return; }
            this.resolving = false;
            this.candidate = range;
            if (range && this.held) { this.startSelection(); }
          });
      } catch (_) {}
    }, 110);
  }

  // PDFKit can commit its own one-character selection at 250 ms. Resolve
  // gesture ownership before that, but wait for a full 400 ms hold to select.
  private holdSelection(): void {
    if (!this.candidate && !this.resolving) { return; }
    const revision = this.pressRevision;
    this.pressTimer = setTimeout(() => {
      this.pressTimer = -1;
      if (this.pressRevision !== revision) { return; }
      this.held = true;
      if (this.candidate) { this.startSelection(); }
    }, 190);
  }

  private startSelection(): void {
    const range = this.candidate;
    if (!range || !this.mounted || !this.canCopy) { return; }
    this.stopMotion();
    this.clearSelection();
    this.tapPending = false;
    this.extending = true;
    this.dragging = true;
    this.range = range;
    this.applySelection(range.word() || range.selection());
  }

  // If PDFKit wins the gesture (including older devices), it paints the
  // selection itself. Do not draw a second, independently movable range.
  private selectText(text: string, path: string): void {
    if (!this.mounted || this.phase !== 'ready' || this.dragging) { return; }
    if (this.range && !text) { return; }
    this.clearSelection();
    if (!text || !this.allowSelection(path)) { return; }
    this.tapPending = false;
    this.copyX = Math.max(4, Math.min(this.touchX - 40, this.viewWidth - 84));
    this.copyY = Math.max(4, Math.min(this.touchY >= 80 ? this.touchY - 76 : this.touchY + 32,
      this.viewHeight - 48));
    this.stopMotion();
    this.selection = text;
  }

  private adjust(point: pdfViewManager.Point, first?: boolean): void {
    if (!this.range || !this.selection) { return; }
    try {
      const page = this.controller.getPageIndexFromViewPoint(point);
      if (page < 0) { return; }
      const hit = this.controller.viewPointToPDFPoint(page, point);
      const next = first === undefined ? this.range.extend(page, hit) : this.range.move(first, page, hit);
      if (next) { this.applySelection(next); }
    } catch (_) {}
  }

  private beginHandleDrag(first: boolean, event: GestureEvent): void {
    const origin = first ? this.startHandle : this.endHandle;
    if (!origin || !this.range || this.dragging) { return; }
    try { this.controller.setHighlightRects([]); } catch (_) { return; }
    this.origin = origin;
    this.dragging = true;
    this.menuRevision++;
    this.positionHandles();
    this.dragHandle(first, event);
  }

  private dragHandle(first: boolean, event: GestureEvent): void {
    if (!this.origin) { return; }
    const ui = this.getUIContext();
    this.adjust({x: ui.vp2px(this.origin.x + event.offsetX),
      y: ui.vp2px((this.origin.top + this.origin.bottom) / 2 + event.offsetY)}, first);
  }

  private finishDrag(): void {
    if (!this.dragging) { return; }
    this.extending = false;
    this.origin = undefined;
    this.expanded = false;
    // Commit once in page coordinates so scrolling never waits for ArkUI.
    // PDFKit uses premultiplied color, unlike the drag preview below.
    try { this.controller.setHighlightRects(this.selectionPages, 0x94001980); }
    catch (_) { this.clearSelection(); return; }
    this.dragLines = [];
    this.dragging = false;
  }

  private menuModel(): SiteDialogModel {
    return {id: this.menuRevision, tab: -1, kind: 'textSelection', title: '', positive: '',
      selectedText: this.selection, actions: [{key: 'copy', operation: 'copy', label: '复制'}]};
  }

  private menuAction(revision: number, command: string): void {
    if (!this.mounted || !this.canCopy || !this.selection || revision !== this.menuRevision) { return; }
    if (command === 'more') { this.expanded = true; this.menuRevision++; return; }
    if (command === 'copy') { this.copySelection(); return; }
    const text = this.selection;
    this.clearSelection();
    this.onAction(this.source, command, text);
  }

  private async copySelection(): Promise<void> {
    if (!this.mounted || !this.canCopy || !this.selection) { return; }
    const text = this.selection;
    this.clearSelection();
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      const property = data.getProperty();
      property.shareOption = pasteboard.ShareOption.LOCALDEVICE;
      data.setProperty(property);
      await pasteboard.getSystemPasteboard().setData(data);
    } catch (_) {
      if (this.mounted) { showPhoneNotice(this.getUIContext().getHostContext(), '未能复制文字'); }
    }
  }

  private returnToTop(): void {
    if (this.backToTop && this.mounted && this.opened && this.phase === 'ready') {
      this.stopMotion();
      this.clearSelection();
      this.controller.goToPage(0);
    }
  }

  private edge(first: boolean): PdfHandle {
    return (first ? this.startHandle : this.endHandle) || {x: 0, top: 0, bottom: 0};
  }

  private handleHeight(first: boolean): number {
    const edge = this.edge(first);
    return edge.bottom - edge.top;
  }

  @Builder
  rectangles(preview: boolean) {
    ForEach(preview ? this.dragLines : this.margins.concat(this.pageGaps), (line: pdfViewManager.ViewRect) => {
      Column().position({x: line.left, y: line.top})
        .width(line.right - line.left).height(line.bottom - line.top)
        .backgroundColor(preview ? '#77445FE8' : this.colors.page).hitTestBehavior(HitTestMode.None)
    }, (line: pdfViewManager.ViewRect) => [line.left, line.top, line.right, line.bottom].join(','))
  }

  @Builder
  handle(first: boolean) {
    Stack() {
      Column().width(2).height(this.handleHeight(first) + 1).backgroundColor('#3267D6')
        .position({x: 19, y: first ? 20 : 19})
      Circle().width(13).height(13).fill('#3267D6').stroke(Color.White).strokeWidth(1)
        .position({x: 13.5, y: first ? 8 : this.handleHeight(first) + 19})
    }.width(40).height(this.handleHeight(first) + 40)
      .position({x: this.edge(first).x - 20, y: this.edge(first).top - 20})
      .id(first ? 'phonePdfStartHandle' : 'phonePdfEndHandle')
      .responseRegion({x: 0, y: first ? -8 : this.handleHeight(first) + 12, width: 40, height: 36})
      .gesture(PanGesture({distance: 1}).onActionStart((event: GestureEvent) => {
        this.beginHandleDrag(first, event);
      }).onActionUpdate((event: GestureEvent) => this.dragHandle(first, event))
        .onActionEnd(() => this.finishDrag()).onActionCancel(() => this.finishDrag()))
  }

  build() {
    Stack() {
      if (this.source !== 'loading' && this.source !== 'error') {
        PdfView({controller:this.controller, pageLayout:pdfService.PageLayout.LAYOUT_SINGLE,
          isContinuous:true, showScroll:true, pageFit:pdfService.PageFit.FIT_WIDTH})
          .width('100%').height('100%').onAppear(() => this.load())
          .onAreaChange((_old: Area, area: Area) => {
            if (this.viewWidth && this.viewWidth !== Number(area.width)) {
              this.stopMotion();
            }
            this.viewWidth = Number(area.width);
            this.viewHeight = Number(area.height);
            this.selectionMoved();
          })
          .onTouch((event: TouchEvent) => this.documentTouch(event))
          // Consume PDFKit's parallel pan recognizer only for drags we own.
          // Otherwise its release animation continues after the last touch.
          .onGestureJudgeBegin((info: GestureInfo) => {
            if (info.type === GestureControl.GestureType.LONG_PRESS_GESTURE && !this.candidate && !this.resolving) {
              return GestureJudgeResult.REJECT;
            }
            if (info.type === GestureControl.GestureType.PAN_GESTURE && !this.scroll?.tracking) {
              return GestureJudgeResult.REJECT;
            }
            return GestureJudgeResult.CONTINUE;
          })
          .priorityGesture(GestureGroup(GestureMode.Exclusive,
            LongPressGesture({duration: 210, repeat: false}).onAction(() => this.holdSelection()),
            PanGesture({fingers: 1, direction: PanDirection.Vertical, distance: 8})
              .onActionCancel(() => this.scroll?.cancel())))
          .parallelGesture(TapGesture({count: 2}).onAction((event: GestureEvent) => {
            const finger = event.fingerList[0];
            if (finger) { this.doubleTap(finger.localX, finger.localY); }
          }))
      }
      if (this.phase === 'ready' && this.dark) {
        this.rectangles(false)
      }
      if (this.phase === 'ready' && this.selection) {
        if (this.dragging) {
          this.rectangles(true)
        }
        if (!this.menuHidden) {
          if (this.startHandle) { this.handle(true) }
          if (this.endHandle) { this.handle(false) }
        }
        if (!this.dragging && !this.menuHidden && (!this.range || this.selectionVisible)) {
          if (deviceInfo.sdkApiVersion >= 23) {
            ForEach([this.menuRevision], (revision: number) => {
              PhoneNativeSelection({model: this.menuModel(), expanded: this.expanded,
                expand: () => this.menuAction(revision, 'more'),
                answer: (key: string) => this.menuAction(revision, key),
                share: () => this.menuAction(revision, 'share'),
                search: () => this.menuAction(revision, 'search')})
                .width(24).position({x: this.copyX + 28, y: this.copyY + 22 - selectionAnchorHeight / 2})
            }, (revision: number) => revision.toString())
          } else {
            Button('复制').width(80).height(44).fontColor(this.colors.ink).fontSize(16)
              .backgroundColor(this.colors.menu).shadow(ShadowStyle.OUTER_DEFAULT_SM)
              .position({ x: this.copyX, y: this.copyY }).id('phonePdfCopy')
              .onClick(() => this.copySelection())
          }
        }
      } else if (this.phase === 'ready' && this.indicatorVisible) {
        Text((this.pageIndex + 1) + ' / ' + this.pageCount)
          .fontSize(14).fontColor(this.colors.ink).height(32).padding({ left: 12, right: 12 })
          .backgroundColor(this.colors.card).borderRadius(16)
          .position({ right: 16, top: 8 + Math.max(0, this.viewHeight - 48) * this.scrollFraction })
          .hitTestBehavior(HitTestMode.None).id('phonePdfPageNumber').transition(fadeSurface())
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
