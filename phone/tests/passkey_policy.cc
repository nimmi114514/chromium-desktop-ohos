// Run with c++ -std=c++17 -fsyntax-only phone/tests/passkey_policy.cc
#include "../native/phone_passkey_policy.h"

namespace {
using chrome::phone_passkeys::EffectiveProvider;
using chrome::phone_passkeys::Route;
using chrome::phone_passkeys::SelectRoute;

static_assert(EffectiveProvider("", true, true) == "system");
static_assert(EffectiveProvider("", false, true) == "google");
static_assert(EffectiveProvider("", false, false) == "ask");
static_assert(EffectiveProvider("system", false, true) == "ask");
static_assert(EffectiveProvider("google", true, false) == "ask");

// A provider becoming unavailable must not silently send the registration
// to the other store. Ask even if just one other store is left.
static_assert(SelectRoute(true, "system", false, true, false) == Route::kAsk);
static_assert(SelectRoute(true, "google", true, false, false) == Route::kAsk);
static_assert(SelectRoute(true, "google", true, true, true) == Route::kBrowser);
static_assert(SelectRoute(true, "", true, true, false) == Route::kSystem);
static_assert(SelectRoute(true, "ask", true, true, false) == Route::kAsk);
static_assert(SelectRoute(true, "ask", false, true, true) == Route::kAsk);
static_assert(SelectRoute(true, "ask", false, false, true) == Route::kBrowser);

constexpr bool LoginIgnoresSavePreference(std::string_view provider) {
  return SelectRoute(false, provider, true, true, false) == Route::kAsk &&
         SelectRoute(false, provider, true, false, true) == Route::kAsk &&
         SelectRoute(false, provider, true, false, false) == Route::kSystem &&
         SelectRoute(false, provider, false, true, false) == Route::kBrowser &&
         SelectRoute(false, provider, false, false, true) == Route::kBrowser;
}
static_assert(LoginIgnoresSavePreference(""));
static_assert(LoginIgnoresSavePreference("system"));
static_assert(LoginIgnoresSavePreference("google"));
static_assert(LoginIgnoresSavePreference("ask"));
}  // namespace
