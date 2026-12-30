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

    def test_selection_consumes_only_its_own_gesture_stream(self):
        patch = (Path(__file__).parents[1] / 'native/phone-ui.patch').read_text()
        handler = patch.split('+++ b/content/browser/renderer_host/render_widget_host_view_event_handler.cc\n')[1]
        touch = handler.split('->WillHandleTouchEvent(pointer_state_);\n')[1].split('\n   if (handled) {')[0]
        end = handler.index('   HandleGestureForTouchSelection(event);')
        gestures = handler[handler.rindex('+  if (event->details().device_type()', 0, end):end]

        def added(hunk):
            return '\n'.join(line[1:] for line in hunk.splitlines() if line.startswith('+'))

        code = r"""
#include <cassert>
namespace ui {
enum class EventType { kGestureScrollBegin, kGestureScrollUpdate, kGestureScrollEnd,
                       kScrollFlingStart, kGestureLongPress };
enum class GestureDeviceType { DEVICE_TOUCHSCREEN, DEVICE_TOUCHPAD };
}
using E = ui::EventType;
struct Event {
    E type_;
    bool handled = false;
    ui::GestureDeviceType device = ui::GestureDeviceType::DEVICE_TOUCHSCREEN;
    E type() const { return type_; }
    auto& details() { return *this; }
    auto device_type() { return device; }
    void SetHandled() { handled = true; }
};
struct Handler {
    int scrolls = 0;
    bool selection_owns_touch_ = false;
    Handler* delegate_ = this;
    Handler* selection_controller() { return this; }
    void OnScrollBeginEvent() { ++scrolls; }
    void touch(bool had_no_pointer, bool handled) {
""" + added(touch) + """
    }
    void gesture(Event* event) {
""" + added(gestures) + """
    }
    bool consumed(E type) {
        Event ev{type};
        gesture(&ev);
        return ev.handled;
    }
};
int main() {
    Handler h;
    h.touch(true, false);
    assert(!h.consumed(E::kGestureLongPress));
    h.touch(false, true); // The long press selector has now claimed a MOVE.
    assert(h.consumed(E::kGestureScrollBegin));
    assert(h.consumed(E::kGestureScrollUpdate));
    h.touch(false, false); // UP can reach Blink before the trailing fling.
    assert(h.consumed(E::kScrollFlingStart));
    assert(h.consumed(E::kGestureScrollEnd));
    assert(!h.scrolls);
    h.touch(true, true); // A handle claims DOWN immediately.
    assert(h.consumed(E::kGestureScrollBegin));
    Event pad{E::kGestureScrollBegin, false, ui::GestureDeviceType::DEVICE_TOUCHPAD};
    h.gesture(&pad);
    assert(!pad.handled && !h.scrolls);
    h.touch(true, false); // The next finger is free to pan the document.
    assert(!h.consumed(E::kGestureScrollBegin) && h.scrolls == 1);
    assert(!h.consumed(E::kGestureScrollUpdate));
    assert(!h.consumed(E::kScrollFlingStart));
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / 'selection'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=code, text=True, check=True)
            subprocess.run([exe], check=True)

    def test_hold_at_edge_and_cancel(self):
        patch = (Path(__file__).parents[1] / 'native/phone-ui.patch').read_text()
        belt = next(line[1:] for line in patch.splitlines() if line.startswith('+constexpr int kPhoneEdgeBelt'))
        start = patch.index(' void TouchSelectionControllerClientAura::MoveRangeSelectionExtent(')
        end = patch.index(' void TouchSelectionControllerClientAura::InternalClient::', start)
        callbacks = '\n'.join(line[1:] for line in patch[start:end].splitlines())
        code = r"""
#include <algorithm>
#include <cassert>
#define FROM_HERE 0
namespace base { int Milliseconds(int ms) { return ms; } }
namespace gfx {
struct PointF {
    float X = 0, Y = 0;
    float x() const { return X; }
};
}
struct Surface {
    int fingers = 1;
    float finger_y = 400;
    bool focused = true;
    bool IsShowing() { return true; }
    bool HasFocus() { return focused; }
    Surface* event_handler() { return this; }
    Surface& pointer_state() { return *this; }
    int GetPointerCount() const { return fingers; }
    float GetY(int) const { return finger_y; }
    Surface& GetVisibleViewportSize() { return *this; }
    int height() const { return 800; }
    gfx::PointF last;
    int calls = 0;
    void MoveRangeSelectionExtent(gfx::PointF p) { ++calls; last = p; }
};
struct TouchSelectionControllerClientAura {
    Surface surface;
    Surface *rwhva_ = &surface, *active_client_ = &surface;
    bool handle_drag_in_progress_ = true;
    gfx::PointF edge_extent_;
    struct {
        bool running = false;
        bool IsRunning() { return running; }
        void Start(int, int, auto*, auto) { running = true; }
        void Stop() { running = false; }
    } edge_timer_;
    void MoveRangeSelectionExtent(const gfx::PointF&);
    void ExtendAtViewportEdge();
};
""" + belt + '\n' + callbacks + """
int main() {
    TouchSelectionControllerClientAura a;
    auto& s = a.surface;
    s.finger_y = 780;
    a.MoveRangeSelectionExtent({75, 755});
    assert(!a.edge_timer_.running && s.last.Y == 755);
    s.finger_y = 797;
    a.MoveRangeSelectionExtent({80, 756});
    assert(a.edge_timer_.running);
    a.ExtendAtViewportEdge();
    a.ExtendAtViewportEdge();
    assert(s.calls == 3 && s.last.X == 80 && s.last.Y > 800 && s.last.Y <= 812);
    s.finger_y = 5;
    a.ExtendAtViewportEdge();
    assert(s.last.Y < 0 && s.last.Y >= -12);
    s.finger_y = 350;
    a.ExtendAtViewportEdge();
    assert(!a.edge_timer_.running && s.calls == 4);
    for (int reason = 0; reason < 3; ++reason) {
        s.finger_y = 795;
        a.MoveRangeSelectionExtent({80, 774});
        assert(a.edge_timer_.running);
        s.focused = reason != 0;
        s.fingers = reason == 1 ? 0 : reason == 2 ? 2 : 1;
        a.ExtendAtViewportEdge();
        assert(!a.edge_timer_.running && s.calls == 4);
        s.focused = true;
        s.fingers = 1;
    }
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / 'edge'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=code, text=True, check=True)
            subprocess.run([exe], check=True)
