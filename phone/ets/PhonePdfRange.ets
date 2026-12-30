import { taskpool } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import { pdfService, pdfViewManager } from '@kit.PDFKit';

export interface PhonePdfSelection {
  text: string;
  rects: pdfViewManager.PageRects[];
}

interface Glyph {
  page: number;
  text: string;
  left: number;
  right: number;
  bottom: number;
  top: number;
}

// PdfView has selection callbacks but no API for setting the two endpoints.
// Read only the touched page and its neighbours, never on a drag frame.
// Nothing owned by PDFKit crosses the worker boundary.
@Concurrent
function readPdfGlyphs(path: string, anchor: number): Glyph[] {
  const size = fileIo.statSync(path).size;
  if (size <= 0 || size > 32 * 1024 * 1024) { return []; }
  const doc = new pdfService.PdfDocument();
  if (doc.isEncrypted(path) !== false) { return []; }
  const glyphs: Glyph[] = [];
  try {
    if (doc.loadDocument(path) !== pdfService.ParseResult.PARSE_SUCCESS) { return []; }
    const count = doc.getPageCount();
    if (anchor >= count) { return []; }
    for (let p = Math.max(0, anchor - 1); p <= Math.min(anchor + 1, count - 1); ++p) {
      const page = doc.getPage(p);
      try {
        const width = page.getWidth();
        const height = page.getHeight();
        // PDFKit returns graphic objects in reading order.
        const objects = page.getGraphicsObjects();
        if (objects.length > 4096) { return []; }
        let chars = 0;
        for (const object of objects) {
          if (object.type !== pdfService.GraphicsObjectType.OBJECT_TEXT ||
              !(object.fillOpacity > 0 || object.strokeOpacity > 0)) { continue; }
          const run = object as pdfService.TextObject;
          const boxes = run.charRects;
          const codes = run.charUnicodes;
          if (boxes.length !== codes.length) { continue; }
          chars += boxes.length;
          if (chars > 8192) { return []; }
          const clip = run.clipRect;
          for (let i = 0; i < boxes.length; ++i) {
            const code = codes[i];
            if (!Number.isInteger(code) || code < 32 || code > 0x10ffff ||
                (code >= 0xd800 && code <= 0xdfff)) { continue; }
            const text = String.fromCodePoint(code);
            if (/[\u007f-\u009f\u00ad\u061c\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff\ufffd]/.test(text)) {
              continue;
            }
            const rect = boxes[i];
            const left = Math.max(0, rect.left);
            const right = Math.min(width, rect.right);
            const bottom = Math.max(0, Math.min(rect.top, rect.bottom));
            const top = Math.min(height, Math.max(rect.top, rect.bottom));
            if (!(right > left && top > bottom)) { continue; }
            if (clip && clip.right > clip.left && clip.top !== clip.bottom &&
                (left >= clip.right || right <= clip.left || top <= Math.min(clip.top, clip.bottom) ||
                 bottom >= Math.max(clip.top, clip.bottom))) { continue; }
            glyphs.push({page: p, text, left, right, bottom, top});
          }
        }
      } finally {
        page.release();
      }
    }
    return glyphs;
  } finally {
    doc.releaseDocument();
  }
}

function asRect(glyph: Glyph): pdfService.PdfRect {
  const rect = new pdfService.PdfRect();
  rect.left = glyph.left;
  rect.right = glyph.right;
  rect.bottom = glyph.bottom;
  rect.top = glyph.top;
  return rect;
}

export class PhonePdfRange {
  private glyphs: Glyph[];
  private start: number;
  private end: number;

  private anchorStart: number;
  private anchorEnd: number;

  private constructor(glyphs: Glyph[], index: number) {
    this.glyphs = glyphs;
    this.start = index;
    this.end = index;
    this.anchorStart = index;
    this.anchorEnd = index;
  }

  // Use the actual hit glyph, not the closest word on a mostly blank page.
  static async hit(path: string, page: number, point: pdfService.PdfPoint,
    tolerance: number): Promise<PhonePdfRange | undefined> {
    if (!path || !Number.isInteger(page) || page < 0) { return undefined; }
    let glyphs: Glyph[];
    try { glyphs = await taskpool.execute(readPdfGlyphs, path, page) as Glyph[]; }
    catch (_) { return undefined; }
    let index = -1;
    let nearest = Infinity;
    for (let i = 0; i < glyphs.length; i++) {
      const g = glyphs[i];
      if (g.page !== page || !g.text.trim()) { continue; }
      const distance = Math.hypot(Math.max(0, g.left - point.x, point.x - g.right),
        Math.max(0, g.bottom - point.y, point.y - g.top));
      if (distance <= Math.min(tolerance, (g.top - g.bottom) / 2) && distance < nearest) {
        nearest = distance;
        index = i;
      }
    }
    if (index < 0) { return undefined; }
    return new PhonePdfRange(glyphs, index);
  }

