import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
function method(name) {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
}
const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' +
  ['addressMenuAction', 'dismissToolbarPopup'].map(method).join('\n') + '\n})'));

function page(overrides = {}) {
  return Object.assign(new Browser(), {
    toolbarPopup:{kind:'address', id:7, priv:false}, activeId:7, privateMode:false, bottomToolbar:false,
    copied:[],
    copyAddressLink(address = this.currentUrl) { this.copied.push(address); },
    ...overrides
  });
}

test('address menu toggles toolbar position and copies the link', () => {
  const top = page();
  top.addressMenuAction('position');
  assert.equal(top.toolbarPopup, undefined);
  assert.equal(top.bottomToolbar, true);
  assert.deepEqual(top.copied, []);
  const bottom = page({toolbarPopup:{kind:'address', id:7, priv:false}, bottomToolbar:true});
  bottom.addressMenuAction('position');
  assert.equal(bottom.bottomToolbar, false);
  const copy = page({currentUrl:'https://example.test/'});
  copy.addressMenuAction('copy');
  assert.equal(copy.toolbarPopup, undefined);
  assert.deepEqual(copy.copied, ['https://example.test/']);
});

test('address menu actions ignore stale or foreign popups', () => {
  for (const overrides of [
    {toolbarPopup:undefined},
    {toolbarPopup:{kind:'shortcut', id:7, priv:false}},
    {toolbarPopup:{kind:'address', id:3, priv:false}},
    {toolbarPopup:{kind:'address', id:7, priv:true}}
  ]) {
    const p = page(overrides);
    p.addressMenuAction('position');
    p.addressMenuAction('copy');
    assert.equal(p.bottomToolbar, false);
    assert.deepEqual(p.copied, []);
  }
});

test('address long press uses the shared pure-text toolbar popup instead of a system menu', () => {
  const address = source.slice(source.indexOf('  @Builder\n  addressText() {'),
    source.indexOf('  @Builder\n  tabletAddress() {'));
  assert.ok(address.includes(".id('phoneAddressText')"));
  assert.ok(address.includes("this.openToolbarMenu('address', 'phoneAddressText');"));
  assert.ok(!address.includes('bindContextMenu'));
  assert.ok(!address.includes('MenuItem'));
  assert.ok(!source.includes('addressMenuVisible'));
  assert.ok(!source.includes('@Builder\n  addressMenu()'));
  const text = source.slice(source.indexOf('  @Builder\n  menuText('),
    source.indexOf('  @Builder\n  toolbarPopupMenu('));
  assert.ok(text.includes('Text(label).fontSize(16).fontColor(this.colors.ink)'));
  assert.ok(!text.includes('Image('));
  assert.ok(source.includes("kind === 'address' ? 184"));
  const shortcut = source.slice(source.indexOf("} else if (popup.kind === 'shortcut') {"),
    source.indexOf("} else if (popup.kind === 'address') {"));
  assert.ok(shortcut.includes("this.menuText('修改快捷方式'"));
  const menu = source.slice(source.indexOf("} else if (popup.kind === 'address') {"),
    source.indexOf('} else {', source.indexOf("} else if (popup.kind === 'address') {")));
  assert.ok(menu.includes("this.menuText(this.bottomToolbar ? '将地址栏移到顶部' : '将地址栏移到底部',"));
  assert.ok(menu.includes("this.menuText('复制链接'"));
  assert.ok(!menu.includes('$r('));
  assert.ok(menu.includes("this.addressMenuAction('position')"));
  assert.ok(menu.includes("this.addressMenuAction('copy')"));
});
