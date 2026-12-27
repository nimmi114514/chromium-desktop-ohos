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

import { inject, injectable } from 'inversify';
import { common, Want, wantConstant } from '@kit.AbilityKit';

import { BaseAdapter } from '../common/BaseAdapter';
import LaunchHelper from '../utils/LaunchHelper';
import { ContextAdapter } from './ContextAdapter';
import LogUtil from '../utils/LogUtil';

const TAG: string = 'ExternalProtocolAdapter';

@injectable()
export class ExternalProtocolAdapter extends BaseAdapter {
  private ctxAdapter: ContextAdapter;

  constructor(@inject(ContextAdapter) ctxAdapter: ContextAdapter) {
    super();
    this.ctxAdapter = ctxAdapter;
  }

  // The native protocol handler resolves supported Android wrappers before
  // looking up permission and showing the Views dialog. Never interpret raw
  // intents here (e.g. launches via a policy exemption) or log payment data.
  async openExternal(urlStr: string) {
    if (/^(intent|android-app):/i.test(urlStr)) { return; }
    const payment = /^(weixin:\/\/wap\/pay|alipays?:\/\/platformapi\/startapp)\?/i.test(urlStr);
    if (payment) {
      if (!/^(weixin:\/\/wap\/pay|alipays:\/\/platformapi\/startapp)\?[^#\s]+$/.test(urlStr)) { return; }
      const context = this.ctxAdapter.getActiveContext() as common.UIAbilityContext;
      if (!context) { return; }
      const target: Want = {
        action: 'ohos.want.action.viewData',
        bundleName: urlStr.startsWith('weixin:') ? 'com.tencent.wechat' : 'com.alipay.mobile.client',
        flags: wantConstant.Flags.FLAG_START_WITHOUT_TIPS,
        uri: urlStr
      };
      try {
        await context.startAbility(target);
      } catch {
        // Never try a fallback URL, app store or an unrelated handler.
        const ui = this.ctxAdapter.getActiveProxy()?.getWindow()?.getUIContext();
        ui?.getPromptAction().showToast({ message: $r('app.string.external_payment_open_failed') });
      }
      return;
    }
    let cleanURL = urlStr;
    const hashIndex = urlStr.indexOf('#');
    if (hashIndex !== -1) {
      cleanURL = urlStr.substring(0, hashIndex);
    }

    const want: Want = {
      flags: wantConstant.Flags.FLAG_START_WITHOUT_TIPS,
      uri: cleanURL,
      action: "ohos.want.action.viewData"
    }
    // Launch target app
    const launchResult = await LaunchHelper.AsyncLaunch(this.ctxAdapter.getActiveContext(), want);

    if (!launchResult) {
      let marketReferrer: undefined | string;
      const hash = urlStr.substring(hashIndex + 1);
      const match = hash.match(/want;(.*?);end/);
      if (match) {
        const payload = match[1];
        const pairs = payload.split(';');
        for (const pair of pairs) {
          if (pair.startsWith('S.market_referrer=')) {
            try {
              marketReferrer = decodeURIComponent(pair.slice('S.market_referrer='.length));
              if (!marketReferrer.startsWith('store://')) {
                marketReferrer = undefined;
                throw new Error('Invalid market referrer scheme.');
              }
              break;
            } catch (err) {
              LogUtil.error(TAG, `Failed to decode market referrer. ${err.name}: ${err.message}`);
            }
          }
        }
      }
      if (marketReferrer) {
        const jumpToStore: Want = {
          action: 'ohos.want.action.viewData',
          uri: marketReferrer,
        };
        // Failed to launch the target app, fallback to launching the app store
        LaunchHelper.Launch(this.ctxAdapter.getActiveContext(), jumpToStore);
      }
    }
  }
}
