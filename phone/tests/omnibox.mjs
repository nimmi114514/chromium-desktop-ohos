import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const read = file => readFileSync(new URL('../ets/' + file + '.ets', import.meta.url), 'utf8');
const layout = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(read('PhoneLayout'))));
function component(file, names, context = {}) {
  const source = read(file);
  const methods = names.map(name => {
    const start = source.search(new RegExp('^  private (?:async )?' + name + '\\(', 'm'));
    assert.ok(start >= 0, name);
    return source.slice(start, source.indexOf('\n  }', start) + 4);
  });
  return runInNewContext(stripTypeScriptTypes('(class Host {\n' + methods.join('\n') + '\n})'),
    { ...layout, ...context });
}

const Browser = component('PhoneBrowser', ['editAddress', 'navigationReady', 'requestSuggestions',
  'shareOmniboxPage', 'stopEditing', 'openBrowserLink', 'addressHeroId', 'toolbarAtBottom'],
  { settingsPageSpring: { kind: 'page-spring' } });
const Box = component('PhoneOmnibox', ['showingPage', 'showSites', 'pageLabel', 'clipboardEligible',
  'rows', 'change', 'showAttachments', 'iconWidth', 'suggestionHeight', 'clearCompletion', 'completionAllowed',
  'completionSuffix', 'completionFor', 'refreshCompletion', 'syncCompletionOffset', 'queueCompletionOverlay',
  'codePointWidth', 'oneCodePoint', 'firstCodePoint', 'singleAppend', 'qualifyingAppend', 'replacesWholeText',
  'willChange', 'advanceCompletion', 'inputChanged', 'selectionChanged', 'touched', 'blurred', 'pasteStarted',
  'commitCompletionForUser', 'selectCompletion', 'applyCompletionSelection', 'submitCurrent',
  'knownSiteIcon', 'leadingIconModel', 'imageTag', 'tabKey', 'openTabId', 'openSuggestionTab', 'switchToOpenTab'],
  { setTimeout: fn => fn(), clearTimeout: () => {}, MenuPolicy: { DEFAULT: 0, HIDE: 1, SHOW: 2 } });
const version = 'chrome://version/';

function focus(overrides = {}) {
  const sent = [], shares = [], actions = [], animations = [];
  const page = Object.assign(new Browser(), {
    regularTabs:[{id:7}], activeId:7, currentUrl:version, privateMode:false, showStartPage:false,
    library:'', pageVisible:true, suggestions:[{url:'https://stale.test/'}],
    send(...args) { sent.push(args); }, action(...args) { actions.push(args); },
    shareSelection(text) { shares.push(text); }, sharePage() { shares.push('web'); },
    getUIContext() { return { getFocusController: () => ({ clearFocus() {} }),
      animateTo(options, apply) { animations.push(options); apply(); } }; }
  }, overrides);
  page.editAddress();
  const box = Object.assign(new Box(), {
    mounted:true, clipboardTab:7, privateMode:page.privateMode, query:page.address,
    currentUrl:page.currentUrl, home:page.showStartPage, preview:page.searchImage?.jpeg || '',
    suggestions:page.suggestions, sites:[], provider:{google:true, images:true},
    icons:{cached(url) { return ''; }},
    completionX:-1, completionTarget:'', composing:false, composeBase:'', composeFull:false, armedForQuery:'',
    advancingCompletion:false,
    pastePending:false, pasteTimer:-1,
    openTabs:[],
    activateTab(id) { this.activated = id; },
    results:{scrollTo() {}}, focusInput(caret) { this.caret = caret; },
    input:{
      range: undefined,
      caret: {index:0, x:0, y:0},
      setTextSelection(start, end, options) { this.range = {start, end, menuPolicy: options.menuPolicy}; },
      getSelection() { return this.range; },
      getCaretOffset() { return this.caret; }
    },
    suggest(text) { page.address = text; page.requestSuggestions(text); }
  });
  return {page, box, sent, shares, actions, animations};
}

test('touching the address bar on a restored WebUI tab starts empty and fetches local tiles', () => {
  const {box, sent, page, actions} = focus();
  assert.equal(box.query, '');
  assert.equal(box.pageLabel(), 'chrome://version');
  assert.equal(box.showingPage(), true);
  assert.equal(box.clipboardEligible(), true);
  assert.equal(box.showSites(), false);
  assert.equal(box.rows().length, 0);
  assert.deepEqual(sent, [['topsites'], ['suggestFocus', '']]);
  box.sites = [{url:'https://example.test/'}];
  assert.equal(box.showSites(), true);
  box.suggestions = [{url:version}, {url:'https://example.test/'}];
  assert.deepEqual(box.rows(), [{url:'https://example.test/'}]);
  page.openBrowserLink(version);
  assert.deepEqual(actions, [['internalLink', version]]);
});

