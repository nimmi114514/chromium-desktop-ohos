// Node 22.13+ exercises the real ArkTS verifier with platform calls substituted.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../../web_engine/src/main/ets/passkeys/PhoneGpmVerification.ets', import.meta.url), 'utf8');
const create = Function('huks', 'userAuth', 'util', 'console',
  stripTypeScriptTypes(source.replace(/^import .*$/mg, '').replaceAll('export ', '')) +
  '\nreturn new PhoneGpmVerification();');
const name = 'gpm_uv_' + 'B'.repeat(32);
const envelope = { id: 'A'.repeat(32), alias: name, data: Buffer.alloc(64, 7).toString('base64') };
const request = operation => ({...envelope, operation});
const ok = () => true;
const bytes = new Uint8Array([11, 22, 33]);
const challenge = Uint8Array.from({length: 32}, (_,i) => i);

function setup() {
  const result = { token: bytes.slice(), result: 0 };
  const calls = [];
  let complete;
  const auth = {
    UserAuthType: { FINGERPRINT: 2, FACE: 4 }, AuthTrustLevel: {ATL3: 3},
    UserAuthResultCode: {SUCCESS: 0}, getAvailableStatus() {},
    getUserAuthInstance(params) {
      calls.push(['challenge', params]);
      return {
        on(_, events) { complete = () => events.onResult(result); },
        off() {}, start() { if (!result.wait) complete(); }, cancel() {}
      };
    }
  };
  const values = new Proxy({}, {get: (_, key) => key});
  const huks = {
    HuksKeyAlg: values, HuksTag: values, HuksKeySize: values, HuksKeyPurpose: values,
    HuksKeyDigest: values, HuksAuthAccessType: values, HuksChallengeType: values,
    HuksUserAuthType: { HUKS_USER_AUTH_TYPE_FINGERPRINT: 1, HUKS_USER_AUTH_TYPE_FACE: 2 },
    async hasKeyItem() { return false; },
    async generateKeyItem(alias, options) { calls.push(['generate',alias,options]); },
    async deleteKeyItem(alias) { calls.push(['delete',alias]); },
    async exportKeyItem(alias) { calls.push(['export',alias]); return {outData:bytes}; },
    async initSession(alias) { calls.push(['init',alias]); return {handle:41, challenge}; },
    async finishSession(handle, opts, token) {
      calls.push(['finish',handle,opts.inData,token.slice()]);
      return {outData: bytes};
    },
    async abortSession(handle) { calls.push(['abort',handle]); }
  };
  const verifier = create(huks, auth, {Base64Helper: class {
    decodeSync(x) { return Buffer.from(x, 'base64'); }
    encodeToStringSync(x) { return Buffer.from(x).toString('base64'); }
  }}, {warn() {}});
  return {verifier, huks, auth, result, calls, complete:() => complete()};
}

test('only biometric, per-operation HUKS signing keys are generated', async () => {
  const {verifier, calls} = setup();
  assert.equal(await verifier.run(request('create'),true,ok), 'CxYh');
  const attrs = Object.fromEntries(calls[0][2].properties.map(p => [p.tag, p.value]));
  assert.equal(attrs.HUKS_TAG_USER_AUTH_TYPE,3);
  assert.equal(attrs.HUKS_TAG_KEY_OVERRIDE,false);
  assert.equal(attrs.HUKS_TAG_PURPOSE,'HUKS_KEY_PURPOSE_SIGN');
  assert.equal(attrs.HUKS_TAG_CHALLENGE_TYPE,'HUKS_CHALLENGE_TYPE_NORMAL');
  assert.equal(attrs.HUKS_TAG_KEY_AUTH_ACCESS_TYPE,'HUKS_AUTH_ACCESS_INVALID_NEW_BIO_ENROLL');
  assert.equal(attrs.HUKS_TAG_AUTH_TIMEOUT,undefined);
  assert.equal(await verifier.run(request('get'),true,ok),'CxYh');
  assert.equal(await verifier.run(request('delete'),false,ok),'yes');
  assert.deepEqual(calls.map(c => c[0]),['generate','export','export','delete']);
});

