import { strict as assert } from 'node:assert';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const regular = readFileSync(new URL('../ets/EntryAbility.ets', import.meta.url), 'utf8');
const policy = readFileSync(new URL('../experiments/phone_fork/browser.patch', import.meta.url), 'utf8');
const start = policy.indexOf('--- a/chromium/src/main/ets/entryability/EntryAbility.ets\n');
assert.notEqual(start, -1);
const dir = mkdtempSync('/tmp/phone-pressure-');
let fork;
try {
  writeFileSync(dir + '/EntryAbility.ets', regular);
  fork = execFileSync('patch', ['--batch', '--silent', '--fuzz=0', '--output=-', 'EntryAbility.ets'], {
    cwd: dir, input: policy.slice(start).split('\n--- a/', 1)[0] + '\n', encoding: 'utf8',
  });
} finally {
  rmSync(dir, {recursive: true, force: true});
}

const levels = {MEMORY_LEVEL_MODERATE: 0, MEMORY_LEVEL_LOW: 1, MEMORY_LEVEL_CRITICAL: 2};
function fixture(source) {
  const preview = [], commands = [];
  class ContinuationAbility {
    xcomponentId = 'browser17';
    windowStage = {getMainWindowSync: () => ({})};
    getWindow() { return this.windowStage?.getMainWindowSync(); }
    nativeContext = {ExecuteCommand: (type, options) => commands.push([type, {...options}])};
  }
  const code = source.replace(/^import .*;$/gm, '').replace('export default ', '');
  const Entry = runInNewContext(stripTypeScriptTypes(code) + '\nEntryAbility', {
    ContinuationAbility, previewMemory: {notify: level => preview.push(level)},
    AbilityConstant: {MemoryLevel: levels}, ConfigData: {WINDOW_PREFIX: 'browser'}, CommandType: {kOpenURL: 6},
  });
  return {ability: new Entry(), preview, commands};
}

test('only a critical notice reaches the fork command, all notices reach preview', () => {
  for (const source of [regular, fork]) {
    const {ability, preview, commands} = fixture(source);
    const notices = [-1, levels.MEMORY_LEVEL_MODERATE, levels.MEMORY_LEVEL_LOW, 3, levels.MEMORY_LEVEL_CRITICAL];
    for (const level of notices) ability.onMemoryLevel(level);
    assert.deepEqual(preview, notices);
    assert.deepEqual(commands, source === regular ? [] : [[6, {
      url: 'critical', user_data: '17/phoneCriticalMemory', is_webapp: false, is_sync: false,
    }]]);
  }
});

test('ignore uninitialized or destroyed windows and native contexts during memory pressure', () => {
  for (const patch of [
    {windowStage: undefined}, {windowStage: {getMainWindowSync: () => undefined}},
    {windowStage: {getMainWindowSync() { throw Error('destroyed'); }}},
    {nativeContext: undefined}, {nativeContext: {}},
    {nativeContext: {ExecuteCommand() { throw Error('shutting down'); }}},
    ...['', 'browser', 'browser0', 'browser-1', 'browser1/new', 'other17'].map(xcomponentId => ({xcomponentId})),
  ]) {
    const {ability, preview, commands} = fixture(fork);
    Object.assign(ability, patch);
    ability.onMemoryLevel(levels.MEMORY_LEVEL_CRITICAL);
    assert.deepEqual(preview, [levels.MEMORY_LEVEL_CRITICAL]);
    assert.deepEqual(commands, []);
  }
});
