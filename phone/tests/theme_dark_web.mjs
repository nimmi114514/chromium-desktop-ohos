import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
function method(name) {
  const start = source.indexOf('  private ' + name + '(');
  const end = source.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return source.slice(start, end + 4);
}
const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' +
  ['chooseTheme', 'changeDarkWeb', 'syncDarkWebMode', 'darkWebEnabled'].map(method).join('\n') + '\n})'));

function page({ scheme = 'system', enabled = true, editable = true, wanted = false } = {}) {
  const sent = [];
  const p = Object.assign(new Browser(), {
    browserColorScheme: scheme, darkWebWanted: wanted,
    siteSettings: [{ key: 'darkWeb', enabled, editable }],
    send: (...args) => sent.push(args)
  });
  return { p, sent };
}
const setting = on => ['siteSettings', JSON.stringify({ rulesFor: 'darkWeb', darkWeb: on })];

test('the dark web checkbox splits the theme card only while system default is selected', () => {
  const theme = source.slice(source.indexOf("} else if (name === '主题') {"),
    source.indexOf("} else if (name === '无障碍') {"));
  assert.ok(theme.indexOf("label: '系统默认设置'") < theme.indexOf('PreferenceCheckbox('));
  assert.ok(theme.indexOf('PreferenceCheckbox(') < theme.indexOf("label: '浅色'"));
  assert.match(theme, /if \(this\.browserColorScheme === 'system'\) \{[\s\S]*?PreferenceGroup\(\{ card: true \}\) \{\s*PreferenceRadio\(\{ label: '系统默认设置'[\s\S]*?\}\s*if \(this\.siteSettings\.some\(\(item: SiteSetting\) => item\.key === 'darkWeb'\)\) \{\s*PreferenceCheckbox\(\{ label: DARK_WEB_SITES_LABEL,/);
  assert.match(theme, /label: DARK_WEB_SITES_LABEL,\s*checked: this\.darkWebEnabled\(\), available: this\.darkWebEditable\(\),\s*change: \(on: boolean\) => this\.changeDarkWeb\(on\)/);
  assert.match(theme, /PreferenceCheckbox\([\s\S]*?PreferenceGroup\(\{ card: true \}\) \{\s*PreferenceRadio\(\{ label: '浅色'[\s\S]*?PreferenceRadio\(\{ label: '深色'/);
  assert.ok(!theme.includes("preferenceEnabled('darkWeb')"));
  assert.match(source, /PersistentStorage\.persistProp\('phoneDarkWebWanted', false\)/);
  assert.match(source, /@StorageLink\('phoneDarkWebWanted'\) darkWebWanted: boolean = false/);
});

test('toggling while on the system theme writes the site setting and remembers the choice', () => {
  const checked = page({ enabled: true });
  checked.p.preferences = [];
  assert.equal(checked.p.darkWebEnabled(), true);
  assert.equal(page({ enabled: false }).p.darkWebEnabled(), false);
  const { p, sent } = page({ enabled: false });
  p.changeDarkWeb(true);
  assert.deepEqual(sent, [setting(true)]);
  assert.equal(p.darkWebWanted, true);
  const again = page({ enabled: true, wanted: true });
  again.p.changeDarkWeb(true);
  assert.deepEqual(again.sent, []);
  const locked = page({ enabled: false, editable: false });
  locked.p.changeDarkWeb(true);
  assert.deepEqual(locked.sent, []);
  assert.equal(locked.p.darkWebWanted, false);
});

test('explicit light or dark themes disable forced dark pages and remember an enabled choice', () => {
  for (const scheme of ['light', 'dark']) {
    const { p, sent } = page({ enabled: true, wanted: false });
    p.chooseTheme(scheme);
    assert.deepEqual(sent, [['themeSetColorScheme', scheme], setting(false)]);
    assert.equal(p.darkWebWanted, true);
    const off = page({ enabled: false, wanted: true });
    off.p.chooseTheme(scheme);
    assert.deepEqual(off.sent, [['themeSetColorScheme', scheme], setting(false)]);
  }
});

test('returning to the system theme restores only the remembered enabled choice', () => {
  const on = page({ scheme: 'dark', enabled: false, wanted: true });
  on.p.chooseTheme('system');
  assert.deepEqual(on.sent, [['themeSetColorScheme', 'system'], setting(true)]);
  const off = page({ scheme: 'dark', enabled: false, wanted: false });
  off.p.chooseTheme('system');
  assert.deepEqual(off.sent, [['themeSetColorScheme', 'system']]);
  const same = page({ scheme: 'system', enabled: true });
  same.p.chooseTheme('system');
  assert.deepEqual(same.sent, []);
});

test('state updates keep the engine setting cleared whenever the theme is not system', () => {
  const { p, sent } = page({ scheme: 'dark', enabled: true, wanted: false });
  p.syncDarkWebMode();
  assert.deepEqual(sent, [setting(false)]);
  assert.equal(p.darkWebWanted, true);
  const system = page({ scheme: 'system', enabled: true, wanted: false });
  system.p.syncDarkWebMode();
  assert.deepEqual(system.sent, []);
  const clean = page({ scheme: 'light', enabled: false });
  clean.p.syncDarkWebMode();
  assert.deepEqual(clean.sent, []);
  const unknown = page({ scheme: '', enabled: true });
  unknown.p.syncDarkWebMode();
  assert.deepEqual(unknown.sent, []);
});

test('browser state handlers reconcile the stored web-content setting with the theme', () => {
  assert.match(source, /if \(state\.browserColorScheme !== undefined\) \{\s*this\.browserColorScheme = state\.browserColorScheme;\s*this\.syncDarkWebMode\(\);/);
  assert.match(source, /this\.siteSettings = state\.siteSettings;\s*if \(state\.siteZooms\) \{ this\.siteZooms = state\.siteZooms; \}\s*this\.syncDarkWebMode\(\);/);
  assert.ok(!source.includes("this.siteCategory(['darkWeb'])"));
});
