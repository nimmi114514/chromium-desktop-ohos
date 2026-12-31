// Run with node --test phone/tests/user_agent.mjs (Node 22.13+).
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const nativePatch = readFileSync(new URL('../native/phone-ui.patch', import.meta.url), 'utf8');
const source = read('PhoneUserAgent') + '\n' + read('PhonePrivateTab').replace(/^import .+;$/gm, '');
const load = new Function('deviceInfo', 'webview',
  stripTypeScriptTypes(source.replace(/^export /gm, '')) +
  '\nreturn { PhonePrivateTab, PrivateUserAgents, PHONE_COMPAT_HOSTS };');
const original = 'Mozilla/5.0 (Phone; OpenHarmony 6.0) AppleWebKit/537.36 (KHTML, like Gecko) ' +
  'Chrome/132.0.12.34 Safari/537.36 ArkWeb/6.0.0.125 Mobile';

test('mobile and compatibility UAs retain the actual engine and platform', () => {
  const { PrivateUserAgents, PHONE_COMPAT_HOSTS } = load({}, {});
  const ua = new PrivateUserAgents(original, '7.0');
  assert.match(ua.mobile, /\(Phone; OpenHarmony 7\.0\).*Chrome\/132\.0\.0\.0 Mobile .*ArkWeb\/6\.0\.0\.125/);
  assert.doesNotMatch(ua.mobile, /Android|HuaweiBrowser|ArkWebCompat/);
  assert.equal(ua.compatible.replace('; Android 10', ''), ua.mobile);
  assert.equal(ua.desktop, 'Mozilla/5.0 (X11; Linux aarch64) AppleWebKit/537.36 (KHTML, like Gecko) ' +
    'Chrome/132.0.0.0 Safari/537.36');
  assert.doesNotMatch(ua.desktop, /Phone|Mobile|Android|OpenHarmony|ArkWeb/);
  assert.ok(PHONE_COMPAT_HOSTS.includes('www.google.com'));
  assert.ok(PHONE_COMPAT_HOSTS.includes('www.baidu.com'));
  assert.ok(PHONE_COMPAT_HOSTS.every(host => /^[a-z0-9.-]+$/.test(host)));
  assert.ok(!PHONE_COMPAT_HOSTS.includes('accounts.google.com'));
});

test('a missing system ArkWeb version uses just the mobile compatibility token', () => {
  const { PrivateUserAgents } = load({}, {});
  const ua = new PrivateUserAgents(original.replace(' ArkWeb/6.0.0.125', ''), '7.0');
  assert.match(ua.mobile, /Chrome\/132\.0\.0\.0 Mobile Safari\/537\.36 ArkWebCompat$/);
  assert.doesNotMatch(ua.mobile, /Android|HuaweiBrowser|ArkWeb\//);
  assert.equal(ua.compatible.replace('; Android 10', ''), ua.mobile);
  assert.doesNotMatch(ua.desktop, /ArkWeb/);
});

test('both desktop site implementations use the desktop HAP platform and keep the engine version', () => {
  const shell = readFileSync(new URL('../../web_engine/src/main/ets/utils/CmdArgsHelper.ets', import.meta.url), 'utf8');
  const desktop = shell.match(/const DESKTOP_USER_AGENT =\s*'([^']+)'/)[1];
  const engine = desktop.match(/Chrome\/\d+\.0\.0\.0/)[0];
  const { PrivateUserAgents } = load({}, {});
  const ua = new PrivateUserAgents(original.replace('Chrome/132.0.12.34', engine), '7.0');
  assert.equal(ua.desktop, desktop);

  const native = readFileSync(new URL('../native/phone_site_policy.h', import.meta.url), 'utf8');
  assert.match(native, /BuildUserAgentFromOSAndProduct\(\s*"X11; Linux aarch64", embedder_support::GetProductAndVersion\(\)\)/);
  assert.match(native, /hints\.architecture = "arm";/);
  assert.match(native, /hints\.bitness = "64";/);
});

test('mobile UA and client hints retain the OpenHarmony platform', () => {
  const ua = nativePatch.split('+++ b/components/embedder_support/user_agent_utils.cc')[1]
    .split('\n--- a/')[0].replace(/^\+/gm, '');
  assert.match(ua, /"Phone; OpenHarmony " \+ version, product \+ " Mobile"/);
  assert.match(ua, /GetMobileBitForUAMetadata\(\)[^}]+HasSwitch\("ohos-phone-ui"\)\)\s*return true;/);
  assert.match(ua, /GetPlatformForUAMetadata\(\)[^}]+HasSwitch\("ohos-phone-ui"\)\)\s*return "OpenHarmony";/);
});

test('a cross-site subframe uses the committed desktop choice of its local root', () => {
  const start = nativePatch.indexOf('bool RenderFrameImpl::ShouldUseUserAgentOverride()');
  assert.notEqual(start, -1);
  const frame = nativePatch.slice(start, nativePatch.indexOf('\n--- a/', start))
    .split('\n').filter(line => !line.startsWith('-')).map(line => line.slice(1)).join('\n');
  assert.match(frame, /root->IsWebRemoteFrame\(\) && frame_ &&\s*.*HasSwitch\("ohos-phone-ui"\)\) \{\s*root = frame_->LocalRoot\(\);/);
  assert.match(frame, /GetDocumentLoader\(\);\s*DocumentState\* document_state =\s*document_loader \? DocumentState::FromDocumentLoader/);
  assert.doesNotMatch(frame, /GetRendererPreferences|ua_metadata_override/);
});

