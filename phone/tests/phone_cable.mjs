// Run with Node 22.13+ using node --test phone/tests/phone_cable.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../../web_engine/src/main/ets/passkeys/PhoneCable.ets', import.meta.url), 'utf8');
const load = Function('ble', 'access', 'abilityAccessCtrl', 'canIUse', 'setTimeout', 'clearTimeout',
  stripTypeScriptTypes(source.replace(/^import .*$/mg, '').replaceAll('export ', '')) +
  '\nreturn {cableAvailable, cableAdverts, PhoneCable};');
const data = Uint8Array.from({length: 20}, (_, i) => i);
const hex = Buffer.from(data).toString('hex');
const ad = (...bytes) => ({data: Uint8Array.from(bytes).buffer});
const fido = ad(2, 1, 6, 23, 0x16, 0xf9, 0xff, ...data, 0);

test('only exact caBLE service data reaches Chromium, including legacy scan records', () => {
  const {cableAdverts} = load();
  assert.deepEqual(cableAdverts(fido), [hex]);
  assert.deepEqual(cableAdverts(ad(23, 0x16, 0xe2, 0xfd, ...data)), [hex]);
  const serviceDataMap = new Map([['0000FFF9-0000-1000-8000-00805F9B34FB', data]]);
  assert.deepEqual(cableAdverts({...ad(), serviceDataMap}), [hex]);
  assert.deepEqual(cableAdverts({...fido, serviceDataMap}), [hex]);
  for (const record of [ad(0), ad(23, 0x16, 0xf9, 0xff, 1), ad(23, 0xff, 0xf9, 0xff, ...data),
                        ad(23, 0x16, 0xff, 0xf9, ...data), ad(22, 0x16, 0xf9, 0xff, ...data)]) {
    assert.deepEqual(cableAdverts(record), []);
  }
});

function fixture() {
  const states = [], sent = [];
  const api = {
    allowed: false, on: true, stops: 0,
    async requestPermissionsFromUser() { return {authResults:[api.allowed ? 0 : -1]}; },
    checkAccessTokenSync() { return api.allowed ? 0 : -1; }
  };
  const ble = {
    ScanDuty:{SCAN_MODE_LOW_LATENCY:2},
    createBleScanner() {
      return {
        on(_, fn) { api.receive = fn; },
        off() {}, async startScan() { await api.pending; },
        async stopScan() { api.stops++; }
      };
    }
  };
  const access = {
    BluetoothState:{STATE_ON:2}, getState: () => api.on ? 2 : 0,
    on(_, fn) { api.change = fn; }, off() {}
  };
  const {PhoneCable, cableAvailable} = load(ble, access, {createAtManager:()=>api},
    () => true, cb => { api.expire = cb; return 1; }, () => {});
  assert.equal(cableAvailable(), true);
  const scanner = new PhoneCable();
  const start = (ask = false) => scanner.start({applicationInfo:{accessTokenId:1}}, ask,
    state => states.push(state), advert => sent.push(advert));
  return {api,states,sent,scanner,start};
}

test('permission refusal and power-off withhold the QR and allow retry', async () => {
  const {api, states, start, sent} = fixture();
  await start();
  assert.equal(states.at(-1),'permission');
  await start(true);
  assert.equal(states.at(-1),'denied');
  assert.equal(api.receive,undefined);
  api.allowed = true;
  api.on = false;
  await start();
  assert.equal(states.at(-1),'off');
  api.on = true;
  await start();
  assert.equal(states.at(-1),'scanning');
  api.receive({scanResult:[fido, fido]});
  api.change(0);
  assert.equal(states.at(-1),'off');
  assert.equal(api.stops,1);
  api.receive({scanResult:[fido]});
  assert.deepEqual(sent,[hex]);
  await start();
  api.expire();
  assert.equal(states.at(-1),'expired');
  assert.equal(api.stops,2);
});

test('a closed sheet cannot reactivate a late scanner or deliver a result',async () => {
  const {api,states,sent,scanner,start} = fixture();
  api.allowed = true;
  let release;
  api.pending = new Promise(resolve => {release = resolve;});
  const pending = start();
  scanner.stop();
  release();
  await pending;
  api.receive({scanResult:[fido]});
  assert.deepEqual(sent,[]);
  assert.deepEqual(states,['starting']);
  assert.ok(api.stops >= 1);
});
