import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const src = readFileSync(new URL('../ets/PhoneInactivePolicy.ets', import.meta.url), 'utf8');
const { defaultInactiveSettings, shouldSkipStartupArchive, inactiveCandidates, expiredInactive } =
  await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(src)));

const day = 86400000;
const now = Date.UTC(2026, 11, 27, 12, 34);
const tab = (id, age, options) => Object.freeze({
  id, title: 'Sample', url: 'https://example.test/' + id, canArchive: true,
  lastActive: now - age * day, ...options
});
const active = tab(0, 0);
const plan = (tabs, days = 21, duplicates = true) =>
  inactiveCandidates([active, ...tabs], active.id, days, duplicates, now);

test('defaults match Android phone and tablet; Never blocks both age and duplicates', () => {
  assert.deepEqual(defaultInactiveSettings(), {days: 21, duplicates: true, autoClose: false});
  assert.deepEqual(defaultInactiveSettings(true), {days: 21, duplicates: false, autoClose: false});
  for (const days of [0, -1, 1, NaN, 28]) {
    assert.deepEqual(plan([tab(1, 90, {url: active.url})], days), []);
  }
});

test('user activity on startup is a recent non-selected navigation commit, not a foreground event', () => {
  const focused = tab(0, 0, {lastNavigationCommitted: now});
  const skip = (stamp, options = {}) => shouldSkipStartupArchive(
    [focused, tab(1, 0, {lastNavigationCommitted: stamp, ...options})], 0, 21, now);
  const cutoff = now - 21 * day;
  assert.equal(skip(cutoff + 1), false);
  for (const stamp of [cutoff, cutoff - 1, now + 1, undefined, -1, NaN]) { assert.equal(skip(stamp), true); }
  assert.equal(skip(now, {privateTab:true}), true);
  assert.equal(skip(now, {archivedAt:now}), true);
  assert.equal(shouldSkipStartupArchive([focused, tab(2, 1, {lastNavigationCommitted: now})], 0, 0, now), true);
});

test('archive eligibility uses elapsed days and requires active model and native consent', () => {
  for (const days of [7, 14, 21]) {
    assert.deepEqual(plan([tab(1, days), tab(2, days, {lastActive: now - days * day + 1})], days), [1]);
  }
  const old = tab(1, 99);
  assert.deepEqual(inactiveCandidates([old], 1, 21, true, now), []);
  assert.deepEqual(inactiveCandidates([old], 2, 21, true, now), []);
  assert.deepEqual(inactiveCandidates([active, old], 0, 21, true, Infinity), []);
  for (const options of [{pinned:true}, {privateTab:true}, {canArchive:false}, {canArchive:undefined},
    {lastActive:0}, {lastActive:-1}, {lastActive:NaN}, {lastActive:now+1}, {archivedAt: now}]) {
    assert.deepEqual(plan([tab(2, 99, {...options, url: active.url})]), []);
  }
});

test('duplicates use exact ungrouped regular URL and preserve all ties for the newest timestamp', () => {
  const url = 'https://example.test/path?a=1#top';
  const tabs = [tab(1, 3, {url}), tab(2, 2, {url}), tab(3, 2, {url}),
    tab(4, 4, {url, group:'g'}), tab(5, 0, {url, group:'g'}), tab(6, 4, {url:url + '2'}),
    tab(7, 0, {url, privateTab:true}), tab(8, 0, {url, archivedAt:now})];
  assert.deepEqual(plan(tabs), [1]);
  assert.deepEqual(plan(tabs, 21, false), []);
  assert.deepEqual(plan([tab(1, 1, {url:active.url})]), [1]);
  assert.deepEqual(plan([tab(2, 3, {url}), tab(3, 0, {url, pinned:true})]), [2]);
  assert.deepEqual(plan([tab(2, 0, {url:''}), tab(3, 1, {url:''})]), []);
});

test('active or protected group members preserve every member, even in noncontiguous snapshots', () => {
  const a = tab(1, 22, {group:'a'});
  const b = tab(2, 22, {group:'b'});
  const c = tab(3, 22, {group:'a'});
  assert.deepEqual(inactiveCandidates([a, b, c], 1, 21, true, now), [2]);
  assert.deepEqual(plan([a, b, c]), [1, 2, 3]);
  for (const options of [{pinned:true}, {canArchive:false}, {lastActive:now}, {privateTab:true}]) {
    assert.deepEqual(plan([a, b, {...c, ...options}]), [2]);
  }
});

test('150-tab batch cap never splits a group and retains model order', () => {
  const singles = Array.from({length:149}, (_, i) => tab(i+1, 22));
  const group = [tab(150, 22, {group:'a'}), tab(151, 22, {group:'a'})];
  const tail = tab(152, 24);
  assert.deepEqual(plan([...singles, ...group, tail]), [...singles.map(t => t.id), tail.id]);
  const ids = plan([...singles.slice(1), group[0], tail, group[1]]);
  assert.equal(ids.length, 150);
  assert.deepEqual(ids.slice(-2), [150,151]);
});

test('automatic closure is opt-in, requires 90 days since archival and whole expired groups', () => {
  const archivedAt = now - 90 * day;
  const expired = tab(1, 180, {archivedAt});
  const younger = tab(2, 180, {archivedAt:archivedAt + 1});
  const mixed = [expired, younger, tab(3, 180)];
  assert.deepEqual(expiredInactive(mixed, false, now), []);
  assert.deepEqual(expiredInactive(mixed, true, now), [1]);
  assert.deepEqual(expiredInactive([{...expired, group:'a'}, {...younger, group:'a'}], true, now), []);
  assert.deepEqual(expiredInactive([{...expired, group:'a'}, {...younger, group:'a'}], true, now+1), [1, 2]);
  for (const options of [{pinned:true}, {canArchive:false}, {privateTab:true}, {archivedAt:0},
    {archivedAt:-1}, {archivedAt:NaN}, {archivedAt:now+1}]) {
    assert.deepEqual(expiredInactive([{...expired, ...options}], true, now), []);
  }
});
