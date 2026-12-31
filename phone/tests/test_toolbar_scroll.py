"""Run the phone browser's native toolbar gesture gate with a simulated tab."""
from pathlib import Path
import subprocess
import tempfile
import unittest


class ToolbarScrollTest(unittest.TestCase):
    def test_gesture_lifetime_and_visibility(self):
        patch = (Path(__file__).parents[1] / 'native/phone-ui.patch').read_text()
        source = '\n'.join(line[1:] for line in patch.splitlines() if line.startswith('+'))

        def section(start, end):
            first = source.index(start)
            return source[first:source.index(end, first)].replace(' override', '')

        # Compile the production callbacks, replacing only WebContents, the UI
        # transport and the clock. No device, navigation or real input needed.
        code = r"""
#include <cassert>
#include <cmath>
#include <cstdint>
#include <set>
#include <string>
namespace base {
int now = 10;
struct TimeTicks {
    int t = 0;
    static TimeTicks Now() { return {now}; }
    bool is_null() const { return !t; }
    TimeTicks since_origin() const { return *this; }
    double InMillisecondsF() const { return t; }
    TimeTicks operator+(int delta) const { return {t + delta}; }
    bool operator<(TimeTicks other) const { return t < other.t; }
};
int Seconds(int n) { return n * 1000; }
enum TerminationStatus { EXITED };
}
namespace content {
enum class Visibility { VISIBLE, HIDDEN };
struct FocusedNodeDetails {};
struct RenderProcessHost {};
struct NavigationHandle {
    int64_t id;
    bool primary = true, same = false;
    bool IsInPrimaryMainFrame() { return primary; }
    bool IsSameDocument() { return same; }
    int64_t GetNavigationId() { return id; }
};
}
namespace cc {
struct BrowserControlsParams {
    float top_controls_height = 0, bottom_controls_height = 0;
    float top_controls_min_height = 0, bottom_controls_min_height = 0;
    bool browser_controls_shrink_blink_size = false;
};
}
enum { kPhoneFullTopHeight, kPhoneFullBottomHeight, kPhoneControlsResizeView };
struct Page {
    int full[3] = {56, 76, 1};
    bool locked = true;
    int GetProperty(int key) const { return full[key]; }
    Page* GetBrowserWindowInterface() { return this; }
    bool IsDeleteScheduled() { return false; }
    bool active = true, editable = false, dangerous = false, error = false;
    content::Visibility visible = content::Visibility::VISIBLE;
    content::RenderProcessHost process;
    std::string scheme = "https";
    bool IsActivated() { return active; }
    bool IsBeingDestroyed() { return false; }
    bool IsCrashed() { return false; }
    bool IsFullscreen() { return false; }
    bool IsFocusedElementEditable() { return editable; }
    bool IsErrorDocument() { return error; }
    Page* GetPrimaryMainFrame() { return this; }
    Page& GetLastCommittedURL() { return *this; }
    content::RenderProcessHost* GetProcess() { return &process; }
    bool SchemeIs(const char* name) { return name == scheme; }
    content::Visibility GetVisibility() { return visible; }
};
void UpdatePhoneControls(Page* p, bool locked) { p->locked = locked; }
namespace BrowserView { Page* GetBrowserViewForBrowser(Page* p) { return p; } }
namespace tabs::TabInterface { Page* MaybeGetFromContents(Page* p) { return p; } }
namespace security_state { constexpr bool DANGEROUS = true; }
namespace chrome_security_state { bool GetSecurityLevel(Page* p) { return p->dangerous; } }
struct Tab {
    mutable Page page;
    bool pulling_ = false;
    Page* web_contents() const { return &page; }
    std::string events;
    float progress = 1.f;
    void SendScroll(std::string phase, float ratio = 1.f) {
        if (phase == "ratio") progress = ratio;
        events += phase + " ";
    }
    void expect(std::string expected) {
        assert(events == expected);
        events.clear();
    }
""" + section('  std::set<int64_t> controls_navigations_', '  base::TimeTicks last_feedback_') + \
            section('  bool CanScrollControls() const', '  void SendScroll(') + \
            section('  cc::BrowserControlsParams PhoneControlsParams(', '  void BeginPull(') + \
            section('  void DidFinishNavigation(content::NavigationHandle* handle) override',
                    '    if (handle->HasCommitted()') + r"""
    }
};
int main() {
    Tab t;
    for (bool shrunk : {false, true}) {
        t.page.full[kPhoneControlsResizeView] = shrunk;
        auto p = t.PhoneControlsParams(2.5f);
        assert(p.top_controls_height == 140 && p.bottom_controls_height == 190);
        assert(p.top_controls_min_height == 0 && p.bottom_controls_min_height == 0);
        assert(p.browser_controls_shrink_blink_size == shrunk);
        // Both endpoints yield the same layout viewport. Intermediate
        // ratios affect the compositor bounds without resizing Blink.
        const float travel = p.top_controls_height + p.bottom_controls_height;
        const float widget = 2000 - (shrunk ? travel : 0);
        assert(widget - (shrunk ? 0 : travel) == 1670);
        for (float ratio : {0.f, 0.5f, 1.f}) {
            const float delta = (shrunk ? travel : 0) - ratio * travel;
            assert(widget + delta == 2000 - ratio * travel);
        }
    }
    t.page.active = false;
    assert(!t.PhoneControlsParams(2.5f).top_controls_height);
    t.page.active = true;
    t.BeginPhoneScroll();
    assert(!t.page.locked);
    t.OnPhoneViewportScroll(120, 450, 0, base::now - 1, false, true);
    t.OnPhoneViewportScroll(120, 450, 0, NAN, false, true);
    t.OnPhoneControlsRatio(0.5f);
    assert(t.progress == 0.5f);
    t.OnPhoneViewportScroll(116, 450, 0, base::now, false, true);
    t.OnPhoneControlsRatio(0.f);
    t.expect("begin ratio end ratio ");
    t.BeginPhoneScroll();
    t.CancelPhoneScroll();
    t.OnPhoneViewportScroll(120, 450, 0, base::now, false, true);
    t.expect("begin cancel ");
    content::NavigationHandle a{1}, b{2}, frame{3, false}, hash{4, true, true};
    t.DidStartNavigation(&a);
    t.DidStartNavigation(&b);
    t.DidFinishNavigation(&a);
    base::now += 4000;
    t.BeginPhoneScroll();
    t.DidFinishNavigation(&b);
    base::now += 2999;
    t.BeginPhoneScroll();
    assert(t.page.locked);
    t.expect("lock lock lock lock ");
    ++base::now;
    t.DidStartNavigation(&frame);
    t.DidFinishNavigation(&frame);
    t.DidStartNavigation(&hash);
    t.DidFinishNavigation(&hash);
    t.BeginPhoneScroll();
    t.page.editable = true;
    t.OnFocusChangedInPage({});
    assert(t.page.locked);
    t.expect("begin lock ");
    t.page.editable = false;
    for (bool* flag : {&t.page.error, &t.page.dangerous, &t.pulling_}) {
        *flag = true;
        t.BeginPhoneScroll();
        assert(t.page.locked);
        *flag = false;
    }
    t.page.scheme = "chrome";
    t.BeginPhoneScroll();
    t.page.scheme = "https";
    t.page.visible = content::Visibility::HIDDEN;
    t.OnPhoneControlsRatio(0.75f);
    t.BeginPhoneScroll();
    t.page.visible = content::Visibility::VISIBLE;
    t.expect("lock lock lock lock ");
    t.OnRendererUnresponsive(&t.page.process);
    t.BeginPhoneScroll();
    t.OnRendererResponsive(&t.page.process);
    t.BeginPhoneScroll();
    t.expect("lock lock begin ");
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / 'toolbar_scroll'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=code, text=True, check=True)
            subprocess.run([exe], check=True)

    def test_compositor_spring_tracks_phone_motion(self):
        # Numerically integrate the spring configured in ArkUI, then compare
        # with the closed-form response sampled by native Animation::Tick.
        import re
        root = Path(__file__).parents[1]
        motion = (root / 'ets/PhoneMotion.ets').read_text()
        match = re.search(r'export const settingsPageSpring = curves.interpolatingSpring\(([^)]+)\)', motion)
        velocity, mass, stiffness, damping = map(float, match[1].split(','))
        patch = (root / 'native/phone-ui.patch').read_text()
        added = '\n'.join(line[1:] for line in patch.splitlines() if line.startswith('+'))
        start = added.index('const double progress = monotonic_time >= stop_time_')
        tick = added[start:added.index('\n  }', start)]
        code = f"""
