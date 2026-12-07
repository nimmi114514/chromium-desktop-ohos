import bundleManager from '@ohos.bundle.bundleManager';
import { BusinessError } from '@kit.BasicServicesKit';

export function externalTargetUrl(raw: string): string {
  const envelope = raw.indexOf('#want;');
  return envelope >= 0 && raw.endsWith(';end') ? raw.substring(0, envelope) : raw;
}

// The system only permits canOpenLink for declared querySchemes. A user
// following another custom scheme can still choose to try the system handler.
export function canOfferExternalLink(raw: string): boolean {
  if (!raw || /^(intent|android-app):/i.test(raw)) { return false; }
  try {
    return bundleManager.canOpenLink(externalTargetUrl(raw));
  } catch (error) {
    return (error as BusinessError).code === 17700056;
  }
}