  private sameLine(a: Glyph, b: Glyph): boolean {
    const height = Math.min(a.top - a.bottom, b.top - b.bottom);
    return a.page === b.page && Math.min(a.top, b.top) - Math.max(a.bottom, b.bottom) >= height * 0.35;
  }

  private joined(a: Glyph, b: Glyph): boolean {
    return this.sameLine(a, b) && /^[A-Za-z0-9_]+$/.test(a.text + b.text) &&
      Math.abs(b.left - a.right) <= Math.min(a.top - a.bottom, b.top - b.bottom) * 0.33;
  }

  // PDFKit may select only the letter under the finger. Never cross a space,
  // a line break or a page boundary when extending to the rest of the word.
  word(): PhonePdfSelection | undefined {
    if (this.start !== this.end) { return undefined; }
    while (this.start > 0 && this.joined(this.glyphs[this.start - 1], this.glyphs[this.start])) { --this.start; }
    while (this.end + 1 < this.glyphs.length && this.joined(this.glyphs[this.end], this.glyphs[this.end + 1])) {
      ++this.end;
    }
    this.anchorStart = this.start;
    this.anchorEnd = this.end;
    return this.start === this.end ? undefined : this.selection();
  }

  // The initial drag includes the glyph under the finger. Handle drags
  // instead snap the requested boundary to the nearest matching glyph edge.
  private nearest(pageIndex: number, point: pdfService.PdfPoint, first?: boolean): number {
    if (!Number.isFinite(point.x) || !Number.isFinite(point.y)) { return -1; }
    // Choose the row once. Comparing vertical distances for each letter
    // independently makes tall letters steal the handle from nearby ones.
    let bestRow = Infinity;
    let row = -1;
    for (let i = 0; i < this.glyphs.length; ++i) {
      const glyph = this.glyphs[i];
      if (glyph.page !== pageIndex) { continue; }
      const dy = Math.max(0, glyph.bottom - point.y, point.y - glyph.top);
      if (dy < bestRow) { bestRow = dy; row = i; }
    }
    if (row < 0) { return -1; }
    let bestEdge = Infinity;
    let target = -1;
    for (let i = 0; i < this.glyphs.length; ++i) {
      const glyph = this.glyphs[i];
      if (!this.sameLine(glyph, this.glyphs[row])) { continue; }
      const dx = first === undefined ? Math.max(0, glyph.left - point.x, point.x - glyph.right) :
        Math.abs((first ? glyph.left : glyph.right) - point.x);
      if (dx < bestEdge) { bestEdge = dx; target = i; }
    }
    return target;
  }

  // Keep the word selected on long press fixed while the same finger moves
  // past either end, reverses direction, or crosses a line or page boundary.
  extend(pageIndex: number, point: pdfService.PdfPoint): PhonePdfSelection | undefined {
    const target = this.nearest(pageIndex, point);
    if (target < 0) { return undefined; }
    this.start = Math.min(this.anchorStart, target);
    this.end = Math.max(this.anchorEnd, target);
    return this.selection();
  }

  move(first: boolean, pageIndex: number, point: pdfService.PdfPoint): PhonePdfSelection | undefined {
    const target = this.nearest(pageIndex, point, first);
    if (target < 0) { return undefined; }
    if (first) { this.start = Math.min(target, this.end); }
    else { this.end = Math.max(target, this.start); }
    return this.selection();
  }

  selection(): PhonePdfSelection {
    const rects: pdfViewManager.PageRects[] = [];
    let text = '';
    for (let i = this.start; i <= this.end; ++i) {
      const g = this.glyphs[i];
      const previous = this.glyphs[i - 1];
      if (i === this.start || previous.page !== g.page) {
        if (i !== this.start) { text += '\n'; }
        rects.push(new pdfViewManager.PageRects(g.page, [asRect(g)]));
      } else {
        const lines = rects[rects.length - 1].rectArray;
        const height = Math.min(g.top - g.bottom, previous.top - previous.bottom);
        const overlap = Math.min(previous.top, g.top) - Math.max(previous.bottom, g.bottom);
        const gap = Math.max(g.left - previous.right, previous.left - g.right);
        if (overlap < height * 0.35 || gap > height * 2) {
          lines.push(asRect(g));
          text += '\n';
        } else {
          if (gap > height * 0.33 && previous.text.trim() && g.text.trim()) { text += ' '; }
          const line = lines[lines.length - 1];
          line.left = Math.min(line.left, g.left);
          line.right = Math.max(line.right, g.right);
          line.top = Math.max(line.top, g.top);
          line.bottom = Math.min(line.bottom, g.bottom);
        }
      }
      text += g.text;
    }
    return {text, rects};
  }
}
