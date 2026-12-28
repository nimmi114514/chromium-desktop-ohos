'use strict';

const scriptURL = new URL(self.location.href);
const kind = scriptURL.pathname.split('/').at(-1).replace('.js', '');
const base = new URL('../', scriptURL);
const relayFor = kind === 'relayafter' ? 'after' : kind === 'relaypair' ? 'forwardpair' :
  kind === 'relay' ? 'forward' : kind === 'relayshared' ? 'forwardshared' : null;
const pairPorts = kind === 'forwardpair' ? new Map() : null;
const channel = relayFor ? null : new BroadcastChannel(base.pathname);
const instance = crypto.randomUUID();
let ownerPort = kind === 'forward' ? self : null;
let working = false;

function report(id, state) {
  channel.postMessage({kind, id, state, instance});
  if (kind === 'after' && state === 'accepted') self.postMessage({kind, id, state, instance});
  if (ownerPort && state === 'done') {
    // Only the original document receives the private reply. The observer
    // gets broadcasts but never connects to the SharedWorker.
    ownerPort.postMessage({kind, id, state, instance});
  }
  if (pairPorts && state === 'done') {
    for (const port of pairPorts.values()) port.postMessage({kind, id, state, instance});
  }
}

async function receive(data) {
  if (kind === 'forwardshared' && !ownerPort) return;
  if (data?.kind !== kind || typeof data.id !== 'string' ||
      !/^[\da-f-]{36}$/.test(data.id)) return;
  if (pairPorts && pairPorts.size !== 2) {
    if (data.op === 'probe' || data.op === 'task') report(data.id, 'waiting');
    return;
  }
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
        method: 'POST', credentials: 'omit', signal: AbortSignal.timeout(ownerPort || pairPorts ? 30000 : 20000)
      });
      if (kind === 'after') {
        report(data.id, response.status === 202 ? 'accepted' : 'failed');
      } else {
        report(data.id, response.status === 204 ? 'done' : 'failed');
      }
    } catch (_) {
      report(data.id, 'failed');
    } finally {
      working = false;
    }
  }
}

async function hasControlledClients() {
  try {
    // Observe only presence within this trial's scope. The observer lives
    // outside that scope. No client URLs, IDs or data leave this callback.
    return (await self.clients.matchAll({type: 'all', includeUncontrolled: false})).length > 0;
  } catch {
    return undefined;
  }
}

async function completeAfterReply(target) {
  const before = await hasControlledClients();
  const options = {method: 'POST', credentials: 'omit', redirect: 'error',
                   headers: {'X-Worker-Relay': '1'}};
  let outcome = 'failed';
  try {
    // A fresh empty POST, owned by this SW and independent of the original
    // loader's signal. No automatic retries or intermediate keepalives.
    const response = await fetch(target, {...options, signal: AbortSignal.timeout(90000)});
    if (response.status === 204) {
      const after = await hasControlledClients();
      outcome = !before || after === undefined ? 'unknown' : after ? 'present' : 'empty';
    }
  } catch {
    // A network error is distinct from no report at all.
  }
  await fetch(new URL(`service/after/${outcome}`, base), {
    ...options, signal: AbortSignal.timeout(5000)
  });
}

if (kind === 'service' || relayFor) {
  self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
  self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));
}
if (relayFor) {
  const target = new URL(`task/${relayFor}`, base).href;
  self.addEventListener('fetch', event => {
    const request = event.request;
    if (request.url !== target || request.method !== 'POST' ||
        request.credentials !== 'omit' || request.body !== null) return;
    if (relayFor === 'after') {
      event.respondWith(new Response(null, {status: 202}));
      event.waitUntil(completeAfterReply(target));
      return;
    }
    event.respondWith(fetch(request, {
      headers: {'X-Worker-Relay': '1'}, credentials: 'omit', redirect: 'error'
    }));
  });
} else if (kind === 'service') {
  self.addEventListener('message', event => event.waitUntil(receive(event.data)));
} else {
  channel.onmessage = event => void receive(event.data);
  if (kind === 'shared') {
    self.addEventListener('connect', event => event.ports[0].start());
  } else if (pairPorts) {
    self.addEventListener('connect', event => {
      const port = event.ports[0];
      // Never replace a private port. A reloaded page must not receive
      // the completion intended for a previous document.
      port.onmessage = ({data}) => {
        port.onmessage = null;
        if (data?.kind !== kind || data.op !== 'claim' ||
            !['owner', 'peer'].includes(data.client) || pairPorts.has(data.client)) {
          port.close();
          return;
        }
        pairPorts.set(data.client, port);
        port.postMessage({kind, state: 'connected', client: data.client, instance});
      };
      port.start();
    });
  } else if (kind === 'forwardshared') {
    self.addEventListener('connect', event => {
      const port = event.ports[0];
      if (ownerPort) {
        port.close();
        return;
      }
      ownerPort = port;
      port.start();
    });
  }
}
