// Run with Node 22.13+ using node --test phone/tests/site_dialog.mjs
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

// Exercise the actual decision handlers without loading ArkUI's native DSL.
const source = readFileSync(new URL('../ets/PhoneSiteDialog.ets', import.meta.url), 'utf8');
const methods = ['refreshDevices', 'pickDevice', 'canSubmitDevices', 'choose', 'filterPasswords',
  'resizePinSheet', 'editPin', 'confirmPin'].map(name => {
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

test('search by username or origin keeps the native record index across pages and stores', () => {
  const rows = Array.from({length: 65}, (_, index) => ({
    title: 'https://site' + index + '.example', subtitle: 'demo' + index, kind: 'local'
  }));
  rows[60] = {title: 'https://account.example:8443', subtitle: 'Alice', kind: 'account'};
  rows[62] = {title: 'https://account.example', subtitle: 'Alice', kind: 'local'};
  const picker = dialog('allPasswords', {rows});
  picker.filterPasswords('  ALIce ');
  assert.deepEqual(picker.matches, [60, 62]);
  picker.filterPasswords('Site60');
  assert.deepEqual(picker.matches, []);
  picker.filterPasswords('EXAMPLE:8443');
  assert.deepEqual(picker.matches, [60]);
  picker.choose(String(picker.matches[0]));
  assert.deepEqual(picker.answers, ['60']);
  picker.pageSize = 64;
  picker.filterPasswords('');
  assert.equal(picker.matches.length, rows.length);
  assert.equal(picker.pageSize, 32);
});

test('an empty store and a password without a username can both be searched', () => {
  const picker = dialog('allPasswords');
  picker.filterPasswords('demo');
  assert.deepEqual(picker.matches, []);
  picker.model.rows = [{title:'https://demo.example', subtitle:'', kind:'local'}];
  picker.filterPasswords('DEMO');
  assert.deepEqual(picker.matches, [0]);
});

test('passkey PIN controls clear the entire keyboard including the gesture area', () => {
  const sheet = dialog('passkey', {pinDigits: 6});
  sheet.resizePinSheet(780, 382, 24);
  assert.equal(sheet.pinBottom, 382);
  assert.equal(sheet.pinRoom, 390);
  sheet.resizePinSheet(780, 0, 24);
  assert.equal(sheet.pinBottom, 0);
  assert.equal(sheet.pinRoom, 748);
  sheet.resizePinSheet(256, 260, 0);
  assert.equal(sheet.pinRoom, 0);
});

test('passkey PIN submission validates digits and handles Done plus a button tap once', () => {
  const sheet = dialog('passkey', {pinDigits: 6});
  const sent = [];
  sheet.submitPin = value => sent.push(value);
  for (const input of ['', '00123', '00123X', '0012345']) {
    sheet.editPin(input);
    sheet.confirmPin();
  }
  assert.deepEqual(sent, []);
  sheet.editPin('001234');
  sheet.confirmPin();
  sheet.confirmPin();
  assert.deepEqual(sent, ['001234']);
  assert.equal(sheet.pinValue, '');
  assert.equal(sheet.pinReady, false);
  assert.deepEqual(sheet.answers, []);
});

test('arbitrary passkey PIN follows the active model and respects disabled submission', () => {
  const sheet = dialog('passkey', {pinDigits: 0});
  const sent = [];
  sheet.submitPin = value => sent.push(value);
  sheet.editPin('abc');
  sheet.confirmPin();
  sheet.model.allowDisabled = true;
  sheet.editPin('abCD');
  sheet.confirmPin();
  assert.deepEqual(sent, []);
  sheet.model.allowDisabled = false;
  sheet.confirmPin();
  assert.deepEqual(sent, ['abCD']);
});
