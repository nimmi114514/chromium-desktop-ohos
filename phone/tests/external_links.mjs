// Run with node --test phone/tests/external_links.mjs (Node 22.13+).
import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const code = readFileSync(new URL('../ets/PhoneExternalLinks.ets', import.meta.url), 'utf8')
    .replace(/^import .+;$/gm, '').replace(/^export /gm, '');
const load = new Function('bundleManager', stripTypeScriptTypes(code) +
    '\nreturn { canOfferExternalLink, externalTargetUrl, externalTargetAction };');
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
