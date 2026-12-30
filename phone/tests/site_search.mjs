import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const code = read('../ets/PhoneSiteSearch.ets');
const {category, selectable, allowedActions, validShortcut, validTemplate, ACTIVE, MAX_ROWS} = Function(
  stripTypeScriptTypes(code.slice(code.indexOf('export interface'), code.indexOf('@CustomDialog')).replace('export interface','interface')) +
  '\nreturn {category, selectable, allowedActions, validShortcut, validTemplate, ACTIVE, MAX_ROWS};')();
test('custom site search controls follow category, selection and native policy', () => {
  const item = {id:'one',custom:true,active:true,editable:true,canDefault:true,canDeactivate:true,removable:true};
  assert.equal(category(item,'one'), 1);
  assert.equal(category(item,'two'), 1);
  assert.deepEqual(allowedActions(item,'one'), ['edit']);
  assert.deepEqual(allowedActions(item,'two'), ['edit','setEngine','deactivateEngine','removeEngine']);
  const inactive = {...item,active:false,canActivate:true,canDefault:false};
  assert.equal(category(inactive,'two'), 2);
  assert.deepEqual(allowedActions(inactive,'two'), ['activateEngine','removeEngine']);
  assert.deepEqual(allowedActions({id:'managed'},'one'), []);
});
test('search editor rejects conflicting shortcuts, invalid schemes and static defaults', () => {
  const items = [{id:'one',keyword:'sample'}];
  assert.ok(validShortcut('sample','one',items));
  for (const key of ['SAMPLE',' sample ', '', 'a b']) assert.ok(!validShortcut(key,'two',items));
  assert.ok(validTemplate('https://example.org/?q=%s',true));
  assert.ok(validTemplate('example.org',false));
  assert.ok(!validTemplate('example.org',true));
  for (const value of ['file:///test','javascript:alert(1)','data:text/plain,x']) assert.ok(!validTemplate(value,false));
});

test('the combined engine page keeps every entry once when the default changes', () => {
  const rows = code.slice(code.indexOf('  private rows('), code.indexOf('  private command('));
  const Page = Function('category', 'ACTIVE', 'MAX_ROWS', stripTypeScriptTypes('class Page {\n' + rows + '}') +
    '\nreturn Page;')(category, ACTIVE, MAX_ROWS);
  const page = new Page();
  const presets = ['a','b','c','d','e'].map(id => ({id, canDefault:true}));
  const active = {id:'custom', custom:true, active:true, canDefault:true};
  const inactive = {id:'unused', custom:true, active:false};
  page.engines = [...presets, active, inactive];
  page.selected = 'a';
  assert.deepEqual(page.rows(0), presets);
  assert.deepEqual(page.rows(1), [active]);
  assert.deepEqual(page.rows(2), [inactive]);
  page.selected = 'custom';
  assert.deepEqual(page.rows(0), presets);
  assert.deepEqual(page.rows(1), [active]);
  assert.deepEqual(page.rows(2), [inactive]);
  page.engines = [...Array.from({length: 6}, (_, i) => ({...active, id:String(i)})), active];
  assert.equal(page.visibleSites().length, MAX_ROWS);
  assert.equal(page.visibleSites().at(-1), active);
  page.sitesExpanded = true;
  assert.deepEqual(page.visibleSites(), page.engines);
  assert.match(code, /Radio\([^{]*\{ value: item\.id, group: 'engine' \}\)\.checked\(item\.id === this\.selected\)/);
  assert.match(code, /item\.canDefault && item\.id !== this\.selected\) \{ this\.command\('setEngine', item\.id\)/);
});

test('activation allows direct default selection in place, subject to native eligibility', () => {
  const item = {id:'mobile', custom:true, canDefault:true, active:false, canActivate:true};
  assert.equal(selectable(item, 'preset'), false);
  item.active = true;
  assert.equal(selectable(item, 'preset'), true);
  assert.equal(category(item, 'preset'), ACTIVE);
  assert.equal(category(item, 'mobile'), ACTIVE);
  item.canDefault = false;
  assert.equal(selectable(item, 'mobile'), true);
  assert.equal(selectable(item, 'preset'), false);
  assert.equal(selectable({id:'preset', canDefault:true}, 'mobile'), true);
  assert.ok(code.includes('if (selectable(item, this.selected))'));
});

test('the plain picker groups active and previously discovered engines under one recent heading', () => {
  const browser = read('../ets/PhoneBrowser.ets');
  const start = browser.indexOf('  private recentEngines(');
  const end = browser.indexOf('  @Builder', start);
  const Page = Function(stripTypeScriptTypes('class Page {\n' + browser.slice(start, end) + '}') +
    '\nreturn Page;')();
  const page = new Page();
  const active = {id:'mobile', custom:true, active:true};
  const discovered = {id:'other', custom:true, active:false};
  page.engines = [{id:'preset', custom:false}, active, discovered];
  assert.deepEqual(page.recentEngines(), [active, discovered]);
  const plain = browser.slice(browser.indexOf("} else if (name === '搜索引擎') {"),
    browser.indexOf('} else if (this.isLanguagePicker(name))'));
  assert.match(plain, /最近用过的搜索引擎/);
  assert.doesNotMatch(plain, /网站搜索|未使用的快捷字词/);
  const patch = read('../native/phone-ui.patch');
  assert.ok(patch.includes('lists.inactive_site_shortcuts.begin()'));
  assert.ok(patch.includes('engine->last_visited()'));
  assert.ok(!patch.includes('SortAndFilterRecentlyVisitedURLs('));
  assert.ok(patch.includes('engine != selected && !editor && !can_default'));
});
