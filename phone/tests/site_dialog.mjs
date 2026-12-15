// Run with Node 22.13+ using node --test phone/tests/site_dialog.mjs
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

// Exercise the actual decision handlers without loading ArkUI's native DSL.
const source = readFileSync(new URL('../ets/PhoneSiteDialog.ets', import.meta.url), 'utf8');
const methods = ['refreshDevices', 'pickDevice', 'canSubmitDevices', 'choose'].map(name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
});
const code = stripTypeScriptTypes('export class Dialog {\n' + methods.join('\n') + '\n}');
const { Dialog } = await import('data:text/javascript,' + encodeURIComponent(code));

function dialog(kind, options = {}) {
  const answers = [];
  return Object.assign(new Dialog(), {
    model: { kind, ...options }, shown: 0, picked: [], answers,
    answer: value => answers.push(value)
  });
}

test('accepting an empty prompt differs from cancel and preserves arbitrary text', () => {
  const form = dialog('prompt');
  form.inputText = '';
  form.choose('allow');
  form.choose('deny');
  form.inputText = 'a"测试\n😊';
  form.choose('allow');
  assert.deepEqual(form.answers, ['input:', 'deny', 'input:' + form.inputText]);
});

test('ignore taps before the input protection interval and on disabled actions', () => {
  const form = dialog('confirmation', { allowDisabled: true });
  form.choose('allow');
  form.shown = Date.now();
  form.choose('deny');
  assert.deepEqual(form.answers, []);
});

test('HTTP challenge sends only the selected name for a saved credential', () => {
  const form = dialog('httpAuth');
  form.savedUser = 'fictional';
  form.choose('saved');
  assert.deepEqual(JSON.parse(form.answers[0]), { saved: 'fictional' });
});

test('HTTP challenge preserves manual input and clears the password draft', () => {
  const form = dialog('httpAuth');
  form.editedUsername = 'a\\"';
  form.replacement = 'test"\\\n';
  form.choose('allow');
  assert.deepEqual(JSON.parse(form.answers[0]), { user: 'a\\"', password: 'test"\\\n' });
  assert.equal(form.replacement, '');
});

test('cancelling a challenge sends no credential', () => {
  const form = dialog('httpAuth');
  form.replacement = 'test';
  form.choose('deny');
  assert.deepEqual(form.answers, ['dismiss']);
  assert.equal(form.replacement, '');
});

const list = { revision: 1, names: ['one', 'two'], readOnly: false, allowEmpty: false, unavailable: false };

test('device removal invalidates selection even if the same index still exists', () => {
  const form = dialog('devices');
  form.refreshDevices(list);
  form.pickDevice(0);
  form.refreshDevices({ ...list, revision: 2, names: ['two'] });
  form.choose('allow');
  assert.deepEqual(form.answers, []);
  form.pickDevice(0);
  form.choose('allow');
  assert.deepEqual(JSON.parse(form.answers[0]), { revision: 2, indices: [0] });
});

test('multiple selection sends only sorted, valid, unique device indices', () => {
  const form = dialog('devices', { multiple: true });
  form.refreshDevices(list);
  for (const i of [1, 0, 0, 0, 19, -1]) form.pickDevice(i);
  form.choose('allow');
  assert.deepEqual(JSON.parse(form.answers[0]), { revision: 1, indices: [0, 1] });
});

test('an unavailable adapter blocks selection and a passive scan selects no device', () => {
  const form = dialog('devices');
  form.refreshDevices({ ...list, unavailable: true });
  form.pickDevice(1);
  form.choose('allow');
  assert.deepEqual(form.answers, []);
  form.refreshDevices({ ...list, readOnly: true, allowEmpty: true });
  form.pickDevice(0);
  form.choose('allow');
  assert.deepEqual(JSON.parse(form.answers[0]), { revision: 1, indices: [] });
});
