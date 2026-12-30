"""Check the native PDF toolbar command independently of the ArkUI menu."""
from pathlib import Path
import subprocess
import tempfile
import unittest

NATIVE = Path(__file__).parents[1] / 'native'
PDF = (NATIVE / 'phone_pdf.cc').read_text()
COMMANDS = (NATIVE / 'phone-ui.patch').read_text()


class PdfDownloadTest(unittest.TestCase):
    def test_only_current_completed_regular_preview_can_be_saved(self):
        # Run the actual dispatch and document guards. Two valid IDs stand in
        # for a same-URL reload or a tab switch after the menu has opened.
        dispatch = PDF[PDF.index('\nbool Save(BrowserWindowInterface*'):
                       PDF.index('}  // namespace chrome::phone_pdf')]
        guard = PDF[PDF.index('    if (!contents_ || !writer_'):
                    PDF.index('    auto* context = contents_->GetBrowserContext();')]
        source = r"""
#include <cassert>
#include <string>

struct BrowserWindowInterface {};
namespace base {
struct Uuid {
  std::string value;
  static Uuid ParseLowercase(std::string value) { return {value}; }
  bool is_valid() const { return value == "first" || value == "second"; }
};
}
namespace content {
struct WebContents {
  bool private_context = false;
  void* current = nullptr;
  WebContents* GetBrowserContext() { return this; }
  bool IsOffTheRecord() { return private_context; }
  WebContents& GetPrimaryPage() { return *this; }
  void* GetUserData(const char*) { return current; }
};
}
struct Document {
  static inline const char kKey = 0;
  bool contents_ = true, writer_ = true;
  std::string state_ = "first";
  struct Url {
    bool web = true;
    bool SchemeIsHTTPOrHTTPS() const { return web; }
  } url_;
  bool Save(BrowserWindowInterface*, const std::string& preview_id) {
""" + guard + r"""
    return true;
  }
};
""" + dispatch + r"""
int main() {
  BrowserWindowInterface browser;
  content::WebContents page;
  Document doc;
  auto save = [&](std::string id) { return Save(&browser, &page, id); };
  assert(!save("first"));
  page.current = &doc;
  assert(save("first"));
  assert(!save("second"));
  assert(!save("../arbitrary.pdf"));
  doc.state_ = "second";
  assert(!save("first"));
  assert(save("second"));
  page.private_context = true;
  assert(!save("second"));
  page.private_context = false;
  doc.url_.web = false;
  assert(!save("second"));
  doc.url_.web = true;
  for (auto state : {"loading", "error", ""}) {
    doc.state_ = state;
    assert(!save(state));
  }
  doc.state_ = "second";
  doc.writer_ = false;
  assert(!save("second"));
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / 'check'
            subprocess.run(['c++', '-std=c++20', '-x', 'c++', '-', '-o', exe],
                           input=source, text=True, check=True)
            subprocess.run([exe], check=True)

    def test_toolbar_download_uses_policy_and_cached_pdf_not_html(self):
        self.assertIn('!CanSavePage(browser) || !phone_pdf::Save(browser, contents, value)', COMMANDS)
        self.assertIn('phone_pdf::State(contents).empty()', COMMANDS)
        self.assertIn('!phone_pdf::State(page.get()).empty()', COMMANDS)
        save = PDF[PDF.index('  bool Save(BrowserWindowInterface*'):
                   PDF.index('    manager->DownloadUrl(')]
        self.assertIn('CreateDownloadForWebContentsMainFrame(', save)
        self.assertIn('DownloadSource::TOOLBAR_MENU', save)
        self.assertIn('set_url_loader_factory(factory->Clone())', save)
        self.assertIn('CreateFileURLLoaderFactory(', save)
        self.assertIn('net::FilePathToFileURL(path_)', save)
        self.assertIn('filename.ReplaceExtension(FILE_PATH_LITERAL("pdf"))', save)
        self.assertNotIn('set_file_path(', save)
        self.assertNotIn('set_require_safety_checks(false)', save)
