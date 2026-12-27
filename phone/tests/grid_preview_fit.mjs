import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const grid = readFileSync(new URL('../ets/PhoneInactiveTabs.ets', import.meta.url), 'utf8');
const start = grid.indexOf('function PhoneGridThumbnail(');
const builder = grid.slice(start, grid.indexOf('\n}', start) + 2);

// Exercise the ArkUI builder with a recording Image. Geometry comes from the
// same source as regular, grouped, live home and archived thumbnails.
function imageBox(aspect, cardAspect, failed) {
  const box = {};
  const image = {};
  for (const key of ['width', 'height', 'aspectRatio', 'constraintSize', 'position',
    'objectFit', 'draggable', 'syncLoad', 'onError']) {
    image[key] = value => { box[key] = value; return image; };
  }
  const thumbnail = runInNewContext(stripTypeScriptTypes('(' + builder + ')'),
    { Image: () => image, ImageFit: { Cover: 'cover' } });
  thumbnail('preview.jpg', aspect, cardAspect, true, failed);
  return box;
}

test('wide inner-screen snapshots fill the portrait grid and crop horizontally', () => {
  for (const aspect of [707 / 640, 0.85, 2.1]) {
    const box = imageBox(aspect, 0.85);
    assert.equal(box.width, '100%');
    assert.equal(box.height, '100%');
    assert.equal(box.objectFit, 'cover');
    assert.equal(box.aspectRatio, undefined);
  }
});

test('tall snapshots start at the top even after unfolding or rotating', () => {
  for (const ratio of [0.85, 2.1]) {
    const box = imageBox(360 / 760, ratio);
    assert.equal(box.aspectRatio, 360 / 760);
    assert.equal(box.width, '100%');
    assert.equal(box.position.x, 0);
    assert.equal(box.position.y, 0);
    assert.equal(box.height, undefined);
  }
});

test('cached preview errors reach the discard callback with either crop', () => {
  let errors = 0;
  for (const aspect of [0.5, 1.2]) {
    imageBox(aspect, 0.85, () => errors++).onError();
  }
  assert.equal(errors, 2);
});

test('flight covers the thumbnail, centers horizontally and ends at the original page width', () => {
  const pos = browser.indexOf('  private flightImageWidth(');
  const method = browser.slice(pos, browser.indexOf('\n  }', pos) + 4);
  const page = runInNewContext(stripTypeScriptTypes('new class {\n' + method + '\n}'));
  page.hubBounds = { width: 170, height: 200 };
  page.hubCornerFraction = 1;
  page.flightPreview = { aspect: 1.25 };
  assert.equal(page.flightImageWidth(), 250);
  assert.match(browser, /position\(\{x:\(this\.hubBounds\.width - this\.flightImageWidth\(\)\) \/ 2, y:0\}\)/);
  page.flightPreview = undefined;
  page.hubImage = {};
  page.hubImageAspect = 0.5;
  assert.equal(page.flightImageWidth(), 170);
  page.hubImageAspect = 2;
  assert.equal(page.flightImageWidth(), 400);
  page.hubBounds = { width: 360, height: 760 };
  page.hubCornerFraction = 0;
  assert.equal(page.flightImageWidth(), 360);
});