#include <algorithm>
#include <cassert>
#include <cmath>
namespace gfx {{
struct Tween {{
    static float FloatValueBetween(double progress, float from, float to) {{
        return from + progress * (to - from);
    }}
}};
}}
float sample(double elapsed, double duration_, bool hide) {{
    double start_time_ = 10, stop_time_ = start_time_ + duration_;
    double monotonic_time = start_time_ + elapsed;
    float start_value_ = hide, stop_value_ = !hide, value = -1;
    auto FinalValue = [=] {{ return stop_value_; }};
    {tick}
    return value;
}}
int main() {{
    double v = {velocity}, x = 0;
    const double dt = 0.000001;
    for (int i = 0; i < 500000; ++i) {{
        if (i % 1000 == 0) {{
            for (double duration : {{75., 89., 137., 200.}}) {{
                double elapsed = duration * i / 500000;
                assert(std::abs(sample(elapsed, duration, false) - x) < 0.00001);
                assert(std::abs(sample(elapsed, duration, true) - (1 - x)) < 0.00001);
            }}
        }}
        v += ({stiffness} * (1 - x) - {damping} * v) / {mass} * dt;
        x += v * dt;
    }}
    for (double duration : {{75., 89., 137., 200.}}) {{
        for (bool hide : {{false, true}}) {{
            assert(sample(duration - 1, duration, hide) != !hide);
            assert(sample(duration, duration, hide) == !hide);
            assert(sample(duration + 16, duration, hide) == !hide);
        }}
    }}
}}
"""
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / 'spring'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=code, text=True, check=True)
            subprocess.run([exe], check=True)

    def test_visual_viewport_does_not_subtract_a_fixed_toolbar_twice(self):
        patch = (Path(__file__).parents[1] / 'native/phone-ui.patch').read_text()
        start = patch.index('+    auto& controls = GetBrowserControls();')
        end = patch.index('+    visual_viewport.SetBrowserControlsAdjustment(adjustment);', start)
        body = '\n'.join(line[1:] for line in patch[start:end].splitlines())
        code = r"""