test('editing uses the canonical current URL and clearing returns to the current-page card', () => {
  for (const currentUrl of [version, 'chrome://flags/#some-flag', 'chrome://gpu/', 'https://example.test/q?q=test']) {
    const {box, sent} = focus({currentUrl});
    box.sites = [{url:'https://example.test/'}];
    box.change(currentUrl, true);
    assert.equal(box.query, currentUrl);
    assert.equal(box.caret, currentUrl.length);
    assert.deepEqual(sent.at(-1), ['suggest', currentUrl]);
    assert.equal(box.showingPage(), false);
    assert.equal(box.clipboardEligible(), false);
    assert.equal(box.showSites(), false);
    box.change('', true);
    assert.equal(box.caret, 0);
    assert.deepEqual(sent.at(-1), ['suggestFocus', '']);
    assert.equal(box.showingPage(), true);
    assert.equal(box.showSites(), true);
    assert.equal(box.clipboardEligible(), true);
  }
});

test('home, file URIs and overlays do not turn into current-page suggestions', () => {
  const home = focus({showStartPage:true, currentUrl:''});
  assert.equal(home.box.showingPage(), false);
  assert.deepEqual(home.sent, [['suggestFocus','']]);
  const recent = focus({library:'最近打开的标签页'});
  assert.equal(recent.box.query, 'chrome://recent-tabs');
  assert.equal(recent.box.showingPage(), false);
  for (const value of ['chrome://newtab/', 'chrome://new-tab-page/', 'chrome://new-tab-page-third-party/',
    'chrome-native://settings', 'chrome-untrusted://example/', 'chrome://version@invalid/',
    'chrome://version:443/', 'about:blank', 'data:text/plain,x', 'file:///test.html', 'javascript:alert(1)']) {
    assert.equal(layout.omniboxPage(value, false), false, value);
  }
});

test('private browsing, restore and image previews do not request regular suggestions or tiles', () => {
  for (const options of [{privateMode:true}, {awaitingRestore:true}, {searchImage:{jpeg:'example'}}]) {
    assert.deepEqual(focus(options).sent, []);
  }
  for (const currentUrl of [version, 'https://example.test/']) {
    const {box} = focus({privateMode:true, currentUrl});
    box.sites = [{url:'https://example.test/'}];
    assert.equal(box.showingPage(), currentUrl !== version);
    assert.equal(box.showSites(), false);
    assert.equal(box.showAttachments(), false);
    assert.equal(box.clipboardEligible(), false);
  }
  const {box} = focus({searchImage:{jpeg:'test'}});
  assert.equal(box.showingPage(), false);
  assert.equal(box.clipboardEligible(), false);
});

test('share uses the internal origin only, retains native web sharing and ignores stale actions', () => {
  for (const [url, expected] of [[version, 'chrome://version'], ['chrome://flags/path?test=1#abc', 'chrome://flags'],
    ['https://example.test/', 'web']]) {
    const {page, shares} = focus({currentUrl:url});
    page.shareOmniboxPage(7, url);
    assert.deepEqual(shares, [expected]);
    assert.equal(page.editing, false);
    page.shareOmniboxPage(7, url);
    assert.equal(shares.length, 1);
  }
  for (const updates of [{activeId:9}, {currentUrl:'chrome://gpu/'}, {pageVisible:false}, {address:'x'},
    {tabSheet:true}, {library:'settings'}, {searchImage:{}}, {privateMode:true}, {showStartPage:true}]) {
    const {page, shares} = focus();
    Object.assign(page, updates);
    page.shareOmniboxPage(7, version);
    assert.deepEqual(shares, []);
  }
});

