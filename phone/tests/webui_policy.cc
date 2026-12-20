// Run with c++ -std=c++20 -fsyntax-only phone/tests/webui_policy.cc
#include "../native/phone_webui_policy.h"

namespace {
using chrome::phone_webui::IsNativeHost;
using chrome::phone_webui::IsPageHost;
using chrome::phone_webui::IsNavigationHost;

constexpr bool CheckMobileDestinations() {
  for (auto name : {"extensions", "extensions-internals", "apps", "app-settings",
                    "extensions-zero-state", "whats-new", "print", "profile-picker",
                    "tab-search.top-chrome", "webui-browser", "unknown"}) {
    if (IsNavigationHost(name) || IsNativeHost(name))
      return false;
  }
  for (auto name : {"history", "bookmarks", "settings", "help", "downloads",
                    "recent-tabs", "password-manager", "new-tab-page",
                    "new-tab-page-third-party", "newtab"}) {
    if (IsNavigationHost(name) || !IsNativeHost(name))
      return false;
  }
  for (auto name : {"chrome-urls", "version", "flags", "credits", "discards",
                    "gpu", "sync-internals", "password-manager-internals",
                    "management", "net-export", "histograms", "dino", "policy"}) {
    if (!IsPageHost(name) || IsNativeHost(name))
      return false;
  }
  for (auto name : {"debug-webuis-disabled", "connection-help", "network-error",
                    "connection-monitoring-detected", "reset-password"}) {
    if (!IsNavigationHost(name) || IsPageHost(name) || IsNativeHost(name))
      return false;
  }
  return true;
}

static_assert(CheckMobileDestinations());
}  // namespace
