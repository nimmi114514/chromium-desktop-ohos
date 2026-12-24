import bundleManager from '@ohos.bundle.bundleManager';
import { BusinessError } from '@kit.BasicServicesKit';

// Only these two routes can use a click from a payment landing page.
// Do not decode, rebuild or log the merchant's query string.
export function paymentBundle(uri: string): string {
  if (/^weixin:\/\/wap\/pay\?[^#\s]+$/i.test(uri)) { return 'com.tencent.wechat'; }
  if (/^alipays:\/\/platformapi\/startapp\?[^#\s]+$/i.test(uri)) { return 'com.alipay.mobile.client'; }
  return '';
}

function paymentUri(uri: string): string {
  // On HarmonyOS the platformapi handler registers the plural scheme.
  return uri.replace(/^alipay:\/\/platformapi\/startapp\?/i, 'alipays://platformapi/startapp?');
}

function paymentIntent(raw: string): string {
  const match = /^intent:(\/\/[^#\s]+)#Intent;([^#]+);end$/.exec(raw);
  if (!match) { return ''; }
  let scheme = '';
  let app = '';
  for (const field of match[2].split(';')) {
    if (!scheme && /^scheme=(weixin|alipays?)$/.test(field)) { scheme = field.slice(7); }
    else if (!app && /^package=(com\.tencent\.mm|com\.eg\.android\.AlipayGphone)$/.test(field)) {
      app = field.slice(8);
    } else if (field !== 'action=android.intent.action.VIEW' && !field.startsWith('S.browser_fallback_url=')) {
      return '';
    }
  }
  const uri = paymentUri(scheme + ':' + match[1]);
  const expected = scheme === 'weixin' ? 'com.tencent.mm' : 'com.eg.android.AlipayGphone';
  return paymentBundle(uri) && (!app || app === expected) ? uri : '';
}

export function externalTargetUrl(raw: string): string {
  if (/^intent:/i.test(raw)) { return paymentIntent(raw); }
  if (/^android-app:/i.test(raw)) { return ''; }
  const envelope = raw.indexOf('#want;');
  return paymentUri(envelope >= 0 && raw.endsWith(';end') ? raw.substring(0, envelope) : raw);
}

// AppGallery detail links have a dedicated Ability action. canOpenLink only
// checks the generic handler, which can miss that action on some devices.
function isAppGalleryDetail(uri: string): boolean {
  return /^store:\/\/appgallery\.huawei\.com\/app\/detail\?(?:[^&#]*&)*id=[a-zA-Z0-9_.-]+(?:[&#]|$)/.test(uri);
}

export function externalTargetAction(raw: string): string {
  return isAppGalleryDetail(externalTargetUrl(raw)) ?
    'ohos.want.action.appdetail' : 'ohos.want.action.viewData';
}

// The system only permits canOpenLink for declared querySchemes. A user
// following another custom scheme can still choose to try the system handler.
export function canOfferExternalLink(raw: string, paymentRedirect: boolean = false): boolean {
  const uri = externalTargetUrl(raw);
  if (!uri || (paymentRedirect && !paymentBundle(uri))) { return false; }
  if (isAppGalleryDetail(uri)) { return true; }
  try {
    return bundleManager.canOpenLink(uri);
  } catch (error) {
    return (error as BusinessError).code === 17700056;
  }
}
