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
  'shareOmniboxPage', 'stopEditing', 'openBrowserLink']);
const Box = component('PhoneOmnibox', ['showingPage', 'showSites', 'pageLabel', 'clipboardEligible',
  'rows', 'change', 'showAttachments', 'iconWidth', 'suggestionHeight', 'clearCompletion', 'completionAllowed',
  'completionFor', 'refreshCompletion', 'showCompletionSelection', 'oneCodePoint', 'replacesWholeText',
  'firstCodePoint', 'willChange', 'advanceCompletion', 'revealTypedInput', 'inputChanged',
  'selectionChanged', 'touched', 'blurred', 'pasteStarted', 'commitCompletionForUser',
  'submitCurrent'],
  { setTimeout: fn => fn(), clearTimeout: () => {}, MenuPolicy: { DEFAULT: 0, HIDE: 1, SHOW: 2 } });
const version = 'chrome://version/';

function focus(overrides = {}) {
  const sent = [], shares = [], actions = [], visible = [];
  const page = Object.assign(new Browser(), {
    regularTabs:[{id:7}], activeId:7, currentUrl:version, privateMode:false, showStartPage:false,
    library:'', pageVisible:true, suggestions:[{url:'https://stale.test/'}],
    send(...args) { sent.push(args); }, action(...args) { actions.push(args); },
    shareSelection(text) { shares.push(text); }, sharePage() { shares.push('web'); },
    getUIContext() { return { getFocusController: () => ({ clearFocus() {} }) }; }
  }, overrides);
  page.editAddress();
  const box = Object.assign(new Box(), {
    mounted:true, clipboardTab:7, privateMode:page.privateMode, query:page.address,
    currentUrl:page.currentUrl, home:page.showStartPage, preview:page.searchImage?.jpeg || '',
    suggestions:page.suggestions, sites:[], provider:{google:true, images:true},
    completionSelecting:false, composing:false, composeBase:'', composeFull:false, armedForQuery:'',
    advancingCompletion:false,
    pastePending:false, pasteTimer:-1, applyingSelection:false, expectedStart:-1, expectedEnd:-1,
    results:{scrollTo() {}}, focusInput(caret) { this.caret = caret; },
    input:{
      range: undefined,
      setTextSelection(start, end, options) { this.range = {start, end, menuPolicy: options.menuPolicy}; },
      getSelection() { return this.range; },
      scrollToVisible(range) { visible.push(range); }
    },
    suggest(text) { page.address = text; page.requestSuggestions(text); }
  });
  return {page, box, sent, shares, actions, visible};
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

test('inline completion extends the typed prefix and selects only the suffix', () => {
  const {box} = focus();
  const selections = [];
  box.mounted = true;
  box.query = 'bai';
  box.completion = '';
  box.armedForQuery = 'bai';
  box.suggestions = [{...completionRow('baidu-search.com'), search:true}, completionRow('bai'), completionRow('baidu.com/')];
  box.input = {
    setTextSelection(start, end, options) { selections.push([start, end, options.menuPolicy]); },
    getSelection() {
      const last = selections.at(-1);
      return last ? {start: last[0], end: last[1]} : undefined;
    }
  };
  box.refreshCompletion();
  assert.equal(box.completion, 'du.com/');
  assert.deepEqual(selections, [[3, 10, 1]]);
  box.suggestions = [completionRow('baidu.com/')];
  box.completion = 'du.com/';
  box.query = 'BAI';
  assert.equal(box.completionFor(box.rows()), 'du.com/');
  box.tablet = true;
  assert.equal(box.completionFor(box.rows()), '');
  box.tablet = false;
  box.query = 'bai ';
  assert.equal(box.completionFor(box.rows()), '');
  box.query = 'x';
  assert.equal(box.completionFor(box.rows()), '');
  box.query = 'bai';
  box.suggestions = [{...completionRow('baidu-search.com'), search:true}];
  assert.equal(box.completionFor(box.rows()), '');
  box.query = 'bai';
  box.composing = true;
  assert.equal(box.completionFor(box.rows()), '');
  box.composing = false;
  box.privateMode = true;
  assert.equal(box.completionFor(box.rows()), '');
});

test('scheme-prefixed history fills complete the bare hostname', () => {
  const {box} = focus();
  box.query = 'g';
  box.suggestions = [
    {...completionRow('https://github.com'), fill: 'https://github.com', search: true},
    {...completionRow('https://github.com'), fill: 'https://github.com'}
  ];
  assert.equal(box.completionFor(box.rows()), 'ithub.com');
  box.query = 'gi';
  assert.equal(box.completionFor(box.rows()), 'thub.com');
  box.query = 'h';
  assert.equal(box.completionFor(box.rows()), 'ttps://github.com');
  box.query = 'x';
  assert.equal(box.completionFor(box.rows()), '');
});

test('completion text is display only and submit accepts it', () => {
  const {box, sent} = focus();
  const start = sent.length;
  const accepted = [];
  let submits = 0;
  box.query = 'bai';
  box.completion = 'du.com/';
  box.accept = text => accepted.push(text);
  box.submit = () => { submits += 1; };
  box.inputChanged('baidu.com/');
  assert.equal(box.query, 'bai');
  assert.equal(box.completion, 'du.com/');
  box.inputChanged('b');
  assert.equal(box.query, 'b');
  assert.equal(box.completion, '');
  assert.deepEqual(sent.at(-1), ['suggest', 'b']);
  box.query = 'bai';
  box.completion = 'du.com/';
  box.inputChanged('bai');
  assert.equal(box.query, 'bai');
  assert.equal(box.completion, '');
  assert.equal(sent.length, start + 1);
  box.query = 'bai';
  box.completion = 'du.com/';
  box.submitCurrent();
  assert.deepEqual(accepted, ['baidu.com/']);
  assert.equal(submits, 0);
  box.completion = '';
  box.query = 'hello';
  box.submitCurrent();
  assert.equal(submits, 1);
  box.composing = false;
  box.query = 'bai';
  box.completion = 'du.com/';
  box.inputChanged('bai', {offset: 0, value: 'pin'});
  assert.equal(box.composing, true);
  assert.equal(box.completion, '');
  assert.equal(box.completionFor(box.rows()), '');
  box.inputChanged('bai');
  assert.equal(box.composing, false);
});

test('inline completion requires one appended character at the end', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = '';
  box.completion = '';
  box.armedForQuery = '';
  box.inputChanged('b', undefined, changeOptions('', 0, 0, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, 'b');
  box.suggestions = [{...completionRow('baidu-search.com'), search:true}, completionRow('baidu.com/')];
  box.refreshCompletion();
  assert.equal(box.completion, 'aidu.com/');
  assert.equal(box.completionSelecting, true);
  box.inputChanged('ba', undefined, changeOptions('baidu.com/', 1, 10, 1, 2));
  assert.equal(box.query, 'ba');
  assert.equal(box.completion, '');
  assert.equal(box.armedForQuery, 'ba');
  box.query = '';
  box.completion = '';
  box.armedForQuery = '';
  box.inputChanged('ba', undefined, changeOptions('', 0, 0, 0, 2));
  assert.equal(box.query, 'ba');
  assert.equal(box.armedForQuery, '');
  box.suggestions = [completionRow('baidu.com/')];
  box.refreshCompletion();
  assert.equal(box.completion, '');
  box.query = 'ba';
  box.completion = '';
  box.armedForQuery = '';
  box.inputChanged('b', undefined, changeOptions('ba', 1, 2, 1, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, '');
  box.query = 'bai';
  box.completion = '';
  box.armedForQuery = '';
  box.inputChanged('bXai', undefined, changeOptions('bai', 1, 1, 1, 2));
  assert.equal(box.query, 'bXai');
  assert.equal(box.armedForQuery, '');
  box.query = '';
  box.completion = '';
  box.armedForQuery = '';
  box.pastePending = true;
  box.inputChanged('b', undefined, changeOptions('', 0, 0, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, '');
  box.pastePending = false;
  box.query = 'https://example.test/';
  box.completion = '';
  box.armedForQuery = '';
  const whole = box.query;
  box.inputChanged('b', undefined, changeOptions(whole, 0, whole.length, 0, 1));
  assert.equal(box.query, 'b');
  assert.equal(box.armedForQuery, 'b');
});

test('IME preview text suppresses completion until a single-character commit', () => {
  const {box} = focus();
  box.mounted = true;
  box.query = '';
  box.completion = '';
  box.armedForQuery = '';
  box.inputChanged('n', {offset: 0, value: 'n'}, changeOptions('', 0, 0, 0, 1));
  assert.equal(box.composing, true);
  assert.equal(box.completion, '');
  assert.equal(box.armedForQuery, '');
  box.inputChanged('ni', {offset: 0, value: 'ni'}, changeOptions('n', 1, 1, 1, 2));
  assert.equal(box.composing, true);
  assert.equal(box.armedForQuery, '');
  box.inputChanged('你', undefined, changeOptions('ni', 0, 2, 0, 1));
  assert.equal(box.composing, false);
  assert.equal(box.query, '你');
  assert.equal(box.armedForQuery, '你');
  box.suggestions = [completionRow('你好')];
  box.refreshCompletion();
  assert.equal(box.completion, '好');
  box.query = '';
  box.completion = '';
  box.armedForQuery = '';
  box.inputChanged('ni', {offset: 0, value: 'ni'}, changeOptions('', 0, 0, 0, 2));
  box.inputChanged('你好', undefined, changeOptions('ni', 0, 2, 0, 2));
  assert.equal(box.composing, false);
  assert.equal(box.query, '你好');
  assert.equal(box.armedForQuery, '');
});

test('touching or manually selecting commits completion text and reveals handles', () => {
  for (const action of ['touch', 'selection']) {
    const {box, sent} = focus();
    box.mounted = true;
    box.query = 'bai';
    box.completion = 'du.com/';
    box.completionSelecting = true;
    box.armedForQuery = 'bai';
    box.applyingSelection = false;
    box.expectedStart = 3;
    box.expectedEnd = 10;
    if (action === 'touch') {
      box.touched();
    } else {
      box.selectionChanged(0, 2);
    }
    assert.equal(box.query, 'baidu.com/');
    assert.equal(box.completion, '');
    assert.equal(box.completionSelecting, false);
    assert.equal(box.armedForQuery, '');
    assert.deepEqual(sent.at(-1), ['suggest', 'baidu.com/']);
  }
  const {box} = focus();
  box.mounted = true;
  box.query = 'bai';
  box.completion = 'du.com/';
  box.completionSelecting = true;
  box.applyingSelection = true;
  box.expectedStart = 3;
  box.expectedEnd = 10;
  box.selectionChanged(0, 2);
  assert.equal(box.query, 'bai');
  assert.equal(box.completion, 'du.com/');
  box.applyingSelection = false;
  box.selectionChanged(3, 10);
  assert.equal(box.query, 'bai');
  assert.equal(box.completion, 'du.com/');
  assert.equal(box.completionSelecting, true);
});

test('typing the first completion character advances the selection without replacing it', () => {
  const {box, sent, visible} = focus();
  box.mounted = true;
  box.query = 'g';
  box.completion = 'ithub.com';
  box.completionSelecting = true;
  box.armedForQuery = 'g';
  const allowed = box.willChange({
    content: 'gi', options: changeOptions('github.com', 1, 10, 1, 2)
  });
  assert.equal(allowed, false);
  assert.equal(box.query, 'gi');
  assert.equal(box.completion, 'thub.com');
  assert.equal(box.completionSelecting, true);
  assert.deepEqual(box.input.range, {start: 2, end: 10, menuPolicy: 1});
  assert.equal(visible.at(-1).start, 0);
  assert.equal(visible.at(-1).end, 2);
  assert.deepEqual(sent.at(-1), ['suggest', 'gi']);
});

test('completion hijack ignores mismatch, preedit, paste, multi-character and inactive selection', () => {
  const cases = [
    ['mismatch', {content: 'gx', options: changeOptions('github.com', 1, 10, 1, 2)}, {}],
    ['preedit', {content: 'gi', previewText: {offset: 0, value: 'i'},
      options: changeOptions('github.com', 1, 10, 1, 2)}, {}],
    ['multi-character', {content: 'git', options: changeOptions('github.com', 1, 10, 1, 3)}, {}],
    ['paste', {content: 'gi', options: changeOptions('github.com', 1, 10, 1, 2)}, {pastePending: true}],
    ['composing', {content: 'gi', options: changeOptions('github.com', 1, 10, 1, 2)}, {composing: true}],
    ['not the suffix selection', {content: 'gi',
      options: changeOptions('github.com', 0, 10, 0, 2)}, {}]
  ];
  for (const [name, info, state] of cases) {
    const {box} = focus();
    box.query = 'g';
    box.completion = 'ithub.com';
    box.completionSelecting = true;
    box.armedForQuery = 'g';
    Object.assign(box, state);
    assert.equal(box.willChange(info), true, name);
    assert.equal(box.query, 'g', name);
    assert.equal(box.completion, 'ithub.com', name);
  }
});

test('completion hijack advances by one code point and settles a fully accepted suffix', () => {
  const {box} = focus();
  box.query = 'a';
  box.completion = '😀x';
  box.completionSelecting = true;
  box.armedForQuery = 'a';
  assert.equal(box.willChange({content: 'a😀',
    options: changeOptions('a😀x', 1, 4, 1, 3)}), false);
  assert.equal(box.query, 'a😀');
  assert.equal(box.completion, 'x');
  assert.deepEqual(box.input.range, {start: 3, end: 4, menuPolicy: 1});
  const final = focus();
  final.box.query = 'g';
  final.box.completion = 'i';
  final.box.completionSelecting = true;
  final.box.armedForQuery = 'g';
  assert.equal(final.box.willChange({content: 'gi',
    options: changeOptions('gi', 1, 2, 1, 2)}), false);
  assert.equal(final.box.query, 'gi');
  assert.equal(final.box.completion, '');
  assert.equal(final.box.completionSelecting, false);
  assert.deepEqual(final.box.input.range, {start: 2, end: 2, menuPolicy: 1});
});

test('completion keeps the typed prefix in view without changing normal typing', () => {
  const completed = focus();
  completed.box.query = 'g';
  completed.box.completion = 'ithub.com';
  completed.box.completionSelecting = true;
  completed.box.armedForQuery = 'g';
  completed.box.showCompletionSelection('ithub.com', 0);
  assert.equal(completed.visible.at(-1).start, 0);
  assert.equal(completed.visible.at(-1).end, 1);
  assert.deepEqual(completed.box.input.range, {start: 1, end: 10, menuPolicy: 1});
  const typed = focus();
  typed.box.query = '';
  typed.box.armedForQuery = '';
  typed.box.inputChanged('g', undefined, changeOptions('', 0, 0, 0, 1));
  assert.equal(typed.box.query, 'g');
  assert.equal(typed.visible.length, 0);
});

test('the omnibox wires caret color, paste, selection and touch handlers', () => {
  const source = read('PhoneOmnibox');
  assert.match(source, /\.caretColor\(this\.completionSelecting \? Color\.Transparent : this\.colors\.accent\)/);
  assert.match(source, /\.selectionMenuHidden\(this\.completionSelecting\)/);
  assert.match(source, /\.onWillChange\(/);
  assert.match(source, /\.scrollToVisible\(/);
  assert.match(source, /\.onPaste\(/);
  assert.match(source, /\.onTextSelectionChange\(/);
  assert.match(source, /\.onTouch\(/);
  assert.match(source, /\.onBlur\(/);
});
