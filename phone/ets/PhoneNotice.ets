import { common } from '@kit.AbilityKit';

export const PHONE_NOTICE_EVENT = 'chromium.phone.snackbar';

export function showPhoneNotice(context: common.Context | undefined, message: ResourceStr): void {
  context?.eventHub.emit(PHONE_NOTICE_EVENT, message);
}
