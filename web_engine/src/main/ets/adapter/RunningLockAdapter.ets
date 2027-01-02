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
import { BaseAdapter } from '../common/BaseAdapter';
import LogUtil from '../utils/LogUtil';
import LogMethod from '../common/LogDecorator';
import { BusinessError } from '@ohos.base';
import window from '@ohos.window';
import { ContextAdapter } from './ContextAdapter';

const TAG: string = 'RunningLock';

@injectable()
export class RunningLockAdapter extends BaseAdapter {
  private ctxAdapter: ContextAdapter;
  // Blink creates independent blockers for each video and Screen Wake Lock.
  // WindowKit exposes a single boolean, not a counted lock.
  private requests: number = 0;
  private owner?: window.Window;
  private updates: Promise<void> = Promise.resolve();

  constructor(@inject(ContextAdapter) ctxAdapter: ContextAdapter) {
    super();
    this.ctxAdapter = ctxAdapter;
  }

  @LogMethod
  start() {
    this.requests++;
    if (this.owner) {
      return;
    }
    const target = this.ctxAdapter.getActiveProxy().getWindow();
    if (target) {
      this.owner = target;
      this.setKeepScreenOn(target, true);
    }
  }

  @LogMethod
  stop() {
    if (this.requests === 0 || --this.requests > 0) {
      return;
    }
    // Focus can change during playback. Release the window we actually locked.
    const target = this.owner;
    this.owner = undefined;
    if (target) {
      this.setKeepScreenOn(target, false);
    }
  }

  private setKeepScreenOn(target: window.Window, enabled: boolean): void {
    // Serialize rapid play/pause transitions, including asynchronous failures.
    this.updates = this.updates.then(() => target.setWindowKeepScreenOn(enabled))
      .catch((err: BusinessError) => {
        LogUtil.error(TAG, 'Failed to update screen wake lock: ' + err.code);
      });
  }
}