test('the plus menu uses available image search and split screens use the compact icon column', () => {
  const {box} = focus();
  assert.equal(box.showAttachments(), true);
  box.provider = {google:true, images:false};
  assert.equal(box.showAttachments(), false);
  box.provider = {google:false, images:true};
  assert.equal(box.showAttachments(), false);
  assert.equal(box.iconWidth(), 56);
  box.largeScreen = true;
  assert.equal(box.iconWidth(), 40);
  box.tablet = true;
  assert.equal(box.iconWidth(), 56);
  for (const large of [true, false]) {
    const minimum = large ? 8 : 6;
    for (const width of [120, 260, 320, 350, 412, 504, 640, 880]) {
      assert.equal(layout.omniboxTileGap(width, large, true), minimum);
      const gap = layout.omniboxTileGap(width, large, false);
      assert.ok(gap >= minimum);
      const full = Math.floor((width - 60) / (80 + minimum));
      if (full > 0) { assert.ok(Math.abs(width - 20 - full * (80 + gap) - 40) < 0.001); }
    }
  }
});

test('the keyboard constrains suggestions without shrinking the full-height phone backdrop', () => {
  const {box} = focus();
  box.availableHeight = 640;
  assert.equal(box.suggestionHeight(), 564);
  box.availableHeight -= 310;
  assert.equal(box.suggestionHeight(), 254);
  box.tablet = true;
  assert.equal(box.suggestionHeight(), 250);
  box.availableHeight = 64;
  assert.equal(box.suggestionHeight(), 0);
  const panel = read('PhoneOmnibox').split("}.id('phoneOmniboxPanel')")[1];
  assert.match(panel, /height\(this.tablet \? 'auto' : '100%'\)/);
  assert.match(panel, /backgroundColor\(this.colors.tile\)/);
  const owner = read('PhoneBrowser').split('  focusedAddress() {')[1].split('  private shortcuts()')[0];
  assert.match(owner, /height\('100%'\)\s*\.backgroundColor\(this.fullToolbar\(\) \? Color.Transparent : this.colors.tile\)/);
});

const completionRow = fill => ({ title: fill, detail: '', url: 'https://' + fill.replace(/\/$/, ''), search: false,
  history: false, fill, deletable: false });
const changeOptions = (oldContent, beforeStart, beforeEnd, afterStart, afterEnd) => ({
  oldContent, rangeBefore: {start: beforeStart, end: beforeEnd},
  rangeAfter: {start: afterStart, end: afterEnd}, oldPreviewText: {offset: 0, value: ''}
});

const setCompletion = (box, query, full) => {
  box.query = query;
  box.completion = full.slice(query.length);
  box.completionTarget = full;
  box.armedForQuery = query;
};
const setCaret = (box, index, x) => {
  box.input.caret = {index, x, y:0};
  box.input.range = {start:index, end:index};
};

test('completion candidates skip search rows and keep bare-hostname scheme fills', () => {
  const {box} = focus();
  box.query = 'g';
  box.suggestions = [
    {...completionRow('https://github.com'), fill:'https://github.com', search:true},
    {...completionRow('https://github.com'), fill:'https://github.com'}
  ];
  assert.equal(box.completionFor(box.rows()), 'ithub.com');
  box.query = 'gi';
  assert.equal(box.completionFor(box.rows()), 'thub.com');
  box.query = 'h';
  assert.equal(box.completionFor(box.rows()), 'ttps://github.com');
  box.query = 'x';
  assert.equal(box.completionFor(box.rows()), '');
  box.suggestions = [completionRow('baidu.com/')];
  box.query = 'bai';
  assert.equal(box.completionFor(box.rows()), 'du.com/');
  box.query = 'BAI';
  assert.equal(box.completionFor(box.rows()), 'du.com/');
  box.query = 'bai ';
  assert.equal(box.completionFor(box.rows()), '');
  box.suggestions = [{...completionRow('baidu-search.com'), search:true}];
  box.query = 'bai';
  assert.equal(box.completionFor(box.rows()), '');
});

test('completion eligibility requires an armed editable query', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = 'bai';
  box.armedForQuery = 'bai';
  assert.equal(box.completionAllowed(), true);
  box.tablet = true;
  assert.equal(box.completionAllowed(), false);
  box.tablet = false;
  box.privateMode = true;
  assert.equal(box.completionAllowed(), false);
  box.privateMode = false;
  box.preview = 'x';
  assert.equal(box.completionAllowed(), false);
  box.preview = '';
  box.composing = true;
  assert.equal(box.completionAllowed(), false);
  box.composing = false;
  box.armedForQuery = 'other';
  assert.equal(box.completionAllowed(), false);
  box.armedForQuery = 'bai';
  box.query = '';
  assert.equal(box.completionAllowed(), false);
  box.query = 'bai';
  box.mounted = false;
  assert.equal(box.completionAllowed(), false);
});

