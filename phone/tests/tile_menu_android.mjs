import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneTileMenu.ets', import.meta.url), 'utf8');
const method = name => {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
};
const logic = source.slice(source.indexOf('const SHADOW'), source.indexOf('@Component')) +
  '\nconst $r = id => id;\nexport class Menu {\n' +
  ['actions','available','menuWidth','groups'].map(method).join('\n') + '\n}';
const { Menu } = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(logic)));
const tab = { id: 1, url: 'https://example.test/' };
const member = { ...tab, group: 'g' };
const shared = { ...member, groupShared: true };
const menu = (target, options) => Object.assign(new Menu(), {tab: target, windowWidth: 400}, options);
const labels = m => m.actions().map(item => item.label);
const actions = m => m.actions().map(item => item.action);

test('group cards and dialogs use separate Android strings, including a single-member group', () => {
  const card = menu(member, {grouped: true, canSaveGroups: true});
  assert.deepEqual(labels(card), ['关闭', '重命名', '取消分组', '删除']);
  assert.deepEqual(actions(card), ['close', 'rename', 'ungroup', 'delete']);
  const dialog = menu(member, {groupToolbar: true, canSaveGroups: true});
  assert.deepEqual(labels(dialog), ['选择标签页', '修改组名称', '修改分组颜色', '关闭标签页组', '删除标签页组']);
  assert.deepEqual(actions(dialog), ['selectGroup', 'rename', 'color', 'close', 'delete']);
  assert.deepEqual(labels(menu(member, {grouped: false})).slice(-2), ['选择标签页', '关闭标签页']);
});

test('close remains available without a save service, in private mode and for protected shared groups', () => {
  for (const surface of [{groupToolbar: true}, {grouped: true}]) {
    for (const options of [{}, {canSaveGroups: false}, {canSaveGroups: true, incognito: true}]) {
      const commands = actions(menu(member, {...options, ...surface}));
      assert.ok(commands.includes('close'));
      assert.ok(!commands.includes('delete'));
    }
    const m = menu(shared, {...surface, canSaveGroups: true});
    assert.deepEqual(actions(m), ['close']);
    m.selecting = true;
    assert.deepEqual(actions(m), ['close']);
    assert.equal(m.available('close'), true);
  }
});

test('an Android send-to-self display reason applies only to normal web tabs', () => {
  assert.ok(!actions(menu(tab)).includes('send'));
  assert.ok(!actions(menu(tab, {canSend: false})).includes('send'));
  assert.ok(!actions(menu(member, {canSend: true, incognito: true})).includes('send'));
  assert.ok(!actions(menu({...tab, url: 'chrome://newtab/'}, {canSend: true})).includes('send'));
  const normal = menu(member, {canSend: true, bookmarked: true, hasGroups: true});
  assert.deepEqual(labels(normal).slice(0, 4), ['将标签页移至分组', '编辑书签', '分享', '发送到设备']);
  assert.ok(!actions(normal).includes('pin'));
});

test('the Android model group count controls ordinary card width, the toolbar uses menu_width', () => {
  assert.equal(menu(tab).menuWidth(), 250 - 12);
  assert.equal(menu(tab, {hasGroups: true}).menuWidth(), 225 - 12);
  assert.equal(menu(member).menuWidth(), 225 - 12);
  assert.equal(menu(member, {groupToolbar: true}).menuWidth(), 258 - 12);
  assert.equal(menu(member, {groupToolbar: true, windowWidth: 200}).menuWidth(), 200 - 12);
});

test('picker excludes the source and protected groups, orders by newest member, and keeps distinct same-name groups', () => {
  const tabs = [
    tab, {...member, group: 'source', lastActive: 999},
    {...shared, group: 'protected', lastActive: 998},
    {...member, group: 'a', groupName: 'A', lastActive: 10},
    ...[20, 30, 5, 1, 11].map((lastActive, i) =>
      ({...member, group: 'b', groupName: 'A', lastActive, url: tab.url + i})),
    {...member, group: 'c', lastActive: 25},
  ];
  const rows = menu(tab, {tabs, exclude: 'source'}).groups();
  assert.deepEqual(rows.map(row => row.group), ['b','c','a']);
  assert.equal(rows[0].updated, 30);
  assert.equal(rows[0].count, 5);
  assert.deepEqual(rows[0].urls, [0,1,2,3].map(i => tab.url + i));
  assert.equal(rows[1].title, '');
  assert.equal(rows[2].title, rows[0].title);
});
