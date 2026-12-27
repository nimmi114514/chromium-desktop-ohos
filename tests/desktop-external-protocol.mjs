import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL(
  '../web_engine/src/main/ets/adapter/ExternalProtocolAdapter.ets', import.meta.url), 'utf8');
const method = source.slice(source.indexOf('  async openExternal('), source.lastIndexOf('}'));

function setup(installed = true) {
  const launches = [], notices = [], generic = [], stores = [];
  const context = {
    async startAbility(want) {
      launches.push({ ...want });
      if (!installed) throw new Error('no handler');
    }
  };
  const adapter = runInNewContext(stripTypeScriptTypes('new class { ' + method + ' }'), {
    wantConstant: { Flags: {FLAG_START_WITHOUT_TIPS: 2} },
    $r: id => id,
    LaunchHelper: {
      async AsyncLaunch(_ctx, want) { generic.push(want.uri); return installed; },
      Launch(_ctx, want) { stores.push(want.uri); }
    }
  });
  const ui = {getPromptAction() { return {showToast: toast => notices.push(toast.message)}; }};
  adapter.ctxAdapter = {
    getActiveContext: () => context,
    getActiveProxy: () => ({getWindow: () => ({getUIContext: () => ui})})
  };
  return {open: url => adapter.openExternal(url), launches, notices, generic, stores};
}

test('desktop payment dispatch binds the exact handler and preserves the merchant query', async () => {
  const {open, launches, notices, generic} = setup();
  for (const [prefix, bundleName] of [
    ['weixin://wap/pay', 'com.tencent.wechat'],
    ['alipays://platformapi/startapp', 'com.alipay.mobile.client']
  ]) {
    const uri = prefix + '?test=%2F%3B%23%3D&a=a+b&empty=&a=2';
    await open(uri);
    assert.deepEqual(launches.at(-1), {uri, bundleName, flags: 2, action: 'ohos.want.action.viewData'});
  }
  assert.equal(launches.length, 2);
  assert.equal(generic.length + notices.length, 0);
});

test('raw intents cannot skip native validation or launch a fallback', async () => {
  const {open, launches, generic, stores} = setup(false);
  for (const raw of [
    'intent://wap/pay?test=1#Intent;scheme=weixin;end',
    'intent://platformapi/startapp?q#Intent;scheme=alipays;S.browser_fallback_url=https%3A%2F%2Fexample.test;end',
    'android-app://com.tencent.mm',
    'weixin://wap/pay?',
    'weixin://wap/pay?q#unexpected',
    'alipay://platformapi/startapp?q',
    'alipays://platformapi/startapp?q#want;S.market_referrer=store%3A%2F%2Fexample;end'
  ]) await open(raw);
  assert.equal(launches.length + generic.length + stores.length, 0);
});

test('missing payment app produces a local message without trying another handler', async () => {
  const {open, launches, notices, generic, stores} = setup(false);
  await open('weixin://wap/pay?test=1');
  assert.deepEqual(notices, ['app.string.external_payment_open_failed']);
  assert.equal(launches.length, 1);
  assert.equal(generic.length + stores.length, 0);
});

test('ordinary custom schemes retain the desktop handler and market fallback', async () => {
  const {open, launches, generic, stores} = setup(false);
  await open('other://action?q=1#want;S.market_referrer=store%3A%2F%2Fexample;end');
  assert.deepEqual(generic, ['other://action?q=1']);
  assert.deepEqual(stores, ['store://example']);
  assert.equal(launches.length, 0);
});
