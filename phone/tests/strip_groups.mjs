import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const s = read('PhoneTabStrip');
const layout = read('PhoneLayout');
const helpers = s.slice(s.indexOf('interface StripHeader'),s.indexOf('// Scroll mounts'));
const methods = s.slice(s.indexOf('  private groupKey('),s.indexOf('  private span('));
const source = layout + '\n' + helpers + '\nexport { dragBlocks, blockOffset, blockDrop, headerWidth };' +
  '\nexport class Strip {\n' + methods + '\n}';
const {Strip,dragBlocks,blockOffset,blockDrop,headerWidth} =
  await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(source)));

const group = (id, name = 'qeq') => ({ id, group:'a', groupName:name, groupColor:4 });
function strip(tabs,selected = 2,collapsed = []) {
  const t = Object.assign(new Strip(), {
    tabs, selected, collapsedGroups: collapsed, headers:[], nextHeader:-2, dragId:-1, blockedClick:-1,
    events:[], space:()=>700,
    getUIContext:()=>({px2vp:n=>n/2, getMeasureUtils:()=>({measureText:o=>o.textContent.length * 14})}),
    model(id) { return this.tabs.find(tab=>tab.id===id); },
    activate(id) { this.events.push(id); },
    addTab() { this.events.push('new'); },
    tabsChanged() { this.slots=this.layout(); },
    toggle() { this.toggleGroup(this.headers[0].id); }
  });
  t.tabsChanged();
  return t;
}

test('one measured chip per group, stable when its first tab changes; no hidden placeholders', () => {
  const t=strip([{id:1},group(2),group(3),group(4),{id:5}],1);
  assert.deepEqual(t.slots.map(s=>s.id),[1,-2,2,3,4,5]);
  assert.equal(t.headers[0].title,'qeq');
  assert.equal(t.headers[0].color,4);
  assert.equal(t.slots[1].width,21+17+18);
  assert.equal(headerWidth(0,false),42);
  assert.equal(headerWidth(800,true),178);
  assert.equal(t.slots.reduce((sum,s)=>sum+s.width,0),700);
  t.toggle();
  assert.deepEqual(t.events,[]);
  assert.deepEqual(t.slots.map(s=>s.id),[1,-2,5]);
  t.tabs.splice(1,1);
  t.tabsChanged();
  assert.equal(t.headers[0].first,3);
  t.toggle();
  assert.deepEqual(t.slots.map(s=>s.id),[1,-2,3,4,5]);
  assert.equal(strip([group(2,'')]).headers[0].title,'1 个标签页');
});

test('collapsing the selected group prefers the next expanded tab, then previous, then NTP', () => {
  for (const [tabs,next] of [
    [[{id:1},group(2),group(3),{id:4,group:'b'},{id:5}],5],
    [[{id:1},group(2),group(3),{id:4,group:'b'}],1],
    [[group(2),group(3)],'new']
  ]) {
    const t=strip(tabs,2,['r:b']);
    t.toggle();
    assert.deepEqual(t.events,[next]);
    assert.equal(t.expandSelected(),true);
    assert.equal(t.expandSelected(),false);
    assert.deepEqual(t.collapsedGroups,['r:b']);
  }
});

test('private collapse never leaks to the regular model or overwrites its state', () => {
  const t=strip([group(2),group(4)],2,['i:a']);
  assert.equal(t.headers[0].collapsed,false);
  t.incognito=true;
  t.tabsChanged();
  assert.equal(t.headers[0].collapsed,true);
  t.toggle();
  assert.deepEqual(t.collapsedGroups,[]);
});

