// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef CHROME_BROWSER_PHONE_WEBUI_POLICY_H_
#define CHROME_BROWSER_PHONE_WEBUI_POLICY_H_

#include <string_view>

namespace base {
class FilePath;
}

namespace content {
class WebContents;
class NavigationThrottleRegistry;
}

namespace chrome::phone_webui {

// Only these chrome:// destinations can be shown as WebUI browser tabs.
// The directory and omnibox still respect Chromium's per-profile availability
// and the internal-debug-pages switch. Do not promote a new desktop WebUI to
// a mobile entry point just because Chromium registered it.
constexpr bool IsPageHost(std::string_view host) {
  if (host.ends_with("-internals")) {
    return host != "extensions-internals";
  }
  constexpr std::string_view pages[] = {
      "about",         "accessibility", "chrome-urls",     "components",
      "crashes",       "credits",       "device-log",      "dino",
      "discards",      "flags",         "gpu",             "histograms",
      "internals",     "interstitials", "local-state",     "management",
      "media-engagement",
      "net-export",    "network-errors", "policy",         "predictors",
      "safe-browsing", "sandbox",       "site-engagement", "system",
      "terms",         "traces",        "tracing",         "ukm",
      "user-actions",  "version",       "webrtc-logs",
  };
  for (auto page : pages) {
    if (page == host) {
      return true;
    }
  }
  return false;
}

// Keep Chromium's own error, connection help and protection flows working
// even though they are not standalone pages in the mobile directory.
constexpr bool IsNavigationHost(std::string_view host) {
  return IsPageHost(host) || host == "debug-webuis-disabled" ||
         host == "network-error" || host == "connection-help" ||
         host == "connection-monitoring-detected" || host == "reset-password";
}

// These are handled by PhoneLayout.nativeAddress, never by desktop WebUI.
constexpr bool IsNativeHost(std::string_view host) {
  return host == "settings" || host == "help" || host == "password-manager" ||
         host == "history" || host == "bookmarks" || host == "downloads" ||
         host == "recent-tabs" || host == "newtab" || host == "new-tab-page" ||
         host == "new-tab-page-third-party";
}

void ShareNetLog(content::WebContents* contents, const base::FilePath& file);
void AddNavigationThrottle(content::NavigationThrottleRegistry& registry);

}  // namespace chrome::phone_webui

#endif  // CHROME_BROWSER_PHONE_WEBUI_POLICY_H_
