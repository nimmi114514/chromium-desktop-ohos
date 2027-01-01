import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
function browserMethod(name) {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return browser.slice(start, end + 4);
}
const methods = ['openOmniboxTab', 'startTabEntrySlide'].map(browserMethod).join('\n');
const spring = { kind:'page-spring' };
function scene() {
  const frames = [], animations = [], actions = [], timers = [];
  const Browser = runInNewContext(stripTypeScriptTypes('(class Browser {\n' + methods + '\n})'), {
    PhoneMotionFrame: class { constructor(fn) { this.run = fn; } },
    settingsPageSpring: spring,
    setTimeout(fn, ms) { timers.push({fn, ms, cancelled:false}); return timers.length; },
    clearTimeout(id) { if (timers[id - 1]) { timers[id - 1].cancelled = true; } }
  });
  const page = Object.assign(new Browser(), {
    activeId:2,
    tabs:[{id:1,url:'https://a.test/'}, {id:2,url:'https://b.test/'}, {id:3,url:'https://c.test/'}],
    windowWidth:400, pendingEntryTab:-1, pendingEntryFromLeft:false, tabEntryRun:0,
    tabEntryTimer:-1, tabEntryX:0,
    action(command, value) { actions.push([command, value]); },
    getUIContext:() => ({
      postFrameCallback(frame) { frames.push(frame); },
      animateTo(options, apply) { animations.push(options); apply(); }
    })
  });
  return {page, frames, animations, actions, timers};
}

test('tab-entry selection slides the page in from the matching tab-strip side', () => {
  const left = scene();
  left.page.openOmniboxTab(1);
  assert.deepEqual(left.actions, [['select', '1']]);
  assert.equal(left.page.pendingEntryTab, 1);
  assert.equal(left.page.pendingEntryFromLeft, true);
  assert.equal(left.page.tabEntryX, 0);
  assert.equal(left.frames.length, 0);
  left.page.startTabEntrySlide();
  assert.equal(left.page.pendingEntryTab, -1);
  assert.equal(left.page.tabEntryX, -400);
  assert.equal(left.frames.length, 1);
  assert.equal(left.animations.length, 0);
  left.frames.shift().run();
  assert.equal(left.animations.length, 1);
  assert.equal(left.animations[0].curve, spring);
  assert.equal(left.page.tabEntryX, 0);
  const right = scene();
  right.page.openOmniboxTab(3);
  assert.equal(right.page.pendingEntryFromLeft, false);
  right.page.startTabEntrySlide();
  assert.equal(right.page.tabEntryX, 400);
  right.frames.shift().run();
  assert.equal(right.animations.length, 1);
  assert.equal(right.animations[0].curve, spring);
  assert.equal(right.page.tabEntryX, 0);
});

test('tab-entry skips the slide for the active or unknown tab', () => {
  for (const id of [2, 9]) {
    const s = scene();
    s.page.openOmniboxTab(id);
    assert.deepEqual(s.actions, [['select', String(id)]]);
    assert.equal(s.page.pendingEntryTab, -1);
    assert.equal(s.frames.length, 0);
    assert.equal(s.animations.length, 0);
  }
});

test('a newer tab request invalidates an older pending slide frame', () => {
  const s = scene();
  s.page.openOmniboxTab(1);
  s.page.startTabEntrySlide();
  const stale = s.frames.shift();
  s.page.openOmniboxTab(3);
  stale.run();
  assert.equal(s.animations.length, 0);
  s.page.startTabEntrySlide();
  s.frames.shift().run();
  assert.equal(s.animations.length, 1);
  assert.equal(s.page.tabEntryX, 0);
});

test('a missing tab reply cannot leave the page shifted or a later slide pending', () => {
  const s = scene();
  s.page.openOmniboxTab(1);
  const timer = s.timers.find(entry => !entry.cancelled);
  assert.ok(timer);
  s.page.pendingEntryFromLeft = false;
  s.page.tabEntryX = 123;
  timer.fn();
  assert.equal(s.page.pendingEntryTab, -1);
  assert.equal(s.page.tabEntryX, 0);
  s.page.openOmniboxTab(3);
  s.page.startTabEntrySlide();
  assert.equal(s.page.pendingEntryFromLeft, false);
});

test('the browser applies the entry slide to the page surface and swaps to tab_move', () => {
  assert.ok(browser.includes('if (this.pendingEntryTab === tab.id) { this.startTabEntrySlide(); }'));
  assert.ok(browser.includes('.translate({ x: this.toolbarDragX + this.tabEntryX,'));
  assert.ok(browser.includes('activateTab:(id: number) => this.openOmniboxTab(id),'));
  const icon = readFileSync(new URL('../resources/base/media/phone_omnibox_enter_tab.svg', import.meta.url), 'utf8');
  assert.ok(icon.includes('Material Symbols Rounded "tab_move"'));
});
