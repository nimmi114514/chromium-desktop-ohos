'use strict';

const scriptURL = new URL(self.location.href);
const kind = scriptURL.pathname.split('/').at(-1).replace('.js', '');
const base = new URL('../', scriptURL);
const channel = new BroadcastChannel(base.pathname);
const instance = crypto.randomUUID();
let working = false;

function report(id, state) {
  channel.postMessage({kind, id, state, instance});
}

async function receive(data) {
  if (data?.kind !== kind || typeof data.id !== 'string' ||
      !/^[\da-f-]{36}$/.test(data.id)) return;
  if (data.op === 'probe') {
    report(data.id, working ? 'working' : 'idle');
  } else if (data.op === 'task') {
    if (working) {
      report(data.id, 'busy');
      return;
    }
    working = true;
    report(data.id, 'working');
    try {
      const response = await fetch(new URL(`task/${kind}`, base), {
        method: 'POST', credentials: 'omit', signal: AbortSignal.timeout(20000)
      });
      report(data.id, response.status === 204 ? 'done' : 'failed');
    } catch (_) {
      report(data.id, 'failed');
    } finally {
      working = false;
    }
  }
}

if (kind === 'service') {
  self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
  self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));
  self.addEventListener('message', event => event.waitUntil(receive(event.data)));
} else {
  channel.onmessage = event => void receive(event.data);
  if (kind === 'shared') {
    self.addEventListener('connect', event => event.ports[0].start());
  }
}
