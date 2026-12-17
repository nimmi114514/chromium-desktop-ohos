import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';

// A Want is externally constructible. It must match a short-lived, single-use
// ticket in this app's private cache. Never put an account or a URL in the Want.
const ticketName = '/phone-vault-start';

export function validVaultRequest(request: string): boolean {
  return /^[3-6pb]:[0-9]{1,5}$/.test(request);
}

export function consumeVaultRequest(directory: string, nonce: string): string {
  if (!nonce || !/^[0-9a-fA-F-]{36}$/.test(nonce)) { return ''; }
  const path = directory + ticketName;
  try {
    const data = fileIo.readTextSync(path).split('|');
    if (data.length !== 3 || data[0] !== nonce) { return ''; }
    fileIo.unlinkSync(path);
    const age = Date.now() - Number(data[1]);
    return age >= 0 && age < 60000 && validVaultRequest(data[2]) ? data[2] : '';
  } catch {
    return '';
  }
}

export function restartForVault(context: common.UIAbilityContext, request: string): void {
  const path = context.cacheDir + ticketName;
  const entering = validVaultRequest(request);
  const nonce = entering ? util.generateRandomUUID(true) : '';
  try {
    if (entering) {
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        const ticket = nonce + '|' + Date.now().toString() + '|' + request;
        if (fileIo.writeSync(file.fd, ticket) !== ticket.length) { throw new Error('Incomplete ticket'); }
        fileIo.fsyncSync(file.fd);
      } finally { fileIo.closeSync(file); }
    }
    context.getApplicationContext().restartApp({
      bundleName: context.abilityInfo.bundleName, abilityName: 'EntryAbility', parameters: { phoneVaultNonce: nonce }
    });
  } catch (err) {
    if (entering) {
      try { fileIo.unlinkSync(path); } catch {}
    }
    throw err as Error;
  }
}
