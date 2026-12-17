// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef CHROME_BROWSER_UI_OHOS_PHONE_PASSKEY_POLICY_H_
#define CHROME_BROWSER_UI_OHOS_PHONE_PASSKEY_POLICY_H_

#include <string_view>

namespace chrome::phone_passkeys {

inline constexpr char kProviderPref[] = "ohos.phone.passkey_provider";

enum class Route { kSystem, kBrowser, kAsk };

// The empty preference follows this device's capabilities. Do not sync a
// device's permission-dependent default to another device.
constexpr std::string_view EffectiveProvider(std::string_view saved,
                                             bool system,
                                             bool google) {
  if (saved == "ask" || (saved == "system" && system) ||
      (saved == "google" && google)) {
    return saved;
  }
  if (!saved.empty())
    return "ask";  // A previously selected destination has become unavailable.
  return system ? "system" : google ? "google" : "ask";
}

constexpr Route SelectRoute(bool create,
                            std::string_view saved,
                            bool system,
                            bool google,
                            bool external) {
  // Login is never restricted by the user's preference for *new* passkeys.
  if (!create) {
    if (!system)
      return Route::kBrowser;
    return google || external ? Route::kAsk : Route::kSystem;
  }
  if (!system && !google)
    return Route::kBrowser;  // Let Chromium report errors or offer a security key.
  auto provider = EffectiveProvider(saved, system, google);
  if (provider == "system")
    return Route::kSystem;
  if (provider == "google")
    return Route::kBrowser;
  return Route::kAsk;
}

}  // namespace chrome::phone_passkeys

#endif  // CHROME_BROWSER_UI_OHOS_PHONE_PASSKEY_POLICY_H_
