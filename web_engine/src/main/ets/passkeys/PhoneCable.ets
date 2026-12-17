// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { access, ble } from '@kit.ConnectivityKit';

export type CableState = 'starting' | 'permission' | 'denied' | 'off' | 'scanning' | 'failed' | 'expired';

export function cableAvailable(): boolean {
  return canIUse('SystemCapability.Communication.Bluetooth.Core') && typeof ble.createBleScanner === 'function';
}

function service(uuid: string): boolean {
  const id = uuid.toLowerCase();
  return id === 'fde2' || id === 'fff9' || id === '0000fde2-0000-1000-8000-00805f9b34fb' ||
    id === '0000fff9-0000-1000-8000-00805f9b34fb';
}

function encode(data: Uint8Array): string {
  let result = '';
  for (const byte of data) { result += byte.toString(16).padStart(2, '0'); }
  return result;
}

// API 22 added decoded service data. Older scan reports contain Bluetooth
// AD structures, including variable-length flags, names and other services.
export function cableAdverts(result: ble.ScanResult): string[] {
  const values = new Set<string>();
  result.serviceDataMap?.forEach((data: Uint8Array, uuid: string) => {
    if (service(uuid) && data.length === 20) { values.add(encode(data)); }
  });
  const bytes = new Uint8Array(result.data);
  let offset = 0;
  while (offset < bytes.length) {
    const size = bytes[offset];
    const next = offset + 1 + size;
    if (!size || next > bytes.length) { break; }
    if (size === 23 && bytes[offset + 1] === 0x16) {
      const uuid = bytes[offset + 2] | (bytes[offset + 3] << 8);
      if (uuid === 0xfff9 || uuid === 0xfde2) { values.add(encode(bytes.subarray(offset + 4, next))); }
    }
    offset = next;
  }
  return Array.from(values);
}

// One BLE scanner per visible WebAuthn QR sheet. Never forward Bluetooth
// addresses, device names, RSSI, or unrelated service data to the browser.
export class PhoneCable {
  private scanner?: ble.BleScanner;
  private epoch: number = 0;
  private timer: number = -1;
  private listening: boolean = false;
  private active: boolean = false;
  private seen: Set<string> = new Set();
  private update: (state: CableState) => void = () => {};
  private send: (advert: string) => void = () => {};

  private receive = (report: ble.ScanReport): void => {
    if (!this.active) { return; }
    for (const result of report.scanResult) {
      for (const advert of cableAdverts(result)) {
        if (this.seen.has(advert) || this.seen.size >= 256) { continue; }
        this.seen.add(advert);
        this.send(advert);
      }
    }
  };

  private power = (state: access.BluetoothState): void => {
    if (state !== access.BluetoothState.STATE_ON) {
      this.stop();
      this.update('off');
    }
  };

  stop(): void {
    this.epoch++;
    this.active = false;
    clearTimeout(this.timer);
    if (this.listening) {
      try { access.off('stateChange', this.power); } catch {}
      this.listening = false;
    }
    const scanner = this.scanner;
    this.scanner = undefined;
    if (scanner) {
      try { scanner.off('BLEDeviceFind', this.receive); } catch {}
      this.release(scanner);
    }
    this.seen.clear();
  }

  private async release(scanner: ble.BleScanner): Promise<void> {
    try { await scanner.stopScan(); } catch {}
  }

  async start(context: common.UIAbilityContext, ask: boolean, update: (state: CableState) => void,
    send: (advert: string) => void): Promise<void> {
    this.stop();
    const epoch = this.epoch;
    this.update = update;
    this.send = send;
    update('starting');
    try {
      const manager = abilityAccessCtrl.createAtManager();
      const granted = manager.checkAccessTokenSync(context.applicationInfo.accessTokenId,
        'ohos.permission.ACCESS_BLUETOOTH') === 0;
      if (!granted) {
        if (!ask) { update('permission'); return; }
        const permission = await manager.requestPermissionsFromUser(context, ['ohos.permission.ACCESS_BLUETOOTH']);
        if (epoch !== this.epoch) { return; }
        if (permission.authResults[0] !== 0) { update('denied'); return; }
      }
      if (access.getState() !== access.BluetoothState.STATE_ON) { update('off'); return; }
      access.on('stateChange', this.power);
      this.listening = true;
      const scanner = ble.createBleScanner();
      this.scanner = scanner;
      scanner.on('BLEDeviceFind', this.receive);
      // Service-data-only advertisements may omit the service UUID list.
      // Match AD type 0x16 above rather than filtering on that optional list.
      await scanner.startScan([{}], { interval: 0, dutyMode: ble.ScanDuty.SCAN_MODE_LOW_LATENCY });
      if (epoch !== this.epoch) { this.release(scanner); return; }
      this.active = true;
      this.timer = setTimeout(() => {
        this.stop();
        update('expired');
      }, 120000);
      update('scanning');
    } catch {
      if (epoch !== this.epoch) { return; }
      this.stop();
      update('failed');
    }
  }
}