test('header drag moves the entire block and maps folded neighbours to live model indices', () => {
  const t=strip([{id:1},group(2),group(3),{id:4,group:'b'},{id:5}],1,['r:b']);
  const blocks=dragBlocks(t.tabs,t.headers,t.slots,-2);
  assert.deepEqual(blocks.map(b=>b.index),[0,1,3,4]);
  assert.deepEqual(blocks.map(b=>b.ids),[[1],[-2,2,3],[-3],[5]]);
  const next=blocks[2].width;
  assert.equal(blockDrop(blocks,1,1,next*.51),1);
  assert.equal(blockDrop(blocks,1,1,next*.54),2);
  assert.equal(blockDrop(blocks,1,2,next*.51),2);
  assert.equal(blockOffset(blocks,1,2),next);
  assert.equal(blockOffset(blocks,1,0),-blocks[0].width);
  const inner=dragBlocks(t.tabs,t.headers,t.slots,2);
  assert.deepEqual(inner.map(b=>b.index),[1,2]);
  assert.equal(blockDrop(inner,0,0,1000),1);
  assert.equal(blockDrop(inner,1,1,-1000),0);
});

const lineMethods = s.slice(s.indexOf('  private groupLineWidth('), s.indexOf('  private listWidth(')) +
  s.slice(s.indexOf('  private outlined('), s.indexOf('  private tabTint('));
const lineCode = layout + '\n' + helpers + '\nexport { outlineCap };\nexport class Lines {\n' + lineMethods + '\n}';
const { Lines, outlineCap } = await import('data:text/javascript,' + encodeURIComponent(stripTypeScriptTypes(lineCode)));
function withLines(t) {
  return Object.assign(new Lines(), {
    slots:t.slots, header:id=>t.header(id), cache:new Map(t.tabs.map(tab=>[tab.id,tab])),
    model:id=>t.model(id), selected:t.selected, liftingId:-1, detached:false
  });
}

test('single group indicator starts at the chip and stops before the next group', () => {
  const t=strip([group(1),group(2),group(3),{id:4,group:'b'}, {id:5}]);
  const l=withLines(t);
  assert.equal(l.groupLineWidth(-2),t.slots.slice(0,4).reduce((n,s)=>n+s.width,0)-23);
  assert.equal(l.groupLineWidth(-3),t.slots[4].width+t.slots[5].width-23);
  assert.equal(l.groupLineWidth(-4),0);
  l.slots[1].width=30;
  l.slots[2].width=80;
  l.slots[3].width=0;
  assert.equal(l.groupLineWidth(-2),t.slots[0].width+110-23);
  assert.doesNotMatch(s,/Divider\(\)\.width/);
});

test('collapse keeps the chip line through the last frame then removes it', () => {
  const t=strip([group(1),group(2),{id:3}],3);
  const l=withLines(t);
  t.toggle();
  l.slots=t.slots;
  assert.equal(l.groupLineWidth(-2),0);
  l.slots.splice(1,0,{id:1,width:0},{id:2,width:0});
  assert.equal(l.groupLineWidth(-2),t.headers[0].width-22);
  t.toggle();
  assert.equal(l.groupLineWidth(-2),l.slots[0].width-18);
});

test('only the attached active grouped tab carries the upper outline', () => {
  const l=withLines(strip([group(1),group(2),{id:3}]));
  assert.deepEqual([1,2,3].map(id=>l.outlined(id)),[false,true,false]);
  l.liftingId=2;
  l.detached=true;
  assert.equal(l.outlined(2),false);
  l.selected=1;
  assert.equal(l.outlined(1),true);
  l.selected=3;
  assert.equal(l.outlined(3),false);
});

test('mirrored outline caps join the 2 vp baseline and top at fractional density', () => {
  for (const px of [1,2,3.125,3.5]) {
    const path=outlineCap(px);
    assert.ok(path.startsWith('M0 '+38*px+' A'));
    assert.ok(path.endsWith(' 0 '+40*px+' Z'));
    assert.ok(path.includes(' '+2*px+' H'+26*px+' V'+4*px));
    assert.ok(path.includes(' '+10*px+' '+28*px+' V'+16*px));
  }
});
