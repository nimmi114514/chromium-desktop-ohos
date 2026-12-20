// Run with node --test phone/tests/user_agent.mjs (Node 22.13+).
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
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
  assert.match(ua.desktop, /X11; Linux x86_64/);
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
        setModel() {}, setArchitecture() {}, setBitness() {}};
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
  assert.equal(a.controller.effective(domain + '.example.org'), Controller.mobile);
  a.configureUserAgent(true);
  assert.equal(a.controller.metadata.get(a.controller.effective(domain)).mobile, false);
  assert.equal(b.controller.effective(domain), compat);
  a.configureUserAgent(false);
  assert.equal(a.controller.effective(domain), compat);
  assert.equal(a.controller.effective('m.youtube.com'), Controller.mobile);
});
