"""Exercise the mobile renderer selection after applying the process overlay."""
from pathlib import Path
import subprocess
import tempfile
import unittest


NATIVE = Path(__file__).parents[1] / 'native'
PATCH = (NATIVE / 'phone-multiprocess.patch').read_text()


def run_cpp(source):
    with tempfile.TemporaryDirectory() as temp:
        exe = Path(temp) / 'test'
        subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                       input=source, text=True, check=True)
        subprocess.run([exe], check=True)


class MobileProcessTest(unittest.TestCase):
    def test_inline_pdf_uses_pdfkit_in_both_modes(self):
        self.assertNotIn('plugin_response_interceptor_url_loader_throttle.cc', PATCH)
        overlay = (NATIVE / 'phone-ui.patch').read_text()
        # Extract the applied phone hook; it must not depend on renderer mode.
        result = '\n'.join(line[1:] for line in overlay.splitlines()
                           if line.startswith((' ', '+')))
        start = result.index('if (response_head->mime_type == pdf::kPDFMimeType')
        condition = result[start:result.index(' {', start)]
        run_cpp(r"""
#include <cassert>
#include <string_view>
namespace content {
struct RenderProcessHost {
  static inline bool single;
  static bool run_renderer_in_process() { return single; }
};
}
namespace base {
struct CommandLine {
  bool phone;
  static CommandLine* ForCurrentProcess() { static CommandLine c; return &c; }
  bool HasSwitch(std::string_view name) {
    assert(name == "ohos-phone-ui");
    return phone;
  }
};
}
namespace pdf { constexpr auto kPDFMimeType = "application/pdf"; }
struct Response { std::string_view mime_type; };
bool use_pdfkit(Response* response_head) {
""" + condition + r"""
    return true;
  return false;
}
int main() {
  Response pdf{"application/pdf"}, other{"text/html"};
  for (bool phone : {false, true}) {
    base::CommandLine::ForCurrentProcess()->phone = phone;
    for (bool single : {false, true}) {
      content::RenderProcessHost::single = single;
      assert(use_pdfkit(&pdf) == phone);
      assert(!use_pdfkit(&other));
    }
  }
}
""")

    def test_private_pdf_requires_a_foreground_download_decision(self):
        guard = PATCH.split("Android's inline incognito", 1)[1].split('#endif', 1)[0]
        for term in ('mime_type == pdf::kPDFMimeType', 'HasSwitch("ohos-phone-ui")',
                     '!content::RenderProcessHost::run_renderer_in_process()', 'IsIncognitoProfile()'):
            self.assertIn(term, guard)
        consent = PATCH.split('Apply the normal download checks', 1)[1]
        self.assertIn('!allowed || !tab', consent)
        self.assertIn('GetPrimaryMainFrame()->GetGlobalId() != frame', consent)
        self.assertIn('tab->GetVisibility() != content::Visibility::VISIBLE', consent)
        self.assertIn('Run(decision == "allow")', consent)
        self.assertLess(consent.index('ShowPhoneSiteDialog'), consent.index('OnCheckDownloadAllowedComplete'))

    def test_pdfkit_never_writes_private_documents(self):
        source = (NATIVE / 'phone_pdf.cc').read_text().split('void Intercept(', 1)[1]
        self.assertIn('if (embedded || contents->GetBrowserContext()->IsOffTheRecord())\n    return;', source)
        self.assertLess(source.index('IsOffTheRecord()'), source.index('Decoder::InterceptOnNetworkService'))

    def test_renderer_zoom_updates_new_and_existing_mobile_pages(self):
        additions = '\n'.join(line[1:] for line in PATCH.splitlines()
                              if line.startswith('+') and not line.startswith('+++'))
        start = additions.index('void UpdatePhoneRendererZoom(bool enabled) {')
        update = additions[start:additions.index('\n}', start) + 2]
        begin = additions.index('  if (params->phone_force_zoom.has_value())')
        dispatch = additions[begin:additions.index('\n', additions.index('\n', begin) + 1)]
        run_cpp(r"""
#include <atomic>
#include <cassert>
#include <optional>
#include <vector>
namespace blink {
std::atomic_bool g_ohos_phone_force_zoom{false};
struct WebViewImpl {
  bool attached = true;
  bool viewport_enabled = true;
  bool force = g_ohos_phone_force_zoom.load();
  int touches = 0;
  static auto& AllInstances() {
    static std::vector<WebViewImpl*> views;
    return views;
  }
  bool GetPage() const { return attached; }
  WebViewImpl& GetWebPreferences() { return *this; }
  void SetIgnoreViewportTagScaleLimits(bool flag) { force = flag; ++touches; }
};
""" + update + r"""
}
struct DynamicParams { std::optional<bool> phone_force_zoom; };
void deliver(const DynamicParams* params) {
""" + dispatch + r"""
}
int main() {
  using blink::WebViewImpl;
  WebViewImpl page, detached{false}, fixed{true, false};
  WebViewImpl::AllInstances() = {&page, &detached, &fixed};
  DynamicParams on{true}, off{false}, in_process{std::nullopt};
  deliver(&on);
  deliver(&on);
  deliver(&in_process);
  assert(page.force && page.touches == 1);
  WebViewImpl added;
  assert(added.force);
  WebViewImpl::AllInstances().push_back(&added);
  deliver(&off);
  assert(!added.force && added.touches == 1);
  assert(!page.force && page.touches == 2);
  assert(!detached.touches && !fixed.touches);
}
""")