test('session challenge and user token authorize just the original enclave request', async () => {
  const {verifier, calls, result} = setup();
  assert.equal(await verifier.run(request('sign'),true,ok),'CxYh');
  assert.deepEqual(calls[1][1], {challenge,authType:[2],authTrustLevel:3});
  assert.deepEqual(calls[2],['finish',41,Buffer.alloc(64,7),bytes]);
  assert.ok(result.token.every(x => x === 0));
});

test('no token, cancellation and failed authentication never release a signature',async () => {
  for (const response of [{token:undefined},{result:1},{token:new Uint8Array(0)}]) {
    const {verifier, calls, result} = setup();
    Object.assign(result,response);
    assert.equal(await verifier.run(request('sign'),true,ok),'cancel');
    assert.deepEqual(calls.map(c=>c[0]),['init','challenge','abort']);
  }
});

test('page hide and a competing prompt invalidate pending replies',async () => {
  const {verifier,calls,result,complete} = setup();
  result.wait = true;
  const pending = verifier.run(request('sign'),true,ok);
  await new Promise(resolve=>setImmediate(resolve));
  assert.equal(await verifier.run(request('sign'),true,ok),'cancel');
  verifier.cancel();
  complete();
  assert.equal(await pending,'cancel');
  assert.deepEqual(calls.map(c=>c[0]),['init','challenge','abort']);
});

test('PIN fallback, no enrolled biometrics and unknown key names fail closed',async () => {
  const {verifier,auth,calls} = setup();
  assert.equal(await verifier.run(request('available'),true,ok),'yes');
  assert.equal(await verifier.run(request('available'),false,ok),'');
  for (const operation of ['delete','sign','get','create']) {
    assert.equal(await verifier.run({...request(operation),alias:'foreign'},true,ok),'');
  }
  auth.getAvailableStatus = () => { throw new Error(); };
  assert.equal(await verifier.run(request('available'),true,ok),'');
  assert.equal(await verifier.run(request('create'),true,ok),'');
  assert.equal(await verifier.run(request('sign'),true,()=>false),'cancel');
  assert.equal(await verifier.run({...request('sign'), data:'AA=='},true,ok),'');
  assert.deepEqual(calls,[]);
});

test('a device with only face enrolled uses the same factor for key creation and signing', async () => {
  const {verifier, auth, calls} = setup();
  auth.getAvailableStatus = type => {
    if (type !== auth.UserAuthType.FACE) throw new Error('Not enrolled');
  };
  assert.equal(await verifier.run(request('available'), true, ok), 'yes');
  assert.equal(await verifier.run(request('create'), true, ok), 'CxYh');
  const policy = calls[0][2].properties.find(p => p.tag === 'HUKS_TAG_USER_AUTH_TYPE');
  assert.equal(policy.value, 2);
  assert.equal(await verifier.run(request('sign'), true, ok), 'CxYh');
  assert.deepEqual(calls.find(c => c[0] === 'challenge')[1].authType, [auth.UserAuthType.FACE]);
});

test('a failed request can be retried and each new transaction prompts again', async () => {
  const {verifier, calls, result} = setup();
  result.result = 1;
  assert.equal(await verifier.run(request('sign'), true, ok), 'cancel');
  result.result = 0;
  for (const value of [8, 9]) {
    result.token = bytes.slice();
    const data = Buffer.alloc(64, value).toString('base64');
    assert.equal(await verifier.run({...request('sign'), data}, true, ok), 'CxYh');
  }
  assert.deepEqual(calls.map(c => c[0]), [
    'init', 'challenge', 'abort', 'init', 'challenge', 'finish', 'init', 'challenge', 'finish'
  ]);
  assert.deepEqual(calls.filter(c => c[0] === 'finish').map(c => c[2][0]), [8, 9]);
});
