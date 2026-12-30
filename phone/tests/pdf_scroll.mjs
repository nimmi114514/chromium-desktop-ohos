// Run the real ArkTS controller with a deterministic vsync clock and PDFKit.
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhonePdfScroll.ets', import.meta.url), 'utf8');
const js = stripTypeScriptTypes(source.replace(/^import .*$/gm, '').replace('export class', 'class'));
const TouchType = {Down: 0, Move: 1, Up: 2, Cancel: 3};
const SourceTool = {Unknown: 0, Finger: 1, Pen: 2};
const Scroll = new Function('FrameCallback', 'TouchType', 'SourceTool',
    js + '\nreturn PhonePdfScroll;')(class {}, TouchType, SourceTool);

function viewer(scale = 2, height = 8000, offset = 0) {
  let ms = 0;
  const frames = [], drag = [], positions = [];
  const ui = {
    vp2px: n => n * scale, px2vp: n => n / scale,
    postFrameCallback(frame) { frames.push(frame); }
  };
  const page = {pdfHeight: height * scale, viewHeight: 800 * scale, viewWidth: 400 * scale,
    pdfWidth: 400 * scale, offsetX: 0, offsetY: offset / (height - 800)};
  const pdf = {
    enablePageDrag(vertical, horizontal) { assert.equal(horizontal, vertical); drag.push(vertical); },
    setViewOffset(x, y, refresh) {
      assert.equal(x, page.offsetX);
      assert.equal(refresh, true);
      positions.push(y * (height - 800));
      scroll.update({...page, offsetY: y});
    }
  };
  const scroll = new Scroll(pdf, ui);
  scroll.update(page);
  const touch = (type, dt, y = 400, x = 80, fingers = 1, selecting = false, tool = SourceTool.Finger) => {
    ms += dt;
    const points = Array.from({length: fingers}, (_, id) => ({x, y, id}));
    scroll.touch({type: TouchType[type], timestamp: ms * 1e6, changedTouches: points,
      touches: points, sourceTool: tool}, selecting);
  };
  const frame = dt => {
    ms += dt;
    frames.splice(0).forEach(callback => callback.onFrame(ms * 1e6));
  };
  return {touch, frame, scroll, frames, drag, positions, page, pdf};
}

test('fit-width PDF follows the finger at any density and keeps the first 8 vp for taps', () => {
  for (const scale of [1, 2, 3.5]) {
    const {touch, positions, frames} = viewer(scale);
    touch('Down', 0, 400);
    touch('Move', 10, 392);
    assert.deepEqual(positions, []);
    touch('Move', 10, 340);
    touch('Move', 10, 320);
    touch('Move', 10, 364);
    assert.deepEqual(positions, [60, 80, 36]);
    touch('Up', 80);
    assert.equal(frames.length, 0);
  }
});

test('AOSP spline displacement follows vp/s at multiple densities and refresh rates', () => {
  for (const scale of [1, 3]) {
    for (const interval of [8, 16]) {
      for (const [v, distance, duration] of [[1000, 194, 555], [2000, 647, 924],
        [4000, 2157, 1540], [8000, 7186, 2566], [12000, 7186, 2566]]) {
        const {touch, positions, frame, frames} = viewer(scale, 18000);
        touch('Down', 0, 780);
        for (let i = 1; i <= 5; ++i) { touch('Move', 10, 780 - v * i / 100); }
        const origin = positions.at(-1);
        touch('Up', 1, 0, 0, 0);
        assert.equal(frames.length, 1);
        let elapsed = 0;
        while (frames.length && elapsed < 3000) { frame(interval); elapsed += interval; }
        assert.ok(elapsed >= duration - 1 && elapsed <= duration + interval + 1, [elapsed, duration]);
        assert.ok(Math.abs(positions.at(-1) - origin - distance) < 1, [v, positions.at(-1), origin]);
        assert.ok(positions.every((value, i) => !i || value >= positions[i - 1]));
      }
    }
  }
});

test('a tiny sharp drag does not get a full-speed fling and the next down stops motion', () => {
  const {touch, positions, frame, frames} = viewer();
  touch('Down', 0);
  touch('Move', 1, 390);
  touch('Up', 2, 390);
  frame(1000);
  assert.ok(positions.at(-1) <= 28);
  touch('Down', 5);
  touch('Move', 20, 340);
  touch('Move', 20, 280);
  touch('Up', 5);
  frame(16);
  assert.equal(frames.length, 1);
  const before = positions.at(-1);
  touch('Down', 10);
  frame(32);
  assert.equal(positions.at(-1), before);
  assert.equal(frames.length, 0);
});

test('stop at the real boundary and follow an immediate drag reversal', () => {
  const {touch, positions, frames, frame} = viewer(2, 1000, 160);
  touch('Down', 0);
  touch('Move', 10, 300);
  touch('Move', 10, 325);
  assert.deepEqual(positions, [200, 175]);
  touch('Cancel', 10);
  assert.equal(frames.length, 0);
  touch('Down', 10);
  touch('Move', 20, 450);
  touch('Move', 20, 500);
  touch('Up', 5);
  frame(100);
  assert.equal(positions.at(-1), 0);
  assert.equal(frames.length, 0);
});

test('only the moving thumb is reserved at the right edge', () => {
  const {touch, positions, drag} = viewer(2, 8000, 3600);
  touch('Down', 0, 400, 390);
  touch('Move', 20, 300, 390);
  touch('Up', 5);
  assert.deepEqual(drag, []);
  touch('Down', 10, 250, 390);
  touch('Move', 20, 150, 390);
  assert.equal(positions.length, 1);
  assert.ok(Math.abs(positions[0] - 3700) < 1e-6);
});

test('long press, selected text, stylus, pinch and zoom stay with PDFKit', () => {
  const {touch, positions, drag, scroll, page, frames} = viewer();
  touch('Down', 0);
  touch('Move', 450, 340);
  touch('Up', 2);
  touch('Down', 0, 400, 100, 1, true);
  touch('Move', 15, 300);
  touch('Down', 0, 400, 100, 1, false, SourceTool.Pen);
  touch('Move', 15, 300);
  touch('Down', 0);
  touch('Down', 1, 300, 100, 2);
  touch('Move', 20, 250);
  touch('Up', 4);
  assert.deepEqual(drag, [false, true, false, true]);
  scroll.update({...page, pdfWidth: page.pdfWidth * 2});
  touch('Down', 0);
  touch('Move', 20, 300);
  touch('Up', 2);
  assert.deepEqual(positions, []);
  assert.equal(frames.length, 0);
});

test('resize, cancellation and missing or failing controller metrics stop future writes', () => {
  for (const action of ['resize', 'detach', 'fail']) {
    const {touch, positions, frame, frames, scroll, page, drag, pdf} = viewer();
    touch('Down', 0);
    touch('Move', 20, 340);
    touch('Move', 20, 280);
    touch('Up', 1);
    if (action === 'resize') { scroll.update({...page, viewHeight: 300}); }
    if (action === 'detach') { scroll.cancel(true); }
    if (action === 'fail') { pdf.setViewOffset = () => { throw Error(); }; }
    frame(16);
    assert.deepEqual(positions, [60, 120]);
    assert.equal(frames.length, 0);
    assert.equal(drag.at(-1), true);
    if (action !== 'resize') { assert.equal(scroll.metrics, undefined); }
  }
});
