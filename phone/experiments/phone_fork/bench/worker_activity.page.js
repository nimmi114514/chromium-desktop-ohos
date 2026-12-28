'use strict';

const kind = location.hash.slice(1) || 'dedicated';
const base = new URL('../', location.href);
const ownerURL = new URL('owner/', base);
const pair = kind === 'forwardpair';
const after = kind === 'after';
const forwarded = kind === 'forward' || kind === 'forwardshared' || pair || after;
const relayURL = new URL(after ? 'relayafter.js' : pair ? 'relaypair.js' :
  kind === 'forwardshared' ? 'relayshared.js' : 'relay.js', ownerURL);
const isPeer = location.pathname === new URL('peer', ownerURL).pathname;
const isOwner = location.pathname === ownerURL.pathname || (pair && isPeer);
const client = isPeer ? 'peer' : 'owner';
const reports = isPeer ? new URL('peer/', ownerURL) : ownerURL;
const $ = id => document.getElementById(id);
const status = $('status');
const events = $('events');
let worker;

function startPage() {
  if ((isPeer && !pair) || (!forwarded && !['dedicated', 'shared', 'service'].includes(kind))) {
    status.textContent = 'Use a matching Worker mode. The peer page requires #forwardpair.';
    $('probe').disabled = $('task').disabled = true;
    return;
  }
  const channel = new BroadcastChannel(base.pathname);
  $('heading').textContent = `${kind} Worker ${isOwner ? client : 'observer'}`;
  status.textContent = `wasDiscarded=${document.wasDiscarded === true}`;
  if (isOwner) {
    const discarded = Number(document.wasDiscarded === true);
    fetch(new URL(`loaded/${discarded}`, reports), {
      method: 'POST', credentials: 'omit', keepalive: true
    }).catch(() => report('Could not record this load.'));
  }

  if (forwarded) $('task').textContent = 'Start forwarded request';
  const controlledByRelay = () => navigator.serviceWorker.controller?.scriptURL === relayURL.href;
  if ((kind === 'service' || forwarded) && isOwner) {
    const controlChanged = () => {
      const controlled = forwarded ? controlledByRelay() : Boolean(navigator.serviceWorker.controller);
      status.textContent = `wasDiscarded=${document.wasDiscarded === true}, controlled=${controlled}`;
    };
    navigator.serviceWorker.addEventListener('controllerchange', controlChanged);
    controlChanged();
  }

  let pending;
  let timeout;
  function report(message) {
    const lines = events.textContent ? events.textContent.trimEnd().split('\n') : [];
    events.textContent = [...lines.slice(-19), message].join('\n') + '\n';
  }
  channel.onmessage = ({data}) => {
    if (data?.kind !== kind || typeof data.instance !== 'string' ||
        !/^[\da-f-]{36}$/.test(data.instance) ||
        !['idle', 'working', 'done', 'failed', 'busy', 'waiting', 'accepted'].includes(data.state)) return;
    report(`${data.state} ${data.instance}`);
    if (pending === data.id) {
      pending = undefined;
      clearTimeout(timeout);
    }
  };

  function addButton(id, action) {
    const button = $(id);
    button.hidden = false;
    button.addEventListener('click', async () => {
      if (document.hidden || button.disabled) return;
      button.disabled = true;
      try {
        await action();
      } catch (error) {
        report(`Action failed (${error.name}).`);
      } finally {
        button.disabled = false;
      }
    });
  }

  async function message(op) {
    if (pending) return;
    let target;
    if (kind === 'service') {
      target = (await navigator.serviceWorker.getRegistration(ownerURL))?.active;
      if (!target) {
        report('Start and activate the Service Worker in its owner tab first.');
        return;
      }
    }
    const id = crypto.randomUUID();
    (target ?? channel).postMessage({kind, id, op});
    pending = id;
    report(`Sent ${op}.`);
    timeout = setTimeout(() => {
      pending = undefined;
      report('No Worker reply in 4 seconds.');
    }, 4000);
  }

  let pairInstance;
  function ownerReceipt({data}) {
    if (after) {
      if (data?.kind !== kind || data.state !== 'accepted') return;
      report('Owner received 202. Background completion is reported separately.');
      fetch(new URL('accepted/after', ownerURL), {
        method: 'POST', credentials: 'omit', keepalive: true
      }).catch(() => report('Could not record the early reply.'));
      return;
    }
    if (pair) {
      if (data?.kind !== kind || typeof data.instance !== 'string') return;
      if (data.state === 'connected' && data.client === client && !pairInstance) {
        pairInstance = data.instance;
        report(`Private port confirmed for ${client}.`);
        fetch(new URL('connected/forwardpair', reports), {
          method: 'POST', credentials: 'omit', keepalive: true
        }).catch(() => report('Could not record the port confirmation.'));
        return;
      }
      if (data.instance !== pairInstance) return;
    }
    if (data?.kind !== kind || data.state !== 'done') return;
    report(isPeer ? 'Peer received the forwarded response.' : 'Owner received the forwarded response.');
    fetch(new URL(`received/${kind}`, reports), {
      method: 'POST', credentials: 'omit', keepalive: true
    }).catch(() => report('Could not record the owner receipt.'));
  }

  function joinShared() {
    if (worker) return;
    worker = new SharedWorker(new URL(`${kind}.js`, ownerURL), {type: 'module', credentials: 'omit'});
    worker.onerror = () => report('Shared Worker error.');
    if (kind === 'forwardshared' || pair) worker.port.onmessage = ownerReceipt;
    worker.port.start();
    if (pair) worker.port.postMessage({kind, op: 'claim', client});
    report('Connected as a Shared Worker client. Probe to confirm a reply.');
  }

  async function startRelay() {
    const sw = navigator.serviceWorker;
    await sw.register(relayURL, {scope: ownerURL, type: 'module'});
    // Registration may finish before clients.claim() takes control. Starting
    // the originating worker in that interval would test a different route.
    if (controlledByRelay()) return true;
    return new Promise(resolve => {
      function finish() {
        clearTimeout(timer);
        sw.removeEventListener('controllerchange', changed);
        resolve(controlledByRelay());
      }
      function changed() {
        if (controlledByRelay()) finish();
      }
      const timer = setTimeout(finish, 4000);
      sw.addEventListener('controllerchange', changed);
      changed();
    });
  }

  if (isOwner) {
    addButton('start', async () => {
      if (worker) return;
      if (forwarded && !await startRelay()) {
        report('The relay did not take control. No Worker started.');
        return;
      }
      if (kind === 'dedicated' || kind === 'forward' || after) {
        worker = new Worker(new URL(`${kind}.js`, ownerURL), {type: 'module', credentials: 'omit'});
        worker.onerror = () => report('Dedicated Worker error.');
        if (kind === 'forward' || after) worker.onmessage = ownerReceipt;
        report('Dedicated Worker requested. Probe to confirm a reply.');
      } else if (kind === 'shared' || kind === 'forwardshared' || pair) {
        joinShared();
      } else if (kind === 'service') {
        await navigator.serviceWorker.register(new URL('service.js', ownerURL), {
          scope: ownerURL, type: 'module'
        });
        await navigator.serviceWorker.ready;
        report('Service Worker registration is active.');
      }
    });
  } else if (kind === 'shared') {
    addButton('join', joinShared);
  }
  if (kind === 'service' || forwarded) {
    addButton('unregister', async () => {
      const registration = await navigator.serviceWorker.getRegistration(ownerURL);
      if (registration?.scope === ownerURL.href) {
        report(await registration.unregister() ? 'Registration removed.' : 'Registration remained.');
      } else {
        report('No registration for this trial.');
      }
    });
  }
  addButton('probe', () => message('probe'));
  addButton('task', () => message('task'));
}

startPage();