test('completion is a caret-anchored overlay and leaves the native query untouched', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = 'bai';
  box.armedForQuery = 'bai';
  setCaret(box, 3, 125);
  box.suggestions = [completionRow('baidu.com/')];
  box.refreshCompletion();
  assert.equal(box.query, 'bai');
  assert.equal(box.completion, 'du.com/');
  assert.equal(box.completionTarget, 'baidu.com/');
  assert.equal(box.completionX, 125);
  assert.deepEqual(box.input.range, {start:3, end:3});
  setCaret(box, 3, 77);
  box.syncCompletionOffset();
  assert.equal(box.completionX, 77);
  setCaret(box, 2, 66);
  box.syncCompletionOffset();
  assert.equal(box.completionX, 77);
});

test('clicking the pseudo selection turns it into a native selection', () => {
  const {box, sent} = focus();
  box.mounted = true;
  setCompletion(box, 'g', 'github.com');
  box.selectCompletion();
  assert.equal(box.query, 'github.com');
  assert.equal(box.completion, '');
  assert.equal(box.completionTarget, '');
  assert.equal(box.armedForQuery, '');
  assert.deepEqual(box.input.range, {start:1, end:10, menuPolicy:2});
  assert.deepEqual(sent.at(-1), ['suggest', 'github.com']);
});

test('moving the caret before completion arrives disarms pending suggestions', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = 'b';
  box.armedForQuery = 'b';
  setCaret(box, 0, 5);
  box.selectionChanged(0, 0);
  assert.equal(box.armedForQuery, '');
  box.armedForQuery = 'b';
  box.selectionChanged(1, 1);
  assert.equal(box.armedForQuery, 'b');
});
test('typing the first completion character advances the overlay without replacing native input', () => {
  const {box, sent} = focus();
  box.mounted = true;
  setCompletion(box, 'g', 'github.com');
  setCaret(box, 2, 48);
  box.inputChanged('gi', undefined, changeOptions('g', 1, 1, 1, 2));
  assert.equal(box.query, 'gi');
  assert.equal(box.completion, 'thub.com');
  assert.equal(box.completionTarget, 'github.com');
  assert.equal(box.completionX, 48);
  assert.deepEqual(box.input.range, {start:2, end:2});
  assert.deepEqual(sent.at(-1), ['suggest', 'gi']);
  setCaret(box, 3, 72);
  box.inputChanged('git', undefined, changeOptions('gi', 2, 2, 2, 3));
  assert.equal(box.query, 'git');
  assert.equal(box.completion, 'hub.com');
  assert.equal(box.completionX, 72);
  assert.deepEqual(box.input.range, {start:3, end:3});
});

test('completion advancement handles one code point and finishes the suffix', () => {
  const {box} = focus();
  box.mounted = true;
  setCompletion(box, 'a', 'a😀x');
  setCaret(box, 3, 60);
  box.inputChanged('a😀', undefined, changeOptions('a', 1, 1, 1, 3));
  assert.equal(box.query, 'a😀');
  assert.equal(box.completion, 'x');
  assert.equal(box.completionTarget, 'a😀x');
  assert.equal(box.completionX, 60);
  setCaret(box, 4, 84);
  box.inputChanged('a😀x', undefined, changeOptions('a😀', 3, 3, 3, 4));
  assert.equal(box.query, 'a😀x');
  assert.equal(box.completion, '');
  assert.equal(box.completionTarget, '');
  assert.equal(box.armedForQuery, '');
});

