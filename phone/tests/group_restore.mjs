import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const source = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8')
  .split('\n').filter(line => !line.startsWith('-')).map(line => line.slice(1)).join('\n');
function between(start, end) {
  const i = source.indexOf(start);
  const j = source.indexOf(end, i + start.length);
  assert.ok(i >= 0 && j > i, start);
  return source.slice(i, j);
}

const reconnect = between('void ReconnectRestoredGroups()', 'void ScheduleReconnect(');

test('the v4 session keeps an unconnected group GUID across early checkpoints', () => {
  const snapshot = between('SnapshotPhoneTabs(BrowserWindowInterface* browser)', 'void PreparePhonePrivate(');
  assert.match(snapshot, /saved \? saved->saved_guid\(\) :\s*RestoringPhoneGroupGuid\(browser->GetProfile\(\), \*group\)/);
  assert.match(snapshot, /checkpoint->WriteString\(guid.AsLowercaseString\(\)\)/);
  const setup = between('explicit PhoneRegularSession(', 'base::Uuid RestoringGroupGuid(');
  // AddObserver can synchronously call OnInitialized.
  assert.match(setup, /if \(guid.is_valid\(\)\) restoring_groups_\.emplace\(local, guid\)[\s\S]*group_sync_\.Observe\(sync\)/);
  assert.match(setup, /pending_group_sync_id = base::Uuid\(\)[\s\S]*ReconnectRestoredGroups\(\)/);
});

test('late arrivals retry outside model notifications and removals invalidate pending identity', () => {
  const schedule = between('void ScheduleReconnect(', 'void SavedGroupsChanged()');
  assert.match(schedule, /entry.second == guid/);
  assert.match(schedule, /reconnect_\.Start\([\s\S]*&PhoneRegularSession::ReconnectRestoredGroups/);
  const events = between('using TabStripModelObserver::OnTabGroupAdded;', 'void SavedGroupAction(');
  for (const event of ['Added', 'Updated']) {
    assert.ok(events.includes('OnTabGroup' + event + '(const tab_groups::SavedTabGroup& group, tab_groups::TriggerSource) override {\n    ScheduleReconnect(group.saved_guid());'));
  }
  assert.match(events, /std::erase_if\(restoring_groups_,.*entry.second == guid/);
  assert.match(events, /restoring_groups_\.erase\(local\)/);
  assert.doesNotMatch(events, /ConnectLocalTabGroup/);
});

test('only a complete unclaimed group with the original GUID can reconnect', () => {
  assert.match(reconnect, /sync->GetGroup\(guid\);\s*if \(!saved\) continue;/);
  for (const guard of ['ContainsTabGroup(local)', 'sync->GetGroup(local)', 'contains(deleted, local)',
    'WasTabGroupClosedLocally(guid)', 'saved->local_group_id()', 'saved->is_shared_tab_group()',
    'saved->is_hidden()', 'saved->archival_time()', 'saved->saved_tabs().size() != range.length()',
    'PendingPhoneClose(contents)', '!saved_tab.saved_tab_guid().is_valid()']) {
    assert.ok(reconnect.includes(guard), guard);
  }
  assert.match(reconnect, /PhoneStartPage\(contents->GetURL\(\)\) &&\s*saved_tab.url\(\) == GURL\(tab_groups::kChromeSavedTabGroupUnsupportedURL\)/);
  assert.match(reconnect, /!placeholder && contents->GetURL\(\) != saved->saved_tabs\(\)\[i\].url\(\)/);
  assert.match(reconnect, /if \(matches\)\s*sync->ConnectLocalTabGroup\(guid, local,/);
  assert.doesNotMatch(reconnect, /AddGroup\(|RemoveGroup\(|ReadAllGroups\(|->title\(/);
});
