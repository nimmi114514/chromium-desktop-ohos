// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { huks } from '@kit.UniversalKeystoreKit';
import { userAuth } from '@kit.UserAuthenticationKit';

export interface GoogleVerification {
  id: string;
  operation: string;
  alias: string;
  data: string;
}

function methods(): userAuth.UserAuthType[] {
  const available: userAuth.UserAuthType[] = [];
  for (const type of [userAuth.UserAuthType.FINGERPRINT, userAuth.UserAuthType.FACE]) {
    try {
      userAuth.getAvailableStatus(type, userAuth.AuthTrustLevel.ATL3);
      available.push(type);
    } catch {}
  }
  return available;
}

export function biometricAvailable(): boolean {
  return methods().length > 0;
}

function signingProperties(): huks.HuksParam[] {
  return [
    { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_ECC },
    { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_ECC_KEY_SIZE_256 },
    { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_SIGN },
    { tag: huks.HuksTag.HUKS_TAG_DIGEST, value: huks.HuksKeyDigest.HUKS_DIGEST_SHA256 }
  ];
}

async function generate(alias: string): Promise<void> {
  const types = methods();
  let flags = 0;
  if (types.includes(userAuth.UserAuthType.FINGERPRINT)) {
    flags |= huks.HuksUserAuthType.HUKS_USER_AUTH_TYPE_FINGERPRINT;
  }
  if (types.includes(userAuth.UserAuthType.FACE)) {
    flags |= huks.HuksUserAuthType.HUKS_USER_AUTH_TYPE_FACE;
  }
  if (!flags) { throw new Error('No biometrics enrolled'); }
  const properties = signingProperties();
  properties.push({ tag: huks.HuksTag.HUKS_TAG_KEY_OVERRIDE, value: false });
  properties.push({ tag: huks.HuksTag.HUKS_TAG_USER_AUTH_TYPE, value: flags });
  properties.push({ tag: huks.HuksTag.HUKS_TAG_KEY_AUTH_ACCESS_TYPE,
    value: huks.HuksAuthAccessType.HUKS_AUTH_ACCESS_INVALID_NEW_BIO_ENROLL });
  properties.push({ tag: huks.HuksTag.HUKS_TAG_CHALLENGE_TYPE,
    value: huks.HuksChallengeType.HUKS_CHALLENGE_TYPE_NORMAL });
  await huks.generateKeyItem(alias, { properties });
}

// Each signature requires a fresh HUKS session and its own UserIAM token.
// Keep both the token and the private key out of the browser command channel.
export class PhoneGpmVerification {
  private cancelAuth?: () => void;
  private busy: boolean = false;
  private epoch: number = 0;
  private codec: util.Base64Helper = new util.Base64Helper();

  cancel(): void {
    this.epoch++;
    if (this.cancelAuth) { this.cancelAuth(); }
  }

  private authenticate(challenge: Uint8Array): Promise<Uint8Array | undefined> {
    // UserIAM on some devices rejects a combined face + fingerprint
    // widget. Request one enrolled factor, preferring fingerprint.
    const authType = methods().slice(0, 1);
    if (!authType.length || !challenge.length || challenge.length > 32) {
      return Promise.resolve(undefined);
    }
    const auth = userAuth.getUserAuthInstance({
      challenge, authType, authTrustLevel: userAuth.AuthTrustLevel.ATL3
    }, { title: '验证身份以使用 Google 通行密钥' });
    return new Promise<Uint8Array | undefined>((resolve) => {
      let completed = false;
      let timer: number = -1;
      const done = (token?: Uint8Array): void => {
        if (completed) { return; }
        completed = true;
        clearTimeout(timer);
        this.cancelAuth = undefined;
        try { auth.off('result'); } catch {}
        resolve(token);
      };
      const stop = (): void => {
        done();
        try { auth.cancel(); } catch {}
      };
      this.cancelAuth = stop;
      timer = setTimeout(stop, 55000);
      try {
        auth.on('result', {
          onResult: (result: userAuth.UserAuthResult): void => {
            if (result.result !== userAuth.UserAuthResultCode.SUCCESS || !result.token?.length) {
              console.warn('GPM biometric authentication incomplete (' + result.result + ')');
            }
            done(result.result === userAuth.UserAuthResultCode.SUCCESS ? result.token : undefined);
          }
        });
        auth.start();
      } catch (err) {
        console.warn('GPM biometric start failed (' + (err as BusinessError).code + ')');
        stop();
      }
    });
  }

  private async sign(request: GoogleVerification, current: () => boolean): Promise<string> {
    if (this.busy || !current()) { return 'cancel'; }
    const data = this.codec.decodeSync(request.data);
    if (data.length !== 64) { return ''; }
    const epoch = this.epoch;
    const properties = signingProperties();
    this.busy = true;
    let handle: number | undefined = undefined;
    let token: Uint8Array | undefined = undefined;
    try {
      const session = await huks.initSession(request.alias, { properties });
      handle = session.handle;
      if (!session.challenge || epoch !== this.epoch || !current()) { return 'cancel'; }
      token = await this.authenticate(session.challenge);
      if (!token?.length || epoch !== this.epoch || !current()) { return 'cancel'; }
      const result = await huks.finishSession(handle, { properties, inData: data }, token);
      handle = undefined;
      if (epoch !== this.epoch || !current() || !result.outData?.length) { return 'cancel'; }
      return this.codec.encodeToStringSync(result.outData);
    } finally {
      token?.fill(0);
      if (handle !== undefined) {
        try { await huks.abortSession(handle, { properties: [] }); } catch {}
      }
      this.busy = false;
    }
  }

  async run(request: GoogleVerification, enabled: boolean, current: () => boolean): Promise<string> {
    if (!/^[A-F0-9]{32}$/.test(request.id)) { return ''; }
    if (request.operation === 'available') {
      return enabled && biometricAvailable() ? 'yes' : '';
    }
    if (!/^gpm_uv_[A-F0-9]{32}$/.test(request.alias)) { return ''; }
    const empty: huks.HuksOptions = { properties: [] };
    let created = false;
    try {
      if (request.operation === 'delete') {
        await huks.deleteKeyItem(request.alias, empty);
        return 'yes';
      }
      if (request.operation === 'sign') {
        return await this.sign(request, current);
      }
      if (request.operation === 'create') {
        if (!enabled || await huks.hasKeyItem(request.alias, empty)) { return ''; }
        await generate(request.alias);
        created = true;
      } else if (request.operation !== 'get') {
        return '';
      }
      const publicKey = (await huks.exportKeyItem(request.alias, empty)).outData;
      if (!publicKey?.length) { throw new Error('Missing public key'); }
      return this.codec.encodeToStringSync(publicKey);
    } catch (error) {
      if (created) {
        try { await huks.deleteKeyItem(request.alias, empty); } catch {}
      }
      // No auth results, aliases or challenge data in logs.
      const code = (error as BusinessError).code;
      console.warn('GPM verification ' + request.operation + ' failed (' + code + ')');
      return '';
    }
  }
}
