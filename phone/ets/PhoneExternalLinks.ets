import bundleManager from '@ohos.bundle.bundleManager';
import { BusinessError } from '@kit.BasicServicesKit';

export function externalTargetUrl(raw: string): string {
  const envelope = raw.indexOf('#want;');
  return envelope >= 0 && raw.endsWith(';end') ? raw.substring(0, envelope) : raw;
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
export function canOfferExternalLink(raw: string): boolean {
  if (!raw || /^(intent|android-app):/i.test(raw)) { return false; }
  const uri = externalTargetUrl(raw);
  if (isAppGalleryDetail(uri)) { return true; }
  try {
    return bundleManager.canOpenLink(uri);
  } catch (error) {
    return (error as BusinessError).code === 17700056;
  }
}
