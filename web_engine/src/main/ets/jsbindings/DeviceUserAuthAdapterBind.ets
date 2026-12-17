/*
 * Copyright (c) 2023-2025 Haitai FangYuan Co., Ltd.
 * Redistribution and use in source and binary forms, with or without modification,
 * are permitted provided that the following conditions are met:
 *
 * 1. Redistributions of source code must retain the above copyright notice, this list of
 *    conditions and the following disclaimer.
 *
 * 2. Redistributions in binary form must reproduce the above copyright notice, this list
 *    of conditions and the following disclaimer in the documentation and/or other materials
 *    provided with the distribution.
 *
 * 3. Neither the name of the copyright holder nor the names of its contributors may be used
 *    to endorse or promote products derived from this software without specific prior written
 *    permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
 * "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO,
 * THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
 * PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR
 * CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
 * EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
 * PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS;
 * OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
 * WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
 * OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
 * ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */

import { common } from '@kit.AbilityKit';
import { ContextAdapter } from '../adapter/ContextAdapter';
import { cableAvailable, PhoneCable } from '../passkeys/PhoneCable';
import { PhoneGpmVerification } from '../passkeys/PhoneGpmVerification';
import JsBindingUtils from '../utils/JsBindingUtils';
import Inject from '../common/InjectModule';
import lazy { DeviceUserAuthAdapter } from '../adapter/DeviceUserAuthAdapter';

function implDeviceUserAuthAdapter(): DeviceUserAuthAdapter {
  return Inject.getOrCreate(DeviceUserAuthAdapter);
}

function startUserAuth(prompt_string: string, callback: Function, enableBiom: boolean, biomType: number) {
  implDeviceUserAuthAdapter().startUserAuth(prompt_string, callback, enableBiom, biomType);
}

function checkBiometricAvailable(callback: (result: boolean, authType: number) => void) {
  implDeviceUserAuthAdapter().checkBiometricAvailable(callback);
}

const verification = new PhoneGpmVerification();
const activeScans = new Map<number, PhoneCable>();

function notice(event: string): void {
  let message = '未能使用鸿蒙系统通行密钥';
  switch (event) {
    case 'systemSaved': message = '通行密钥已保存到鸿蒙系统'; break;
    case 'systemPermission': message = '此版本未获得系统通行密钥授权'; break;
    case 'systemTimeout': message = '验证已超时，请重试'; break;
    case 'systemFull': message = '系统通行密钥存储空间不足'; break;
    case 'systemNoMatch': message = '没有与此网站匹配的系统通行密钥'; break;
    case 'systemExists': message = '此通行密钥已保存在鸿蒙系统中'; break;
    case 'systemIntegrity': message = '设备未通过系统完整性检查'; break;
  }
  const ui = Inject.getOrCreate(ContextAdapter).getActiveProxy()?.getWindow()?.getUIContext();
  ui?.getPromptAction().showToast({ message });
}

function verify(id: string, operation: string, alias: string, data: string,
  reply: (result: string) => void): void {
  const foreground = (): boolean => !!Inject.getOrCreate(ContextAdapter).getActiveContext();
  verification.run({ id, operation, alias, data }, true, foreground)
    .then(reply, () => reply(''));
}

function stopScan(id: number): void {
  activeScans.get(id)?.stop();
  activeScans.delete(id);
}

function scan(id: number, receive: (value: string) => void): void {
  stopScan(id);
  const context = Inject.getOrCreate(ContextAdapter).getActiveContext() as common.UIAbilityContext;
  if (!context) {
    receive('failed');
    return;
  }
  const scanner = new PhoneCable();
  activeScans.set(id, scanner);
  const send = (value: string): void => {
    if (activeScans.get(id) === scanner) { receive(value); }
  };
  scanner.start(context, true, send, send);
}

export class DeviceUserAuthAdapterBind {
  static bind() {
    JsBindingUtils.bindFunction('Passkey.Verify', verify);
    JsBindingUtils.bindFunction('Passkey.Notice', notice);
    if (cableAvailable()) {
      JsBindingUtils.bindFunction('Passkey.Scan', scan);
      JsBindingUtils.bindFunction('Passkey.StopScan', stopScan);
    }
    JsBindingUtils.bindFunction("DeviceUserAuthAdapter.StartUserAuth", startUserAuth);
    JsBindingUtils.bindFunction("DeviceUserAuthAdapter.CheckBiometricAvailable", checkBiometricAvailable);
    JsBindingUtils.bindFunction("DeviceUserAuthAdapter.CheckScreenLockAvailable",
      (callback: (result: boolean) => void) => implDeviceUserAuthAdapter().checkScreenLockAvailable(callback));
  }
}
