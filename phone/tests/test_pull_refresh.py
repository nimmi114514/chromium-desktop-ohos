"""Exercise the phone overlay's actual pull handlers without a device."""
from pathlib import Path
import subprocess
import tempfile
import unittest


class PullRefreshTest(unittest.TestCase):
    def test_android_pull_and_reversal(self):
        patch = (Path(__file__).parents[1] / 'native/phone-ui.patch').read_text()
        source = '\n'.join(line[1:] for line in patch.splitlines() if line.startswith('+'))

        def section(start, end):
            first = source.index(start)
            return source[first:source.index(end, first)]

        # Stub the tab and the UI transport. Keep the actual distance, drag,
        # threshold and release decisions, including the order of resets.
        impl = section('  void BeginPull(bool at_top) override', '    if (reload) {')
        fields = section('  static constexpr float kPullTarget', '  const int widget_')
        touch = section('  void TouchY(float y, bool moved)', '  virtual bool PullActive')
        code = r"""
#include <algorithm>
#include <cassert>
namespace content { enum class Visibility { VISIBLE, HIDDEN }; }
struct Tab {
  bool IsFullscreen() { return false; }
  bool SchemeIsHTTPOrHTTPS() { return true; }
  Tab& GetLastCommittedURL() { return *this; }
  Tab* web_contents() { return this; }
  content::Visibility GetVisibility() { return content::Visibility::VISIBLE; }
  float last_y_ = 0;
  int requests = 0;
  void SetPullDistance(int d, bool reload = false) {
    pull_distance_ = d;
    requests += reload;
  }
""" + fields + touch + impl.replace(' override', '') + r"""
  }
  void start(bool top = true) {
    TouchY(100, false);
    BeginPull(top);
    TouchY(150, true);  // No motion counted before the root overscroll.
    StartPull();
  }
  void move(float delta, int steps) {
    for (int i = 0; i < steps; ++i) TouchY(last_y_ + delta, true);
  }
};
int main() {
  Tab tab;
  tab.start();
  tab.move(32, 4);
  assert(tab.pull_distance_ < 64);  // Android uses a strict greater-than.
  tab.EndPull(true);
  tab.start();
  tab.move(200, 2);  // A pair of large events cannot arm a refresh.
  tab.EndPull(true);
  tab.start();
  tab.move(20, 9);
  assert(tab.pull_distance_ >= 64);
  tab.move(-20, 4);
  assert(tab.pull_distance_ < 64);
  tab.EndPull(true);
  tab.start(false);
  tab.move(20, 10);
  tab.EndPull(true);
  tab.start();
  tab.move(20, 10);
  tab.EndPull(false);
  assert(tab.requests == 0);
  tab.start();
  tab.move(20, 15);  // Visual cap must not truncate actual travel.
  tab.move(-20, 5);
  tab.EndPull(true);
  tab.EndPull(true);
  assert(tab.requests == 1);
  tab.start();
  tab.move(20, 9);
  tab.move(-20, 8);
  tab.move(20, 8);
  tab.EndPull(true);
  assert(tab.requests == 2);
}
"""
        with tempfile.TemporaryDirectory() as root:
            exe = Path(root) / 'pull'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=code, text=True, check=True)
            subprocess.run([exe], check=True)
