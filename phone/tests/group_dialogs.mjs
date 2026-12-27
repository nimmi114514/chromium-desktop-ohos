import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneGroupDialogs.ets', import.meta.url), 'utf8');
const functions = source.slice(source.indexOf('const COLOR_NAMES'), source.indexOf('@Component'))
  .replaceAll('export function', 'function');
const methods = source.slice(source.indexOf('  aboutToAppear()'), source.indexOf('\n  @Builder'));
const { View, groupColorHex, suggestedGroupColor, groupDialogTitle, groupDialogButton } =
  runInNewContext(stripTypeScriptTypes(`(() => {
    ${functions}
    class View { ${methods} }
    return { View, groupColorHex, suggestedGroupColor, groupDialogTitle, groupDialogButton };
  })()`));

function fixture(action, options = {}) {
  const results = [], requests = [];
  const view = Object.assign(new View(), {
    action, name: '', count: 3, color: 1, incognito: false, stopShowing: false,
    finish(...args) { results.push(args); },
    getUIContext: () => ({ getFocusController: () => ({ requestFocus: id => requests.push(id) }) }),
    ...options
  });
  view.aboutToAppear();
  return { view, results, requests };
}

test('suggestions follow Chromium color IDs and first least-used color, skipping invalid IDs', () => {
  const all = Array.from({ length: 9 }, (_, i) => i);
  assert.equal(suggestedGroupColor([]), 0);
  assert.equal(suggestedGroupColor([-1, 9, 0, 2]), 1);
  assert.equal(suggestedGroupColor(all), 0);
  assert.equal(suggestedGroupColor([...all, 0, 1, 0]), 2);
  for (const dark of [true, false]) {
    assert.equal(new Set(all.map(id => groupColorHex(id, dark))).size, 9);
    assert.equal(groupColorHex(-1, dark), groupColorHex(0, dark));
  }
  assert.equal(groupColorHex(1, true), '#8AB4F8');
  assert.equal(groupColorHex(1, false), '#1A73E8');
});

test('creation retains the dynamic title and commits visual changes on outside dismissal', () => {
  const { view, results } = fixture('create');
  assert.equal(view.text, '3 个标签页');
  view.pick(5);
  view.dismiss();
  view.complete(true, true);
  assert.deepEqual(results, [[true, '', 5, false]]);
  const changed = fixture('create');
  changed.view.text = '  示例  ';
  changed.view.dismiss();
  assert.deepEqual(changed.results, [[true, '示例', 1, false]]);
  const empty = fixture('create');
  empty.view.text = ' ';
  empty.view.dismiss();
  assert.deepEqual(empty.results, [[true, '', 1, false]]);
});

test('empty names refocus the field and edits are only accepted on submit or continue', () => {
  for (const mode of ['create', 'rename']) {
    const { view, results, requests } = fixture(mode);
    view.text = '  ';
    view.complete(true, true);
    assert.equal(view.invalid, true);
    assert.deepEqual(requests, ['phoneGroupTitle']);
    assert.equal(results.length, 0);
    view.text = '  新名称 ';
    view.pick(6);
    view.complete(true, true);
    assert.deepEqual(results, [[true, '新名称', 6, false]]);
  }
  const { view, results } = fixture('rename', { name: '原名称' });
  view.text = '新名称';
  view.pick(4);
  view.dismiss();
  assert.deepEqual(results, [[false, '原名称', 1, false]]);
});

test('standalone picker accepts a color directly, keeping the group name', () => {
  const { view, results } = fixture('color', { name: '示例' });
  view.pick(8);
  view.dismiss();
  assert.deepEqual(results, [[true, '示例', 8, false]]);
});

test('each deletion warning handles checkbox, cancel, outside dismissal and sync scope', () => {
  const actions = ['ungroup', 'delete', 'remove', 'close'];
  assert.equal(new Set(actions.map(groupDialogTitle)).size, actions.length);
  for (const action of actions) {
    assert.equal(groupDialogButton(action), action === 'ungroup' ? '取消分组' : '删除标签页组');
    for (const button of [true, false]) {
      const { view, results } = fixture(action, { syncEmail: 'test@example.org', stopShowing: true });
      assert.match(view.description(), /test@example.org/);
      if (button) { view.complete(false, true); } else { view.dismiss(); }
      assert.deepEqual(results, [[false, '', 1, button]]);
    }
    const local = fixture(action);
    assert.match(local.view.description(), /永久删除/);
    const hidden = fixture(action, { incognito: true, syncEmail: 'test@example.org', stopShowing: true });
    assert.doesNotMatch(hidden.view.description(), /test@example.org/);
    hidden.view.complete(true, true);
    assert.deepEqual(hidden.results, [[true, '', 1, false]]);
  }
});

test('creation hints stay out of incognito, rename and color selection', () => {
  const opts = { showSyncHint: true, syncEmail: 'test@example.org' };
  assert.match(fixture('create', opts).view.description(), /更新/);
  assert.equal(fixture('create', { showSyncHint: true }).view.description(), '您的标签页分组会自动保存');
  assert.equal(fixture('create', { ...opts, incognito: true }).view.description(), '');
  assert.equal(fixture('create').view.description(), '');
  assert.equal(fixture('rename', opts).view.description(), '');
  assert.equal(fixture('color', opts).view.description(), '');
});

test('group dialog uses window vp and counts the keyboard or bottom inset once', () => {
  const {view}=fixture('create',{windowHeight:815,topInset:38,bottomInset:24,keyboardHeight:326});
  assert.equal(view.dialogHeight(),427);
  view.keyboardHeight=0;
  assert.equal(view.dialogHeight(),729);
  view.windowHeight=360;
  view.keyboardHeight=248;
  assert.equal(view.dialogHeight(),50);
  view.keyboardHeight=355;
  assert.equal(view.dialogHeight(),0);
  assert.doesNotMatch(source,/maxHeight: 'calc|px2vp\(this.keyboardHeight\)/);
});
