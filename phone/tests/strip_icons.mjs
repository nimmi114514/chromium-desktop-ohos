import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

// Exercise the strip's mount condition, watch and visibility callback. A
// Scroll creates offscreen tabs too, unlike a virtualized list of cards.
const source = readFileSync(new URL('../ets/PhoneTabStrip.ets', import.meta.url), 'utf8');
const start = source.indexOf('struct StripSiteIcon');
const icon = source.slice(start, source.indexOf('\n}', start));
const state = icon.slice(icon.indexOf('@State'), icon.indexOf('  build()')).replace('@State ', '');
const condition = icon.match(/if \((.*)\) \{\s*PhoneSiteIcon\(/)[1];
const visibility = icon.match(/\.onVisibleAreaChange\(\[0\.01\], (.*)\)/)[1];
const Cell = runInNewContext(stripTypeScriptTypes(`(class Cell {
  ${state}
  mounted() { return ${condition}; }
  visible = ${visibility};
})`));

function tab(id, selected = false) {
  const item = Object.assign(new Cell(), { url: 'https://example.test/' + id, active: selected });
  item.aboutToAppear();
  return item;
}

test('a large strip mounts icons only for selected and exposed tabs', () => {
  const tabs = Array.from({ length: 200 }, (_, i) => tab(i, i === 199));
  const mounted = () => tabs.filter(t => t.mounted()).length;
  assert.equal(mounted(), 1);
  tabs.forEach((t, i) => t.visible(i < 8));
  assert.equal(mounted(), 9);
  tabs.forEach((t, i) => t.visible(i >= 192));
  assert.equal(mounted(), 16);
  tabs.forEach(t => t.visible(true));
  assert.equal(mounted(), tabs.length);
});

test('selecting an offscreen tab mounts the icon once and keeps it after deselection', () => {
  assert.match(icon, /@Watch\('selectIcon'\) active:/);
  const item = tab(8);
  item.visible(false);
  assert.equal(item.mounted(), false);
  for (const active of [true, false]) {
    item.active = active;
    item.selectIcon();
    assert.equal(item.mounted(), true);
  }
});

test('internal icons are immediate and private or home tabs keep their static icons', () => {
  const item = tab(1);
  item.url = 'chrome://history/';
  assert.equal(item.mounted(), true);
  assert.match(source, /if \(this\.isHome\(this\.model\(id\)\) \|\| this\.incognito\) \{[^}]+\} else \{\s*StripSiteIcon\(/);
});