test('completion text is display only and submit accepts it', () => {
  const {box, sent} = focus();
  box.mounted = true;
  setCompletion(box, 'bai', 'baidu.com/');
  const before = sent.length;
  box.inputChanged('bai');
  assert.equal(box.query, 'bai');
  assert.equal(box.completion, 'du.com/');
  assert.equal(sent.length, before);
  box.inputChanged('b', undefined, changeOptions('bai', 0, 3, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.completion, '');
  assert.equal(box.armedForQuery, 'b');
  assert.deepEqual(sent.at(-1), ['suggest', 'b']);
  const accepted = [];
  let submits = 0;
  box.accept = text => accepted.push(text);
  box.submit = () => { submits += 1; };
  setCompletion(box, 'bai', 'baidu.com/');
  box.submitCurrent();
  assert.deepEqual(accepted, ['baidu.com/']);
  assert.equal(submits, 0);
  box.query = 'hello';
  box.completion = '';
  box.completionTarget = '';
  box.submitCurrent();
  assert.equal(submits, 1);
  setCompletion(box, 'bai', 'baidu.com/');
  box.inputChanged('bai', {offset:0, value:'pin'});
  assert.equal(box.composing, true);
  assert.equal(box.completion, '');
  box.inputChanged('bai');
  assert.equal(box.composing, false);
});

test('inline completion arms only for one appended or whole-replaced codepoint', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = '';
  box.completion = '';
  box.completionTarget = '';
  box.armedForQuery = '';
  box.inputChanged('b', undefined, changeOptions('', 0, 0, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, 'b');
  box.suggestions = [{...completionRow('baidu-search.com'), search:true}, completionRow('baidu.com/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'aidu.com/');
  box.inputChanged('ba', undefined, changeOptions('b', 1, 1, 1, 2));
  assert.equal(box.query, 'ba');
  assert.equal(box.completion, 'idu.com/');
  assert.equal(box.armedForQuery, 'ba');
  box.query = '';
  box.completion = '';
  box.completionTarget = '';
  box.armedForQuery = '';
  box.inputChanged('ba', undefined, changeOptions('', 0, 0, 0, 2));
  assert.equal(box.query, 'ba');
  assert.equal(box.armedForQuery, '');
  box.query = 'ba';
  box.completion = '';
  box.completionTarget = '';
  box.armedForQuery = '';
  box.inputChanged('b', undefined, changeOptions('ba', 1, 2, 1, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, '');
  box.query = 'bai';
  box.completion = '';
  box.completionTarget = '';
  box.armedForQuery = '';
  box.inputChanged('bXai', undefined, changeOptions('bai', 1, 1, 1, 2));
  assert.equal(box.query, 'bXai');
  assert.equal(box.armedForQuery, '');
  box.query = '';
  box.completion = '';
  box.completionTarget = '';
  box.armedForQuery = '';
  box.pastePending = true;
  box.inputChanged('b', undefined, changeOptions('', 0, 0, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, '');
  box.pastePending = false;
  const whole = 'https://example.test/';
  box.query = whole;
  box.completion = '';
  box.completionTarget = '';
  box.armedForQuery = '';
  box.inputChanged('b', undefined, changeOptions(whole, 0, whole.length, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, 'b');
});

test('Backspace dismisses completion before deleting typed text', () => {
  const {box} = focus();
  box.mounted = true;
  setCompletion(box, 'g', 'github.com');
  const allowed = box.willChange({content:'', options:changeOptions('g', 0, 1, 0, 0)});
  assert.equal(allowed, false);
  assert.equal(box.query, 'g');
  assert.equal(box.completion, '');
  assert.equal(box.armedForQuery, '');
  for (const [info, state] of [
    [{content:'gi', options:changeOptions('g', 1, 1, 1, 2)}, {}],
    [{content:'', previewText:{offset:0, value:'i'}, options:changeOptions('g', 0, 1, 0, 0)}, {}],
    [{content:'', options:changeOptions('g', 0, 1, 0, 0)}, {pastePending:true}],
    [{content:'', options:changeOptions('g', 0, 1, 0, 0)}, {composing:true}],
    [{content:'', options:changeOptions('github.com', 0, 1, 0, 0)}, {}]
  ]) {
    const fresh = focus();
    fresh.box.mounted = true;
    setCompletion(fresh.box, 'g', 'github.com');
    Object.assign(fresh.box, state);
    assert.equal(fresh.box.willChange(info), true);
    assert.equal(fresh.box.completion, 'ithub.com');
  }
});

test('touch or selection commits completion; collapsed caret handling respects typing', () => {
  for (const action of ['touch', 'selection']) {
    const {box, sent} = focus();
    box.mounted = true;
    setCompletion(box, 'bai', 'baidu.com/');
    if (action === 'touch') { box.touched(); } else { box.selectionChanged(0, 2); }
    assert.equal(box.query, 'baidu.com/');
    assert.equal(box.completion, '');
    assert.equal(box.completionTarget, '');
    assert.equal(box.armedForQuery, '');
    assert.deepEqual(sent.at(-1), ['suggest', 'baidu.com/']);
  }
  const programmatic = focus();
  programmatic.box.mounted = true;
  setCompletion(programmatic.box, 'bai', 'baidu.com/');
  setCaret(programmatic.box, 3, 33);
  programmatic.box.selectionChanged(3, 3);
  assert.equal(programmatic.box.query, 'bai');
  assert.equal(programmatic.box.completion, 'du.com/');
  const moved = focus();
  moved.box.mounted = true;
  setCompletion(moved.box, 'bai', 'baidu.com/');
  setCaret(moved.box, 1, 20);
  moved.box.selectionChanged(1, 1);
  assert.equal(moved.box.query, 'baidu.com/');
  assert.equal(moved.box.completion, '');
});

test('inline completion stays pinned when suggestion order changes', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = 'h';
  box.armedForQuery = 'h';
  box.suggestions = [completionRow('hxx.xxx.xx/'), completionRow('hyy.yyy.yyy/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'xx.xxx.xx/');
  assert.equal(box.completionTarget, 'hxx.xxx.xx/');
  box.suggestions = [completionRow('hyy.yyy.yyy/'), completionRow('hxx.xxx.xx/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'xx.xxx.xx/');
  assert.equal(box.completionTarget, 'hxx.xxx.xx/');
  setCaret(box, 2, 44);
  box.inputChanged('hx', undefined, changeOptions('h', 1, 1, 1, 2));
  assert.equal(box.query, 'hx');
  assert.equal(box.completion, 'x.xxx.xx/');
  assert.equal(box.completionTarget, 'hxx.xxx.xx/');
  box.suggestions = [completionRow('hyy.yyy.yyy/'), completionRow('hxx.xxx.xx/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'x.xxx.xx/');
  assert.equal(box.completionTarget, 'hxx.xxx.xx/');
});

test('a mismatching character clears the pinned completion and allows a new one', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = 'h';
  box.armedForQuery = 'h';
  box.suggestions = [completionRow('hxx.xxx.xx/'), completionRow('hyy.yyy.yyy/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'xx.xxx.xx/');
  setCaret(box, 2, 40);
  box.inputChanged('hy', undefined, changeOptions('h', 1, 1, 1, 2));
  assert.equal(box.query, 'hy');
  assert.equal(box.completion, '');
  assert.equal(box.completionTarget, '');
  assert.equal(box.armedForQuery, 'hy');
  box.suggestions = [completionRow('hyy.yyy.yyy/'), completionRow('hxx.xxx.xx/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'y.yyy.yyy/');
  assert.equal(box.completionTarget, 'hyy.yyy.yyy/');
});

test('leading icon prefers completion, then cached URL icons, globe, and search', () => {
  const {box} = focus();
  box.icons = { cached(url) { return url.includes('example.com') ? 'data:image/png;base64,EXAMPLE' : ''; } };
  box.query = 'exa';
  box.armedForQuery = 'exa';
  box.suggestions = [completionRow('https://example.com/a')];
  box.refreshCompletion();
  assert.equal(box.completion, 'mple.com/a');
  let icon = box.leadingIconModel();
  assert.equal(icon.kind, 'cached');
  assert.equal(icon.url, 'https://example.com/a');
  assert.equal(icon.image, 'data:image/png;base64,EXAMPLE');
  assert.match(icon.key, /^cached:example\.com:/);
  const completionKey = icon.key;
  box.query = 'example.com';
  box.armedForQuery = '';
  box.completion = '';
  box.completionTarget = '';
  icon = box.leadingIconModel();
  assert.equal(icon.kind, 'cached');
  assert.equal(icon.key, completionKey);
  const cachedKey = icon.key;
  box.query = 'example.com/other';
  assert.equal(box.leadingIconModel().key, cachedKey);
  box.icons.cached = () => '';
  box.query = 'exa';
  box.completion = 'mple.com/a';
  box.completionTarget = 'example.com/a';
  icon = box.leadingIconModel();
  assert.equal(icon.kind, 'site');
  assert.equal(icon.url, 'https://example.com/a');
  assert.equal(icon.key, 'site:https://example.com/a');
  box.query = 'example.com';
  box.completion = '';
  box.completionTarget = '';
  assert.equal(box.leadingIconModel().kind, 'globe');
  assert.equal(box.leadingIconModel().key, 'globe');
  box.query = 'other.test';
  assert.equal(box.leadingIconModel().key, 'globe');
  box.query = 'typed query';
  icon = box.leadingIconModel();
  assert.equal(icon.kind, 'google');
  assert.equal(icon.key, 'google');
  box.provider = { google:false, images:true, site:'https://search.example/' };
  assert.equal(box.leadingIconModel().kind, 'search');
  assert.equal(box.leadingIconModel().url, 'https://search.example/');
  box.query = 'example.com';
  box.completion = 'x';
  box.completionTarget = 'https://www.example.com/path';
  assert.equal(box.leadingIconModel().kind, 'site');
  assert.equal(box.leadingIconModel().key, 'site:https://www.example.com/path');
  box.privateMode = true;
  assert.equal(box.leadingIconModel().kind, 'private');
});

test('leading icon transition only runs when the icon identity changes', () => {
  const {box} = focus();
  box.query = 'a';
  assert.equal(box.leadingIconModel().key, 'google');
  box.query = 'ab';
  assert.equal(box.leadingIconModel().key, 'google');
  box.completion = 'c';
  box.completionTarget = 'abc';
  assert.equal(box.leadingIconModel().key, 'site:abc');
  const source = read('PhoneOmnibox');
  assert.ok(source.includes('ForEach([this.leadingIconModel()]'));
  assert.ok(source.includes('(icon: PhoneLeadingIcon) => icon.key'));
  assert.ok(source.includes('.transition(TransitionEffect.OPACITY.animation({ duration: 120, curve: Curve.EaseInOut }))'));
  assert.ok(source.includes('this.icons.cached(url)'));
  assert.ok(source.includes('addressDestination(target)'));
});

test('site icon cache can read a matching site icon without fetching', () => {
  const source = read('PhoneSiteIcon');
  const start = source.indexOf('export class SiteIcons');
  const end = source.indexOf('\n@Component', start);
  const code = stripTypeScriptTypes(source.slice(start, end).replace(/^export /, '')) + '\nreturn SiteIcons;';
  const SiteIcons = new Function('siteHost', code)(layout.siteHost);
  const icons = new SiteIcons();
  icons.accept('https://www.example.com/path', 'AAAA');
  assert.equal(icons.cached('https://www.example.com/path'), 'data:image/png;base64,AAAA');
  assert.equal(icons.cached('https://example.com/other'), 'data:image/png;base64,AAAA');
  assert.equal(icons.cached('example.com'), 'data:image/png;base64,AAAA');
  assert.equal(icons.cached('https://example.com:8443/'), '');
  assert.equal(icons.cached('https://other.test/'), '');
});

test('open tab matching ignores query and fragment and prefers the first tab', () => {
  const {box} = focus();
  box.openTabs = [
    { id:11, url:'https://example.com/path?view=1#top' },
    { id:12, url:'https://example.com/path?other=2' },
    { id:13, url:'https://example.com/path/' },
    { id:14, url:'http://example.com/path' },
    { id:15, url:'https://example.com/' },
    { id:16, url:'https://example.com/Path' },
    { id:17, url:'chrome://settings/' }
  ];
  assert.equal(box.openTabId('https://example.com/path?x=1#y'), 11);
  assert.equal(box.openTabId('https://example.com/path#frag'), 11);
  assert.equal(box.openTabId('https://EXAMPLE.com/path/?q=1'), 11);
  assert.equal(box.openTabId('HTTPS://example.com/path/'), 11);
  assert.equal(box.openTabId('http://example.com/path?a'), 14);
  assert.equal(box.openTabId('https://example.com'), 15);
  assert.equal(box.openTabId('https://example.com/#top'), 15);
  assert.equal(box.openTabId('https://example.com/Path?x'), 16);
  assert.equal(box.openTabId('https://example.com/path/extra'), -1);
  assert.equal(box.openTabId('https://example.com/missing'), -1);
  assert.equal(box.openTabId('https://example.com:8443/path'), -1);
  assert.equal(box.openTabId('chrome://settings'), -1);
  assert.equal(box.openTabId('chrome://settings/'), -1);
  assert.equal(box.openTabId('not a url'), -1);
  assert.equal(box.openSuggestionTab({...completionRow('https://example.com/path'), search:true}), -1);
  assert.equal(box.openSuggestionTab({ title:'Example', detail:'', url:'https://example.com/path?x',
    search:false, history:true, fill:'example.com/path', deletable:true }), 11);
  box.switchToOpenTab('https://example.com/path?z=9');
  assert.equal(box.activated, 11);
  box.switchToOpenTab('https://unknown.test/');
  assert.equal(box.activated, 11);
  box.openTabs = [{ id:21, url:'https://new.test/?a' }];
  assert.equal(box.openTabId('https://example.com/path'), -1);
  assert.equal(box.openTabId('https://new.test/#x'), 21);
  box.switchToOpenTab('https://new.test/');
  assert.equal(box.activated, 21);
});

test('open-tab suggestions replace the refine arrow with the enter-tab button', () => {
  const source = read('PhoneOmnibox');
  assert.ok(source.includes('if (this.openSuggestionTab(item) >= 0) {'));
  assert.ok(source.includes("source:$r('app.media.phone_omnibox_enter_tab')"));
  assert.ok(source.includes("label:'前往已打开的标签页'"));
  assert.ok(source.includes('activate:() => this.switchToOpenTab(item.url)'));
  assert.ok(source.includes('this.tabSource !== this.openTabs'));
  const browser = read('PhoneBrowser');
  assert.ok(browser.includes('openTabs: this.privateMode ? [] : this.tabs.map((tab: PhoneTab): PhoneOpenTab =>'));
  assert.ok(browser.includes('activateTab:(id: number) => this.openOmniboxTab(id),'));
});

test('the omnibox renders completion as a caret overlay and wires its handlers', () => {
  const source = read('PhoneOmnibox');
  assert.ok(source.includes('TextInput({ text: this.query, controller: this.input'));
  assert.ok(source.includes('Text(this.completion)'));
  assert.ok(source.includes('.position({ x:'));
  assert.ok(source.includes('this.completionX'));
  assert.ok(source.includes('ColorMetrics.rgba(color.red, color.green, color.blue, 0.25).color'));
  assert.ok(source.includes('.backgroundColor(this.completionBackground()).maxLines(1)'));
  assert.ok(source.includes('.onClick(() => this.selectCompletion())'));
  assert.ok(!source.includes('HitTestMode.None'));
  assert.ok(source.includes('if (this.completion && this.completionX >= 0)'));
  assert.ok(source.includes('.clip(true)'));
  assert.ok(source.includes('.caretColor(this.completion ? Color.Transparent : this.colors.accent)'));
  assert.ok(!source.includes('selectionMenuHidden'));
  assert.ok(!source.includes('scrollToVisible'));
  assert.ok(source.includes('.setTextSelection(start, end, { menuPolicy: MenuPolicy.SHOW })'));
  assert.ok(!source.includes('showCompletionSelection'));
  assert.ok(!source.includes('revealTypedInput'));
  for (const handler of ['.onWillChange(', '.onChange(', '.onPaste(', '.onTextSelectionChange(',
    '.onContentScroll(', '.onAreaChange(', '.onTouch(', '.onBlur(', '.onSubmit(', '.onClick(']) {
    assert.ok(source.includes(handler), handler);
  }
});

test('top toolbar address focus uses a shared hero only for the address area', () => {
  const {page, animations} = focus();
  assert.equal(animations.length, 1);
  assert.equal(page.addressHero, true);
  assert.equal(page.editing, true);
  page.stopEditing();
  assert.equal(page.addressHero, false);
  const browser = read('PhoneBrowser');
  assert.ok(browser.includes('addressHero:this.addressHero,'));
  assert.ok(browser.includes('.backgroundColor(this.colors.field).geometryTransition(this.addressHeroId())'));
  assert.ok(browser.includes('.opacity(this.editing ? 0 : 1).geometryTransition(this.addressHeroId())'));
  assert.ok(browser.includes('animateTo({ curve: settingsPageSpring }, () => { this.editing = true; })'));
  const omnibox = read('PhoneOmnibox');
  assert.ok(omnibox.includes('@Prop addressHero: boolean = false;'));
  assert.ok(omnibox.includes(".geometryTransition(this.addressHero ? 'phoneAddressHero' : '')"));
});

test('address hero is skipped for the bottom toolbar and phone start page', () => {
  const bottom = focus({bottomToolbar:true});
  assert.equal(bottom.animations.length, 0);
  assert.equal(bottom.page.addressHero, false);
  assert.equal(bottom.page.editing, true);
  const home = focus({showStartPage:true});
  assert.equal(home.animations.length, 0);
  assert.equal(home.page.addressHero, false);
  assert.equal(home.page.editing, true);
  const tablet = focus({largeScreen:true});
  assert.equal(tablet.animations.length, 1);
  assert.equal(tablet.page.addressHero, true);
});
