import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneHubSelection.ets', import.meta.url), 'utf8');
const logic = source.slice(source.indexOf('interface HubSelectionState'), source.indexOf('@Component'));
const { selectionState, selectionTargets, selectionTitle } = runInNewContext(
  stripTypeScriptTypes(logic + '\n({selectionState, selectionTargets, selectionTitle})'));
const tab = (id, props = {}) => ({ id, url: 'https://example.test/', ...props });
const tabs = [tab(9, { pinned: true }), tab(8, { group: 'A' }), tab(2, { group: 'A' }), tab(1)];
const targets = (state, action) => selectionTargets(state, action)?.slice().join(',');

test('selection counts group cards once and sends full membership in model order', () => {
  const state = selectionState(tabs, [1, 8, 8, 2, 42], false);
  assert.equal(selectionTitle(state.count), '已选择 2 项');
  assert.equal(targets(state, 'toggleAll'), '9,8,1');
  for (const action of ['close', 'group', 'share', 'bookmark']) {
    assert.equal(targets(state, action), '8,2,1');
  }
  assert.equal(targets(selectionState(tabs, [1, 8, 9], false), 'toggleAll'), '');
});

test('selection reconciles missing IDs and rejects stale menu items', () => {
  const state = selectionState(tabs, [2, 10], false);
  assert.equal(selectionTitle(state.count), '选择内容');
  for (const action of ['close', 'group', 'share', 'bookmark', 'pin', 'unpin']) {
    assert.equal(targets(state, action), undefined);
  }
  assert.equal(targets(state, 'toggleAll'), '9,8,1');
  const ntp = selectionState([tab(4, { url: 'chrome://newtab/' })], [4], false);
  assert.equal(targets(ntp, 'close'), '4');
  assert.equal(targets(ntp, 'share'), undefined);
});

test('group destination excludes the sole selected group and includes saved destinations', () => {
  assert.equal(selectionState(tabs, [8], false).otherGroups, false);
  assert.equal(selectionState(tabs, [8], true).otherGroups, true);
  assert.equal(selectionState(tabs, [1], false).otherGroups, true);
  const shared = [...tabs, tab(7, { group: 'B', groupShared: true })];
  const selection = selectionState(shared, [7, 1], false);
  assert.equal(targets(selection, 'group'), undefined);
  assert.equal(targets(selection, 'close'), '1,7');
  assert.equal(selectionState(shared, [8], false).otherGroups, true);
});

test('pinning is limited to ungrouped cards of one pinned state', () => {
  assert.equal(targets(selectionState(tabs, [1], false), 'pin'), '1');
  assert.equal(targets(selectionState(tabs, [9], false), 'unpin'), '9');
  assert.equal(targets(selectionState(tabs, [9], false), 'pin'), undefined);
  for (const ids of [[9,1], [8], [8,1]]) {
    assert.equal(selectionState(tabs, ids, false).canPin, false);
  }
});

test('TabListEditorManager menu order and non-interactive card indicator', () => {
  const items = source.slice(source.indexOf('private items()'), source.indexOf('build()'));
  const matches = [...items.matchAll(/this\.dispatch\(([^)]+)\)/g)].map(match => match[1]);
  assert.deepEqual(matches, ["'toggleAll'", "'close'", "'group'", "'bookmark'", "'share'", "state.unpin ? 'unpin' : 'pin'"]);
  assert.match(source, /PhoneHubSelectionMark[\s\S]*hitTestBehavior\(HitTestMode.None\)/);
});
