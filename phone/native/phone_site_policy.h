// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef CHROME_BROWSER_PHONE_SITE_POLICY_H_
#define CHROME_BROWSER_PHONE_SITE_POLICY_H_

#include "base/command_line.h"
#include "chrome/browser/content_settings/host_content_settings_map_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "components/content_settings/core/browser/host_content_settings_map.h"
#include "components/embedder_support/user_agent_utils.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_entry.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/phone_navigation_policy.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "ui/gfx/geometry/rect.h"

namespace phone_sites {

inline constexpr char kNarrowWindow[] = "desktop_site.window_setting";
inline constexpr auto kDesktop = ContentSettingsType::REQUEST_DESKTOP_SITE;

inline ContentSettingsPattern DesktopPattern(const ContentSettingsPattern& host,
                                             bool include_subdomains) {
  if (include_subdomains) {
    auto domain = ContentSettingsPattern::ToDomainWildcardPattern(host);
    if (domain.IsValid()) {
      return domain;
    }
  }
  return ContentSettingsPattern::ToHostOnlyPattern(host);
}

// Match Android DesktopSiteUtils. A toolbar choice applies to the registrable
// domain (or an exact IP/localhost), replacing any more specific host rule.
inline bool SetDesktop(Profile* profile, const GURL& url, bool desktop) {
  auto* map = HostContentSettingsMapFactory::GetForProfile(profile);
  content_settings::SettingInfo info;
  map->GetContentSetting(url, url, kDesktop, &info);
  if (!url.SchemeIsHTTPOrHTTPS() ||
      info.source != content_settings::SettingSource::kUser) {
    return false;
  }
  const auto host = ContentSettingsPattern::FromString(url.host());
  if (!host.IsValid() || host.MatchesAllHosts()) {
    return false;
  }
  const auto domain = DesktopPattern(host, true);
  const auto any = ContentSettingsPattern::Wildcard();
  if (host != domain) {
    map->SetContentSettingCustomScope(host, any, kDesktop, CONTENT_SETTING_DEFAULT);
  }
  ContentSetting value = desktop ? CONTENT_SETTING_ALLOW : CONTENT_SETTING_BLOCK;
  if (map->GetDefaultContentSetting(kDesktop, nullptr) == value &&
      !profile->GetPrefs()->GetBoolean(kNarrowWindow) &&
      !profile->IsOffTheRecord()) {
    value = CONTENT_SETTING_DEFAULT;
  }
  map->SetContentSettingCustomScope(domain, any, kDesktop, value);
  return true;
}

inline blink::UserAgentOverride DesktopAgent() {
  blink::UserAgentOverride agent;
  agent.ua_string_override = embedder_support::BuildUserAgentFromOSAndProduct(
      "X11; Linux aarch64", embedder_support::GetProductAndVersion());
  auto hints = embedder_support::GetUserAgentMetadata();
  hints.platform = "Linux";
  hints.mobile = false;
  hints.model.clear();
  hints.architecture = "arm";
  hints.bitness = "64";
  hints.platform_version.clear();
  hints.form_factors = {"Desktop"};
  agent.ua_metadata_override = std::move(hints);
  return agent;
}

// Android's TabImpl and navigation observer both resolve the site setting.
// Keep the same decision for toolbar loads, links and restored entries.
inline bool UseDesktop(content::WebContents* contents, const GURL& url) {
  if (!url.SchemeIsHTTPOrHTTPS())
    return false;
  auto* profile = Profile::FromBrowserContext(contents->GetBrowserContext());
  auto* map = HostContentSettingsMapFactory::GetForProfile(profile);
  content_settings::SettingInfo info;
  if (map->GetContentSetting(url, url, kDesktop, &info) != CONTENT_SETTING_ALLOW)
    return false;
  if (!info.primary_pattern.MatchesAllHosts() ||
      !profile->GetPrefs()->GetBoolean(kNarrowWindow))
    return true;
  const int width = contents->GetContainerBounds().width();
  return width <= 0 || width >= 600;
}

inline void SwitchUserAgent(content::WebContents* contents, bool desktop) {
  auto& controller = contents->GetController();
  auto* entry = controller.GetLastCommittedEntry();
  if (!entry || entry->IsInitialEntry() ||
      entry->GetIsOverridingUserAgent() == desktop)
    return;
  entry->SetIsOverridingUserAgent(desktop);
  contents->NotifyPreferencesChanged();
  controller.LoadOriginalRequestURL();
}

class Navigation final : public content::PhoneNavigationPolicy,
                         public content::WebContentsObserver {
 public:
  explicit Navigation(content::WebContents* contents)
      : content::WebContentsObserver(contents) {}

  static void Attach(content::WebContents* contents) {
    if (base::CommandLine::ForCurrentProcess()->HasSwitch("ohos-phone-ui")) {
      // Like Android TabImpl, provision the desktop value once. Each
      // navigation selects it or the default mobile UA with its entry flag.
      contents->SetUserAgentOverride(DesktopAgent(), false);
      contents->SetUserData(&kKey, std::make_unique<Navigation>(contents));
    }
  }

  content::NavigationController::UserAgentOverrideOption
  CalculateUserAgentOverrideOption(const GURL& url) override {
    using Controller = content::NavigationController;
    const auto* entry = web_contents()->GetController().GetLastCommittedEntry();
    const bool current = entry && entry->GetIsOverridingUserAgent();
    const bool desktop = UseDesktop(web_contents(), url);
    if (desktop == current)
      return Controller::UA_OVERRIDE_INHERIT;
    return desktop ? Controller::UA_OVERRIDE_TRUE : Controller::UA_OVERRIDE_FALSE;
  }

  void DidStartNavigation(content::NavigationHandle* handle) override {
    // Browser loads already selected their option before creating the entry.
    if (!handle->IsRendererInitiated() || !handle->IsInOutermostMainFrame() ||
        handle->IsSameDocument() || !handle->GetURL().SchemeIsHTTPOrHTTPS()) {
      return;
    }
    handle->SetIsOverridingUserAgent(UseDesktop(web_contents(), handle->GetURL()));
  }

  void DidFinishNavigation(content::NavigationHandle* handle) override {
    if (handle->HasCommitted() && handle->IsInPrimaryMainFrame() &&
        !handle->IsSameDocument()) {
      const auto* entry = web_contents()->GetController().GetLastCommittedEntry();
      const bool desktop = entry && entry->GetIsOverridingUserAgent();
      if (desktop != last_desktop_) {
        last_desktop_ = desktop;
        web_contents()->OnWebPreferencesChanged();
      }
    }
  }

 private:
  bool last_desktop_ = false;
};

}  // namespace phone_sites

#endif  // CHROME_BROWSER_PHONE_SITE_POLICY_H_