test('a desktop override is local to one private tab and clearing it restores host rules', () => {
  const hosts = new Map();
  class Controller {
    static getDefaultUserAgent() { return original; }
    static setAppCustomUserAgent(value) { Controller.mobile = value; }
    static setUserAgentForHosts(value, names) { names.forEach(name => hosts.set(name, value)); }
    metadata = new Map();
    getUserAgentMetadata() {
      return {getBrandVersionList: () => ['Chromium'], setPlatform(v) { this.platform = v; },
        setMobile(v) { this.mobile = v; }, setFormFactors() {}, setPlatformVersion() {},
        setModel() {}, setArchitecture(v) { this.architecture = v; }, setBitness(v) { this.bitness = v; }};
    }
    setUserAgentMetadata(agent, metadata) { this.metadata.set(agent, metadata); }
    setCustomUserAgent(value) { this.override = value; }
    effective(host) { return this.override || hosts.get(host) || Controller.mobile; }
  }
  const { PhonePrivateTab } = load({majorVersion: 6, seniorVersion: 1}, {
    WebviewController: Controller, UserAgentFormFactor: {MOBILE: 'Mobile', DESKTOP: 'Desktop'}
  });
  PhonePrivateTab.initializeUserAgents();
  const a = new PhonePrivateTab(1);
  const b = new PhonePrivateTab(2);
  a.configureUserAgent(false);
  b.configureUserAgent(false);
  const domain = 'www.google.com';
  const compat = a.controller.effective(domain);
  assert.match(compat, /OpenHarmony 6\.1; Android 10/);
  assert.equal(a.controller.metadata.get(compat).platform, 'OpenHarmony');
  assert.equal(a.controller.metadata.get(compat).mobile, true);
  assert.equal(a.controller.metadata.get(compat).architecture, '');
  assert.equal(a.controller.metadata.get(compat).bitness, '');
  assert.equal(a.controller.effective(domain + '.example.org'), Controller.mobile);
  a.configureUserAgent(true);
  const desktop = a.controller.metadata.get(a.controller.effective(domain));
  assert.equal(desktop.mobile, false);
  assert.equal(desktop.platform, 'Linux');
  assert.equal(desktop.architecture, 'arm');
  assert.equal(desktop.bitness, '64');
  assert.equal(b.controller.effective(domain), compat);
  a.configureUserAgent(false);
  assert.equal(a.controller.effective(domain), compat);
  assert.equal(a.controller.effective('m.youtube.com'), Controller.mobile);
  assert.equal(a.controller.metadata.get(Controller.mobile).architecture, '');
  assert.equal(a.controller.metadata.get(Controller.mobile).bitness, '');
});

test('Android sw600dp viewport follows the display independently of desktop site mode', () => {
  const section = nativePatch.split('+++ b/content/browser/web_contents/web_contents_impl.cc')[1]
    .split('\n--- ')[0].replace(/^\+/gm, '');
  assert.match(section, /kTabletMinWidthDp = 600;/);
  assert.match(section, /std::min\(pixels.width\(\), pixels.height\(\)\) >=\s*kTabletMinWidthDp \* scale/);
  assert.match(section, /prefs.viewport_meta_enabled = !desktop;/);
  assert.match(section, /prefs.viewport_style = OhosPhoneViewportStyle\(main_frame\);/);
  assert.match(section, /if \(web_ui\)\s*prefs.viewport_style = blink::mojom::ViewportStyle::kDefault;/);
  const resize = section.slice(section.indexOf('// Folding changes'));
  assert.doesNotMatch(resize, /!web_preferences_->viewport_meta_enabled/);
  assert.match(resize, /!GetLastCommittedURL\(\).SchemeIs\(kChromeUIScheme\)/);
  assert.match(resize, /viewport_style != OhosPhoneViewportStyle\(rfh\)\) \{\s*OnWebPreferencesChanged\(\);/);
});

test('regular tabs provision desktop UA once and select it per navigation like Android', () => {
  const policy = readFileSync(new URL('../native/phone_site_policy.h', import.meta.url), 'utf8');
  const attach = policy.slice(policy.indexOf('static void Attach'), policy.indexOf('void DidStartNavigation'));
  const start = policy.slice(policy.indexOf('void DidStartNavigation'), policy.indexOf('void DidFinishNavigation'));
  assert.match(attach, /HasSwitch\("ohos-phone-ui"\)[\s\S]*SetUserAgentOverride\(DesktopAgent\(\), false\)/);
  assert.doesNotMatch(start, /SetUserAgentOverride\(/);
  assert.match(start, /!handle->IsRendererInitiated\(\) \|\| !handle->IsInOutermostMainFrame\(\) \|\|\s*handle->IsSameDocument\(\)/);
  assert.match(start, /handle->SetIsOverridingUserAgent\(UseDesktop\(web_contents\(\), handle->GetURL\(\)\)\)/);
  assert.match(policy, /if \(desktop == current\)\s*return Controller::UA_OVERRIDE_INHERIT;\s*return desktop \? Controller::UA_OVERRIDE_TRUE : Controller::UA_OVERRIDE_FALSE;/);
  const controller = nativePatch.split('+++ b/content/browser/renderer_host/navigation_controller_impl.cc')[1];
  assert.match(controller, /!params.is_renderer_initiated && node->IsOutermostMainFrame\(\) &&\s*\+\s*option == UA_OVERRIDE_INHERIT/);
  assert.match(controller, /CalculateUserAgentOverrideOption\(params.url\)[\s\S]*ShouldOverrideUserAgentInNextNavigation\(option\)/);
  assert.match(nativePatch, /phone_sites::SwitchUserAgent\(contents, desktop\)/);
  assert.match(policy, /entry->SetIsOverridingUserAgent\(desktop\);\s*contents->NotifyPreferencesChanged\(\);\s*controller.LoadOriginalRequestURL\(\);/);
});
