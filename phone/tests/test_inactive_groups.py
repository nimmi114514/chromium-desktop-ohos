"""Run the phone archive and group reconciliation code against a fake tab strip."""
from pathlib import Path
import subprocess
import tempfile
import unittest


class InactiveGroupTest(unittest.TestCase):
    def test_group_membership_and_stale_actions(self):
        patch = (Path(__file__).resolve().parents[1] / 'native/phone-ui.patch').read_text()
        source = '\n'.join(line[1:] for line in patch.splitlines() if line.startswith('+'))

        def between(start, end):
            pos = source.index(start)
            return source[pos:source.index(end, pos)]

        reconcile = between('void ReconcilePhoneArchivedGroups(', 'class PhoneRegularSession :')
        targets = between('struct PhoneArchiveKey {', '// Keep inactive contents')
        closing = between('bool PhoneGroupClosing(', '// Android archives a group')
        rollback = between('void RollBackPhoneClose(', 'void CancelPhoneClose(')
        opening = between('if (action == "reopenSavedGroup")', 'reopened_group_ = local;')
        # Run the actual member loop without the sync service or ArkUI message.
        reopen = ('base::ListValue Open(TabStripModel* tabs, int64_t now) {\n'
                  '  const auto range = tabs->ListTabs();\n' +
                  opening[opening.index('base::ListValue ids;'):opening.index('SendPhoneMessage(')] +
                  '  return ids;\n}\n')
        self.assertIn('RollBackPhoneClose(', between(
            'if (!pending || !pending->committing) return;', 'void UpdatePhoneTabClosure('))
        self.assertIn('RollBackPhoneClose(', between('rolled_back = true;', 'if (!closed.empty())'))
        # A restored tab enters the model before its archived_at timestamp
        # is available. Sync also emits separate callbacks for each member.
        self.assertNotIn('ReconcilePhoneArchivedGroups(', between(
            'bool RestorePhoneTabs(', 'void ReconcilePhoneArchivedGroups('))
        self.assertIn('ReconcilePhoneArchivedGroups(strip);', between(
            'explicit PhoneRegularSession(', 'strip->AddObserver(this);'))
        self.assertIn('ReconcilePhoneArchivedGroups(window->GetTabStripModel());', between(
            'group_refresh_.Start(', 'PublishPhoneTabs(window.get());'))

        with tempfile.TemporaryDirectory() as temp:
            binary = Path(temp) / 'archive'
            subprocess.run(['c++', '-std=c++20', '-Wall', '-Wextra', '-Werror',
                            '-x', 'c++', '-', '-o', binary], text=True, check=True,
                           input=FAKES + closing + rollback + reopen + reconcile + targets + CASES)
            subprocess.run([binary], check=True)


FAKES = r"""
#include <cassert>
#include <cstdint>
#include <map>
#include <optional>
#include <set>
#include <string>
#include <vector>
namespace tab_groups {
using TabGroupId = int;
struct SavedTabGroup {
  std::optional<int> local_group_id() const { return 10; }
  int saved_guid() const { return 42; }
};
}
struct PhonePendingClose {
  static inline const char kKey = 0;
  bool was_muted = false, committing = false, was_archived = true;
  std::optional<int> hiding_group = 10;
  int saved_guid = 42, member_count = 2;
};
namespace tabs {
struct TabInterface {
  int id;
  std::optional<int> group;
  int64_t archived_at;
  bool pending = false;
  bool eligible = true;
  int64_t last_used = 7;
  bool muted = true;
  PhonePendingClose closure{};
  void SetAudioMuted(bool value) { muted = value; }
  void RemoveUserData(const char*) { pending = false; }
  auto GetGroup() const { return group; }
  TabInterface* GetContents() { return this; }
  struct Handle { int id; int raw_value() const { return id; } };
  Handle GetHandle() const { return {id}; }
};
}
using Tab = tabs::TabInterface;
struct TabStripModel : std::vector<Tab*> {
  using std::vector<Tab*>::vector;
  // The close and reopen cases each pass just the members of group 10.
  TabStripModel* group_model() { return this; }
  bool ContainsTabGroup(int id) const { return id == 10; }
  TabStripModel* GetTabGroup(int) { return this; }
  int tab_count() const { return static_cast<int>(size()); }
  Tab* GetTabAtIndex(int index) { return at(index); }
  struct Range {
    int count;
    int start() const { return 0; }
    int end() const { return count; }
    bool is_empty() const { return count == 0; }
  };
  Range ListTabs() const { return {tab_count()}; }
};
struct PhoneRegularSession {
  int scheduled = 0;
  struct Guid { int value; bool is_valid() const { return value != 0; } };
  Guid RestoringGroupGuid(int group) const { return {group == 10 ? 42 : 0}; }
  void ScheduleReconnect(Guid guid) { scheduled = guid.value; }
};
bool PhoneArchived(Tab* tab) { return tab->archived_at > 0; }
auto* PendingPhoneClose(Tab* tab) { return tab->pending ? &tab->closure : nullptr; }
std::string PhonePreviewKey(Tab* tab) { return std::to_string(tab->id); }
bool CanArchivePhoneTab(Tab* tab) { return tab->eligible; }
namespace PhonePreviewId { Tab* Get(Tab* tab) { return tab; } }
namespace base {
struct ListValue : std::vector<int> { void Append(int value) { push_back(value); } };
struct Days {
  explicit Days(int count) : count(count) {}
  int64_t InMilliseconds() const { return count * 86400000LL; }
  int count;
};
}
"""

