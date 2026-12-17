// Run with node --test phone/tests/downloads.mjs (Node 22.13+).
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { setImmediate as flush } from 'node:timers/promises';
import { test } from 'node:test';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const taskSource = stripTypeScriptTypes(read('PhoneDownloadTask')
  .replace(/^import .*$/gm, '').replace('export class', 'class'));
function fixture(start = async () => ({ notificationId: 25, continuousTaskId: 42 })) {
  const calls = [], notifications = [], warnings = [];
  const manager = {
    on() {}, off() {},
    startBackgroundRunning(ctx, modes, agent) {
      assert.deepEqual(modes, ['dataTransfer']);
      assert.equal(agent.wants[0].parameters.phoneDownloads, true);
      calls.push('start');
      return start();
    },
    async stopBackgroundRunning() { calls.push('stop'); },
  };
  const notifier = {
    SlotType: {}, ContentType: {},
    async publish(req) { notifications.push(req); },
  };
  const agent = { OperationType: {}, WantAgentFlags: {}, async getWantAgent(info) { return info; } };
  const Task = new Function('backgroundTaskManager', 'notificationManager', 'wantAgent',
    taskSource + '\nreturn PhoneDownloadTask;')(manager, notifier, agent);
  const task = new Task({abilityInfo: {name:'EntryAbility', bundleName:'test'}}, m => warnings.push(m));
  return {task, calls, notifications, warnings};
}

test('parallel downloads update one system notification until the last transfer stops', async () => {
  const {task, calls, notifications} = fixture();
  task.update(1, 1, 8);
  task.update(2, 3, 12);
  await flush();
  assert.equal(notifications.length, 1);
  assert.equal(notifications[0].id, 25);
  assert.equal(notifications[0].template.data.progressValue, 25);
  assert.match(notifications[0].template.data.title, /2 个文件/);
  task.update(1, 5, 0);
  await flush();
  assert.doesNotMatch(notifications.at(-1).template.data.fileName, /%/);
  assert.deepEqual(calls, ['start']);
  task.update(0, 0, 0);
  await flush();
  task.dispose();
  assert.deepEqual(calls, ['start','stop']);
});

test('finishing while start is pending leaves no notification or task', async () => {
  const started = Promise.withResolvers();
  const {task, calls, notifications} = fixture(() => started.promise);
  task.update(1, 0, 8);
  await flush();
  task.update(0, 0, 0);
  started.resolve({notificationId: 4, continuousTaskId: 93});
  await flush();
  assert.deepEqual(calls, ['start','stop']);
  assert.equal(notifications.length, 0);
});

test('a refused background task does not prompt on every progress update', async () => {
  const {task, calls, warnings} = fixture(async () => { throw Error('unavailable'); });
  task.update(1, 0, 8);
  await flush();
  task.update(1, 3, 8);
  await flush();
  assert.deepEqual(calls, ['start']);
  assert.equal(warnings.length, 1);
  task.foreground();
  await flush();
  assert.deepEqual(calls, ['start','start']);
});

const page = read('PhoneDownloads');
function methods(start, end) {
  const body = page.slice(page.indexOf('  private ' + start + '('), page.indexOf('  private ' + end + '('));
  return new Function(stripTypeScriptTypes('class Page {\n' + body + '\n}') + '\nreturn new Page();')();
}

test('progress changes the displayed counters without replacing the menu anchor', () => {
  const view = methods('lineKey', 'detail');
  const row = {id:'a', status:0, bytes:0, title:'file'};
  const updated = {...row, bytes:42, totalBytes:100};
  view.transfers = new Map([[row.id, updated]]);
  const key = item => view.lineKey({date:'now', items:[item]});
  assert.equal(key(row), key(updated));
  assert.equal(view.current(row).bytes, 42);
  assert.notEqual(key(row), key({...updated, paused:true}));
  assert.notEqual(key(row), key({...updated, status:1}));
});

test('stale missing rows stay silent and a visible removal is reported once', () => {
  const view = methods('receive', 'toast');
  const row = {id:'a', status:1, path:'/test/file'};
  const messages = [];
  Object.assign(view, {watching:true, request:1, rows:[row], pending:[], selected:[],
    filter:'all', seenFiles:new Set(), visiblePaths:new Set(), trackDirectories() {},
    toast:message => messages.push(message)});
  function check(missing) {
    view.reply = {request:1, rows:[{...row, missing}]};
    view.receive();
  }
  check(true);
  assert.deepEqual(messages, []);
  check(false);
  view.seenFiles.add(row.path);
  check(true);
  check(true);
  check(false);
  check(true);
  assert.deepEqual(messages, ['文件已被移除']);
});