#include <cassert>
#define BUILDFLAG(flag) 1
namespace base {
struct CommandLine {
    bool phone = true;
    static CommandLine* ForCurrentProcess() { static CommandLine c; return &c; }
    bool HasSwitch(const char*) const { return phone; }
};
}
struct Controls {
    bool shrink = true;
    bool animate_browser_controls_height_changes = false;
    float ratio = 1;
    float UnreportedSizeAdjustment() const { return (shrink ? 56.f : 0.f) - ratio * 56.f; }
    bool ShrinkViewport() const { return shrink; }
    const Controls& Params() const { return *this; }
} bars;
Controls& GetBrowserControls() { return bars; }
float adjustmentForFrame() {
""" + body + r"""
    return adjustment;
}
int main() {
    assert(adjustmentForFrame() == 0);
    bars.ratio += 1;
    assert(adjustmentForFrame() == 0);
    assert(bars.ratio == 2);
    bars.animate_browser_controls_height_changes = true;
    assert(adjustmentForFrame() == -56);
    bars.animate_browser_controls_height_changes = false;
    base::CommandLine::ForCurrentProcess()->phone = false;
    assert(adjustmentForFrame() == -56);
    base::CommandLine::ForCurrentProcess()->phone = true;
    bars.ratio -= 1;
    assert(adjustmentForFrame() == 0);
    bars.ratio = 0.5f;
    assert(adjustmentForFrame() == 28);
    bars.shrink = false;
    assert(adjustmentForFrame() == -28);
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / 'viewport'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=code, text=True, check=True)
            subprocess.run([exe], check=True)
