// Run with node --test phone/tests/external_links.mjs (Node 22.13+).
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const code = readFileSync(new URL('../ets/PhoneExternalLinks.ets', import.meta.url), 'utf8')
    .replace(/^import .+;$/gm, '').replace(/^export /gm, '');
const load = new Function('bundleManager', stripTypeScriptTypes(code) +
    '\nreturn { canOfferExternalLink, externalTargetUrl, externalTargetAction, paymentBundle };');
const uri = 'store://appgallery.huawei.com/app/detail';

test('AppGallery requests the dedicated action and preserves the selected app and source', () => {
  const links = load({canOpenLink() { return false; }});
  for (const query of ['?id=com.tencent.mqq&source=share', '?channelId=1&id=com.tencent.wechat']) {
    const link = uri + query;
    assert.equal(links.canOfferExternalLink(link), true);
    assert.equal(links.externalTargetAction(link), 'ohos.want.action.appdetail');
    assert.equal(links.externalTargetUrl(link + '#want;S.unrelated=test;end'), link);
  }
});

test('other hosts, paths and schemes retain normal handler checks', () => {
  const links = load({canOpenLink() { return false; }});
  for (const link of [uri, uri + '?id=', uri + '?ref=id=com.example',
      uri.replace('store:', 'https:') + '?id=com.example',
      uri.replace('.com/', '.com.example.org/') + '?id=com.example',
      uri.replace('.com/', '.com@other.test/') + '?id=com.example',
      uri.replace('/detail', '/search') + '?id=com.example',
      'other://example.org/#want;S.market_referrer=store%3A%2F%2Fappgallery.huawei.com;end']) {
    assert.equal(links.canOfferExternalLink(link), false);
    assert.equal(links.externalTargetAction(link), 'ohos.want.action.viewData');
  }
});

test('installed apps still open and Android intent URLs stay blocked', () => {
  const links = load({canOpenLink() { return true; }});
  assert.equal(links.canOfferExternalLink('baidu://test'), true);
  assert.equal(links.canOfferExternalLink('intent://test'), false);
  assert.equal(links.canOfferExternalLink('android-app://test'), false);
});

test('payment redirects use installed handlers only and preserve opaque merchant parameters', () => {
  const seen = [];
  const links = load({canOpenLink(uri) { seen.push(uri); return true; }});
  const missing = load({canOpenLink() { return false; }});
  const query = '?test=%2F%3B%23%3D&a=a+b&empty=&a=2';
  for (const [prefix, app] of [['weixin://wap/pay','com.tencent.wechat'],
      ['alipays://platformapi/startapp','com.alipay.mobile.client']]) {
    const uri = prefix + query;
    assert.equal(links.canOfferExternalLink(uri, true),true);
    assert.equal(seen.at(-1), uri);
    assert.equal(links.paymentBundle(uri), app);
    assert.equal(missing.canOfferExternalLink(uri, true),false);
    assert.equal(links.externalTargetAction(uri),'ohos.want.action.viewData');
  }
  assert.equal(links.externalTargetUrl('alipay://platformapi/startapp' + query),
    'alipays://platformapi/startapp' + query);
  for (const uri of ['weixin://wap/pay','weixin://other/pay?q','weixin://wap/payExtra?q',
      'alipays://platformapi@other/startapp?q','alipays://platformapi/startapp?q#evil',
      'baidu://test','store://appgallery.huawei.com/app/detail?id=com.example']) {
    assert.equal(links.canOfferExternalLink(uri, true),false);
  }
  assert.equal(seen.length,2);
  const schemes = JSON.parse(readFileSync(new URL('../module.json5',import.meta.url))).module.querySchemes;
  for (const scheme of ['weixin','alipay','alipays']) assert.ok(schemes.includes(scheme));
});

test('only exact payment intents translate to a scheme, no Android extras or fallback launch', () => {
  const links = load({canOpenLink() {return true;}});
  const wx = 'intent://wap/pay?x=a%26b#Intent;scheme=weixin;package=com.tencent.mm;end';
  const ali = 'intent://platformapi/startapp?q=a+b#Intent;scheme=alipays;package=com.eg.android.AlipayGphone;S.browser_fallback_url=https%3A%2F%2Fexample.invalid;end';
  assert.equal(links.externalTargetUrl(wx),'weixin://wap/pay?x=a%26b');
  assert.equal(links.externalTargetUrl(ali),'alipays://platformapi/startapp?q=a+b');
  for (const uri of [wx,ali]) assert.equal(links.canOfferExternalLink(uri,true),true);
  for (const raw of [wx.replace('com.tencent.mm','com.eg.android.AlipayGphone'),wx+'x',
    wx.replace('wap/','other/'),wx.replace(';end',';component=evil;end'),
    wx.replace(';end',';scheme=weixin;end'),ali.replace('alipays','https'),
    'intent://wap/pay?x#Intent;scheme=weixin;action=bad;end','android-app://com.tencent.mm']) {
    assert.equal(links.externalTargetUrl(raw),'');
    assert.equal(links.canOfferExternalLink(raw),false);
  }
});
