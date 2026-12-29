import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');
const code = read('../ets/PhoneSiteSearch.ets');
const {category, allowedActions, validShortcut, validTemplate} = Function(
  stripTypeScriptTypes(code.slice(code.indexOf('export interface'), code.indexOf('@CustomDialog')).replace('export interface','interface')) +
  '\nreturn {category, allowedActions, validShortcut, validTemplate};')();
test('custom site search controls follow category, selection and native policy', () => {
  const item = {id:'one',custom:true,active:true,editable:true,canDefault:true,canDeactivate:true,removable:true};
  assert.equal(category(item,'one'), 0);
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
