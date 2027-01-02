"""Check the phone suggestion bridge and exercise its tab switch against a fake strip."""
from pathlib import Path
import subprocess
import tempfile
import unittest


PATCH = (Path(__file__).resolve().parents[1] / 'native/phone-ui.patch').read_text()
SOURCE = '\n'.join(line[1:] for line in PATCH.splitlines() if line.startswith('+'))


def section(start, end):
    pos = SOURCE.index(start)
    return SOURCE[pos:SOURCE.index(end, pos)]


class PhoneOmniboxTest(unittest.TestCase):
    def test_controller_contract(self):
        box = section('class PhoneOmnibox final', 'int PhoneWidget(')
        self.assertIn('!allow_inline || on_focus || PhoneInternalInput(text)', box)
        self.assertIn('controller->result().default_match()', box)
        self.assertIn('&match == default_match && !search &&', box)
        self.assertIn('!controller->input().prevent_inline_autocomplete()', box)
        self.assertIn('row.Set("inlineCompletion", base::UTF16ToUTF8(match.inline_autocompletion))', box)
        self.assertIn('row.Set("url", match.destination_url.spec())', box)
        self.assertIn('row.Set("query", query_)', box)
        self.assertIn('AutocompleteMatch::GURLToStrippedGURL(', box)
        self.assertIn('/*keep_search_intent_params=*/true', box)
        self.assertIn('strip(tab->GetContents()->GetVisibleURL(), blank)', box)
        self.assertIn('strip(target, controller->input())', box)
        self.assertIn('row.Set("tabId", id)', box)

    def test_switch_only_to_same_live_target(self):
        eligibility = section('bool PhoneOmniboxTarget(tabs::TabInterface* tab, Profile* profile) {',
                              'int64_t PhoneLastUsed(')
        switch = section('  void SwitchTab(const std::string& value)', '  void DeleteSuggestion(')
        fields = section('  TabStripModel* ActiveStrip() const', '  base::WeakPtr<BrowserWindowInterface>')
        with tempfile.TemporaryDirectory() as temp:
            binary = Path(temp) / 'omnibox'
            subprocess.run(['c++', '-std=c++20', '-Wall', '-Wextra', '-Werror',
                            '-x', 'c++', '-', '-o', binary], text=True, check=True,
                           input=FAKES + eligibility + 'struct Box {\n' + switch + fields + CASES)
            subprocess.run([binary], check=True)


FAKES = r"""
#include <cassert>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <vector>
namespace base {
constexpr int JSON_PARSE_RFC = 0;
struct JSONReader {
  static inline int id = 2, source = 1;
  static inline std::string url = "destination";
  static std::optional<JSONReader> ReadDict(const std::string& text, int) {
    if (text.empty()) return std::nullopt;
    return JSONReader();
  }
  const std::string* FindString(const char*) { return &url; }
  std::optional<int> FindInt(std::string key) { return key == "tab" ? source : id; }
};
}
struct GURL {
  int value;
  bool operator==(const GURL&) const = default;
  bool is_valid() const { return value > 0; }
  bool SchemeIsHTTPOrHTTPS() const { return value != 3; }
  bool has_username() const { return value == 4; }
  bool has_password() const { return value == 5; }
};
struct Profile {
  bool private_mode = false;
  bool IsOffTheRecord() { return private_mode; }
};
namespace tabs {
struct TabInterface {
  int id;
  Profile* profile;
  GURL url;
  bool active = false, visible = false, archived = false, closing = false;
  bool hub = false, recovery = false, signin = false;
  bool IsActivated() { return active; }
  bool IsVisible() { return visible; }
  Profile* GetBrowserContext() { return profile; }
  TabInterface* GetContents() { return this; }
  TabInterface& GetHandle() { return *this; }
  int raw_value() { return id; }
  const GURL& GetVisibleURL() { return url; }
  bool IsChromeSigninPage() { return signin; }
  static TabInterface* FromWebContents(TabInterface* page) { return page; }
};
}
using DiceTabHelper = tabs::TabInterface;
bool PhoneArchived(DiceTabHelper* tab) { return tab->archived; }
bool PendingPhoneClose(DiceTabHelper* tab) { return tab->closing; }
bool IsEmptyPhoneHubSlot(DiceTabHelper* tab) { return tab->hub; }
bool IsPhonePasskeyRecoveryTab(DiceTabHelper* tab) { return tab->recovery; }
struct TabStripModel : std::vector<tabs::TabInterface*> {
  int activated = -1;
  void ActivateTabAt(int index) { activated = index; }
  auto* GetActiveTab() { return front(); }
  Profile* GetProfile() { return front()->profile; }
  TabStripModel* GetTabStripModel() { return this; }
  bool IsDeleteScheduled() { return false; }
};
int PhoneWidget(TabStripModel*) { return 9; }
"""

CASES = r"""
  std::shared_ptr<TabStripModel> window_ = std::make_shared<TabStripModel>();
  int widget_ = 9, tab_ = 1;
  Profile* profile_;
};
int main() {
  Profile profile, other;
  tabs::TabInterface source{1, &profile, {1}, true}, target{2, &profile, {2}};
  Box box;
  box.profile_ = &profile;
  auto& strip = *box.window_;
  strip.push_back(&source);
  strip.push_back(&target);
  auto attempt = [&]() {
    box.targets_["destination"] = {2, {2}};
    box.SwitchTab("request");
  };
  for (auto flag : {&target.active, &target.visible, &target.archived, &target.closing,
                    &target.hub, &target.recovery, &target.signin, &profile.private_mode}) {
    *flag = true;
    attempt();
    *flag = false;
  }
  for (int url : {0, 1, 3, 4, 5}) {
    target.url = {url};
    attempt();
  }
  target.url = {2};
  target.profile = &other;
  attempt();
  target.profile = &profile;
  strip.pop_back();
  attempt();
  strip.push_back(&target);
  source.id = 7;
  attempt();
  source.id = 1;
  box.widget_ = 8;
  attempt();
  box.widget_ = 9;
  base::JSONReader::id = 1;
  attempt();
  base::JSONReader::id = 2;
  base::JSONReader::source = 7;
  attempt();
  base::JSONReader::source = 1;
  base::JSONReader::url = "unknown";
  attempt();
  base::JSONReader::url = "destination";
  box.SwitchTab("");
  assert(strip.activated == -1);
  attempt();
  assert(strip.activated == 1);
  strip.activated = -1;
  box.SwitchTab("replay");
  assert(strip.activated == -1);
}
"""


if __name__ == '__main__':
    unittest.main()
