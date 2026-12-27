import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../ets/PhoneGroupListRow.ets', import.meta.url), 'utf8');
const logic = source.slice(source.indexOf('function groupUpdateLabel'), source.indexOf('@Component'));
const {groupUpdateLabel, groupOverflow, groupTitle, internalGroupPage} = runInNewContext(stripTypeScriptTypes(logic + '\n({groupUpdateLabel, groupOverflow, groupTitle, internalGroupPage})'));

test('group list uses Android updated-time labels at complete ChronoUnit boundaries', () => {
  const label = seconds => groupUpdateLabel(1000, 1000 + seconds * 1000);
  assert.equal(groupUpdateLabel(0, Date.now()), '');
  for (const [seconds, expected] of [[-1, '上次更新时间：刚才'], [59, '上次更新时间：刚才'],
    [60, '1 分钟前更新'], [3599, '59 分钟前更新'], [3600, '1 小时前更新'], [86400, '1 天前更新'],
    [604800, '1 周前更新'], [2629745, '4 周前更新'], [2629746, '1 个月前更新'],
    [31556951, '11 个月前更新'], [31556952, '1 年前更新']]) {
    assert.equal(label(seconds), expected);
  }
});

test('Android favicon cluster replaces its fourth icon only when more than four tabs exist', () => {
  assert.deepEqual([0,1,2,3,4,5,12,101].map(groupOverflow), [0,0,0,0,0,2,9,98]);
  assert.match(source, /index === 3 && groupOverflow\(this.count\) > 0/);
  assert.match(source, /this\.quarter\(0\)[\s\S]*this\.quarter\(1\)[\s\S]*this\.quarter\(2\)[\s\S]*this\.quarter\(3\)/);
});

test('group rows use the contained layout, including the four outer corners', () => {
  assert.match(source, /\.height\(this.picker \? 96 : 104\)/);
  assert.match(source, /\.padding\(\{ left: this.picker \? 16 : 12, right: this.picker \? 16 : 50 \}\)/);
  assert.match(source, /this.picker \? Color.Transparent : this.rowColor\(\)/);
  assert.match(source, /this.picker \? '添加到包含 ' : '打开包含 '/);
  assert.match(source, /\.width\(80\)\.height\(80\)\.padding\(4\)\.borderRadius\(16\)/);
  assert.match(source, /\.width\(34\)\.height\(34\)/);
  for (const [i, corner] of ['topLeft', 'topRight', 'bottomLeft', 'bottomRight'].entries()) {
    assert.ok(source.includes(corner + ': index === ' + i + ' ? 12 : 4'));
    assert.ok(source.includes(corner + ': this.' + (i < 2 ? 'first' : 'last') + ' ? 24 : 3'));
  }
});

test('group rows use the browser logo for internal pages, a globe for missing favicons, and a count fallback', () => {
  for (const u of ['', 'chrome://newtab/', 'chrome://history/', 'chrome-native://bookmarks/', 'about:blank#newtab']) {
    assert.equal(internalGroupPage(u), true);
  }
  for (const u of ['https://example.test/', 'http://example.test/', 'https://example.test/about:blank', 'file:///local']) {
    assert.equal(internalGroupPage(u), false);
  }
  assert.match(source, /phone_image_preview_globe/);
  assert.equal(groupTitle('', 4), '4 个标签页');
  assert.equal(groupTitle('A', 4), 'A');
});

test('favicon binding discards stale requests when tabs change or disappear', () => {
  const methods = source.slice(source.indexOf('  private load()'), source.indexOf('  build()'));
  const Group = runInNewContext(stripTypeScriptTypes('(class Group { ' + methods + ' })'), { internalGroupPage });
  const binding = new Group();
  const fetched = [];
  const pending = new Map();
  Object.assign(binding, {
    url: 'https://example.test/',
    icons: {
      detach(key) { pending.delete(key); },
      read(key, deliver) { pending.set(key, deliver); fetched.push(key); }
    },
    deliver(image) { binding.image = image; }
  });
  binding.aboutToAppear();
  pending.get(binding.url)('image');
  assert.equal(binding.image, 'image');
  binding.url = 'chrome://history/';
  binding.load();
  assert.equal(pending.size, 0);
  assert.equal(binding.image, '');
  binding.url = 'https://next.example.test/';
  binding.load();
  binding.aboutToDisappear();
  assert.equal(pending.size, 0);
  assert.deepEqual(fetched, ['https://example.test/', 'https://next.example.test/']);
});
