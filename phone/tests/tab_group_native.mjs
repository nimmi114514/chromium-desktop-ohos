import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

// The phone build overlays these lines on desktop Chromium. Ignore removed
// lines so a discarded implementation cannot satisfy the bridge checks.
const patch = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8')
  .split('\n').filter(line => !line.startsWith('-')).map(line => line.slice(1)).join('\n');
function section(start, end) {
  const first = patch.indexOf(start);
  const last = patch.indexOf(end, first + start.length);
  assert.ok(first >= 0 && last > first, start);
  return patch.slice(first, last);
}
const commands = section('void ChangePhoneGroup(', 'bool CanArchivePhoneTab(');

test('group membership uses unique live handles in model order', () => {
  const selection = section('bool PhoneGroupEligible(', 'void ChangePhoneGroup(');
  for (const guard of ['IsPinned', 'PhoneArchived', 'PendingPhoneClose', 'IsEmptyPhoneHubSlot',
    'IsPhonePasskeyRecoveryTab', '!handles.insert(id.GetInt()).second', 'tab->GetGroup() != group',
    'indices.size() != handles.size()']) {
    assert.ok(selection.includes(guard), guard);
  }
  assert.match(commands, /PhoneGroupIndices\(tabs, ids, source\)/);
  assert.match(commands, /AddToExistingGroup\(indices, \*group, [^)]*true\)/);
  assert.match(commands, /indices.size\(\) != 2 \|\| !ids->contains\(\*target\)/);
});

test('local close retains saved groups, explicit delete validates the entire live and saved group', () => {
  const close = section('void UpdatePhoneTabClosure(', 'content::WebContents* PhoneActionTab(');
  assert.match(close, /CloseAllTabsInGroup/);
  assert.doesNotMatch(close, /RemoveGroup\(|UnsaveGroup\(/);
  const removal = commands.indexOf('sync->RemoveGroup(*group)');
  assert.ok(removal > 0);
  for (const check of ['IsOffTheRecord()', 'ContainsTabGroup(*group)', 'saved->is_shared_tab_group()',
    'pending_group_sync_id.is_valid()', 'action == "deleteGroup"', 'indices.size() != range.length()',
    'saved->saved_tabs().size() != indices.size()', '!saved->GetTab(', 'tabs->RemoveFromGroup(indices)']) {
    assert.ok(commands.slice(0, removal).includes(check), check);
  }
  assert.match(commands.slice(removal), /^sync->RemoveGroup\(\*group\);\s*tabs->CloseAllTabsInGroup\(\*group\);/);
});

test('color and title changes notify sync and survive local session restore', () => {
  assert.match(commands, /GetTabGroupColorLabelMap\(\).contains/);
  assert.match(commands, /old->is_collapsed\(\)[\s\S]*tabs->ChangeTabGroupVisuals/);
  assert.match(patch, /checkpoint->WriteString\(local.ToString\(\)\);\s*checkpoint->WriteInt\(static_cast<int>\(color\)\);/);
  assert.match(patch, /GetTabGroupColorLabelMap\(\).contains\(color\)\)\s*colors.emplace\(key, color\)/);
  assert.match(patch, /colors.find\(key\)[\s\S]*group->SetVisualData\(tab_groups::TabGroupVisualData/);
  for (const key of ['groupName', 'groupColor', 'groupShared']) {
    assert.ok(patch.includes('tab.Set("' + key + '"'));
  }
  assert.match(patch, /state.Set\("phoneCreatedGroup", created_group_->ToString\(\)\);\s*created_group_.reset\(\);/);
});

test('the four Android confirmation choices have distinct profile settings', () => {
  for (const [setting, suffix] of Object.entries({
    skipGroupDelete:'Close', skipGroupUngroup:'Ungroup',
    skipGroupTabRemove:'TabRemove', skipGroupTabClose:'TabClose'
  })) {
    assert.ok(patch.includes('{"' + setting + '", tab_groups::prefs::kStopShowingTabGroupConfirmationOn' + suffix + '}'));
  }
});

test('toolbar moves validate current membership before a single group operation', () => {
  const move = section('if (params && params->contains("sourceGroup"))', 'if (params && params->contains("target"))');
  for (const guard of ['ids->size() != 1', 'source == group', 'params->FindInt("sourceCount")',
    'saved->is_shared_tab_group()', 'saved->GetTab(member->GetHandle().raw_value())',
    'PhoneGroupIndices(tabs, ids, source)', '!= tabs->GetActiveTab()']) {
    assert.ok(move.includes(guard), guard);
  }
  assert.doesNotMatch(move, /RemoveFromGroup/);
});
