import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneNativeSelection.ets', import.meta.url), 'utf8');
const methods = source.slice(source.indexOf('  private suppliedItems()'), source.indexOf('  build()'));
const TextMenuItemId = { of: name => ({name, equals: other => name === other.name}) };
const system = ['PASTE', 'SHARE', 'COPY', 'TRANSLATE', 'autoFill', 'SEARCH', 'CUT', 'SELECT_ALL',
  'passwordVault', 'service'].map(name => {
    const id = TextMenuItemId.of(name);
    TextMenuItemId[name] = id;
    return {id, content: name};
  });
const Menu = runInNewContext(stripTypeScriptTypes('(class Menu {' + methods + '})'), {TextMenuItemId});
function items(operations, options = {}, menu = {systemOverflow: true}, services = system) {
  const actions = operations.map(operation => ({operation, label: operation}));
  const selection = Object.assign(new Menu(), menu, {model: {actions, ...options}});
  return Array.from(selection.nativeItems(services), item => item.id.name);
}

test('web selection uses Chromium command order and lets ArkUI fold extra services', () => {
  const selected = {selectedText: 'text'};
  assert.deepEqual(items(['cut', 'copy', 'paste', 'all'], selected),
    ['CUT', 'COPY', 'PASTE', 'SELECT_ALL', 'SEARCH', 'SHARE', 'TRANSLATE', 'service']);
  assert.deepEqual(items(['copy'], selected), ['COPY', 'SEARCH', 'SHARE', 'TRANSLATE', 'service']);
  assert.deepEqual(items(['copy'], selected, undefined, []), ['COPY', 'SEARCH', 'SHARE']);
});

test('caret and password menus only offer commands authorized by Chromium', () => {
  assert.deepEqual(items(['select', 'all']), ['chromium.select', 'SELECT_ALL']);
  assert.deepEqual(items(['paste'], {hasLoginForm: true, selectedText: ''}), ['PASTE', 'chromium.vault']);
});

test('PDF and private selections keep their explicit second menu', () => {
  const selected = {selectedText: 'text'};
  assert.deepEqual(items(['copy'], selected, {}, system.slice(0, 4)), ['COPY', 'TRANSLATE', 'chromium.more']);
  assert.deepEqual(items(['copy'], selected, {expanded: true}, system.slice(0, 4)), ['COPY', 'SHARE', 'SEARCH']);
});
