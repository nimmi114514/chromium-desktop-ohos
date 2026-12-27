import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneInactiveTabs.ets', import.meta.url), 'utf8');
const helpers = source.slice(source.indexOf('interface InactiveCard'), source.indexOf('\n@Component'));
const methods = source.slice(source.indexOf('  aboutToAppear()'), source.indexOf('\n  @Builder'));
const { View, inactiveNotice } = runInNewContext(stripTypeScriptTypes(
  '(() => {\n' + helpers + '\nclass View {\n' + methods + '\n}\nreturn {View, inactiveNotice}; })()'));

function fixture(scene = 'list') {
  const actions = [];
  const tabs = [
    { id: 101, group: '403', groupName: '示例' }, { id: 403, url: 'https://example.org/' },
    { id: 27, group: '403' }, { id: 905, title: '首页' }
  ];
  const view = Object.assign(new View(), {
    scene, tabs, selected: [], selecting: false, confirming: false, menu: false,
    onAction: (action, ids) => actions.push([action, Array.from(ids)])
  });
  view.aboutToAppear();
  return { view, actions };
}

test('inactive groups count once in the grid, and actions include every member exactly once', () => {
  const { view, actions } = fixture();
  const [group, single] = view.cards;
  assert.equal(view.cards.length, 3);
  assert.deepEqual(Array.from(view.cards, card => view.title(card)), ['示例', 'https://example.org/', '首页']);
  view.act('open', [group]);
  view.selecting = true;
  view.applySelection('close');
  assert.equal(view.selecting, true);
  view.choose(single.key);
  view.choose(group.key);
  view.choose(single.key);
  view.applySelection('restore');
  assert.equal(view.selecting, false);
  assert.equal(view.selected.length, 0);
  view.act('close', view.cards);
  assert.deepEqual(actions, [['open', [101, 27]], ['restore', [101, 27]], ['close', [101, 27, 403, 905]]]);
});

test('back dismisses the foreground dialog or menu before selection and archive', () => {
  const { view, actions } = fixture();
  view.selecting = true;
  view.choose(view.cards[0].key);
  view.menu = true;
  view.back();
  assert.equal(view.menu, false);
  assert.equal(view.selected.length, 1);
  view.confirming = true;
  view.back();
  assert.equal(view.confirming, false);
  assert.equal(view.selected.length, 1);
  view.back();
  assert.equal(view.selecting, false);
  assert.equal(view.selected.length, 0);
  view.scene = 'settings';
  view.back();
  assert.equal(view.scene, 'list');
  view.back();
  assert.equal(view.scene, '');
  assert.deepEqual(actions, []);
  const { view: direct } = fixture('settings');
  direct.back();
  assert.equal(direct.scene, '');
});

test('archive updates prune selection and invalidate confirmation without dismissing settings', () => {
  const { view, actions } = fixture();
  view.selecting = true;
  view.choose(view.cards[0].key);
  view.choose(view.cards[1].key);
  view.confirming = true;
  view.tabs = view.tabs.map(tab => ({ ...tab, title: 'updated' }));
  view.refreshCards();
  assert.equal(view.confirming, true);
  view.tabs = view.tabs.filter(tab => !tab.group);
  view.refreshCards();
  assert.equal(view.confirming, false);
  view.applySelection('restore');
  assert.deepEqual(actions, [['restore', [403]]]);
  view.scene = 'settings';
  view.tabs = [];
  view.refreshCards();
  assert.equal(view.scene, 'settings');
  view.back();
  assert.equal(view.scene, '');
  const { view: list } = fixture();
  list.tabs = [];
  list.refreshCards();
  assert.equal(list.scene, '');
});

test('the notice reflects each archive option and vanishes for never', () => {
  assert.equal(inactiveNotice(0, true, true), '');
  for (const days of [7, 14, 21]) {
    for (const duplicates of [false, true]) {
      for (const autoClose of [false, true]) {
        const text = inactiveNotice(days, duplicates, autoClose);
        assert.ok(text.includes('已闲置 ' + days + ' 天'));
        assert.equal(text.includes('重复'), duplicates);
        assert.equal(text.includes('3 个月'), autoClose);
      }
    }
  }
  assert.match(source, /ForEach\(\[0, 7, 14, 21\]/);
  for (const key of ['autoClose', 'duplicates']) {
    assert.ok(source.includes('isOn: this.days > 0 && this.' + key + ', available: this.days > 0'));
  }
});