CASES = r"""
int main() {
  const auto now = base::Days(100).InMilliseconds();
  Tab a{1, 10, 1}, b{2, 10, 2}, added{3, 10, 0};
  Tab other{4, 20, 4}, single{5, {}, 5}, regular{6, {}, 0};
  TabStripModel strip{&a, &b, &other, &single, &regular};
  std::map<int, PhoneArchiveKey> snapshot{
      {1, {"1", 10}}, {2, {"2", 10}}, {4, {"4", 20}}, {5, {"5", {}}}};
  auto select = [&](bool archive = false, bool expire = false) {
    return PhoneArchiveTargets(&strip, snapshot, archive, expire, now);
  };
  TabStripModel all{&a, &b, &other, &single}, rest{&other, &single};
  ReconcilePhoneArchivedGroups(&strip);
  assert(a.archived_at == 1 && b.archived_at == 2);
  assert(select() == all && select(false, true) == all);

  // The display and the command may be separated by a sync insertion.
  strip.insert(strip.begin(), &added);
  assert(select() == rest && select(false, true) == rest);
  b.pending = true;
  ReconcilePhoneArchivedGroups(&strip);
  assert(!PhoneArchived(&a) && !PhoneArchived(&b) && !PhoneArchived(&added));
  assert(b.pending && other.archived_at == 4 && single.archived_at == 5);
  assert(select() == rest);
  b.pending = false;
  assert(select(true).empty());  // Never re-archive part of the updated group.
  strip.erase(strip.begin());
  assert(select(true) == TabStripModel({&a, &b}));

  a.archived_at = b.archived_at = 1;
  b.pending = true;
  assert(select() == rest);
  b.pending = false;
  b.eligible = false;
  assert(select(false, true) == rest && select() == all);
  b.eligible = true;
  b.archived_at = now;
  assert(select(false, true) == rest);
  b.archived_at = 2;
  snapshot.at(2).key = "changed";
  assert(select() == rest);
  snapshot.at(2).key = "2";

  // A moved member invalidates both groups. No partial physical closes.
  b.group = 20;
  assert(select() == TabStripModel({&single}));
  b.group.reset();
  assert(select() == rest);
  strip.erase(strip.begin() + 1);
  assert(select() == rest);

  Tab left{7, 10, 1, true}, right{8, 10, 2, true};
  TabStripModel members{&left, &right};
  right.closure.was_muted = true;
  assert(PhoneGroupClosing(&members, {}));
  members.pop_back();
  assert(!PhoneGroupClosing(&members, {}));  // A remote removal raced with opening the row.
  members.push_back(&right);
  right.archived_at = 0;
  assert(!PhoneGroupClosing(&members, {}));
  right.archived_at = 2;

  // Undo retains the old list and timestamps. A pending download needs a retry.
  PhoneRegularSession session;
  for (auto* item : members) RollBackPhoneClose(&session, item);
  assert(session.scheduled == 42 && left.archived_at == 1 && right.archived_at == 2);
  assert(!left.pending && !right.pending && !left.muted && right.muted);
  assert(left.last_used == 7 && right.last_used == 7);
  session.scheduled = 0;
  other.pending = single.pending = true;
  RollBackPhoneClose(&session, &other);
  RollBackPhoneClose(&session, &single);
  assert(!session.scheduled && !other.pending && !single.pending);

  // Opening from the saved list makes every member eligible for the dialog.
  left.pending = right.pending = true;
  assert((Open(&members, now) == std::vector<int>{7, 8}));
  assert(!PhoneArchived(&left) && !PhoneArchived(&right));
  assert(!left.pending && !right.pending && !left.muted && right.muted);
  assert(left.last_used == now && right.last_used == now);
  left.pending = right.pending = true;
  left.closure.was_archived = right.closure.was_archived = false;
  assert(PhoneGroupClosing(&members, {}));
  Open(&members, now + 1);
  assert(left.last_used == now && right.last_used == now);
}
"""
