'use strict';

const kind = location.hash.slice(1) || 'dedicated';
const base = new URL('../', location.href);
const ownerURL = new URL('owner/', base);
const isOwner = location.pathname === ownerURL.pathname;
const $ = id => document.getElementById(id);
const status = $('status');
const events = $('events');
let worker;

function startPage() {
  if (!['dedicated', 'shared', 'service'].includes(kind)) {
    status.textContent = 'Use #dedicated, #shared or #service, then reload.';
    $('probe').disabled = $('task').disabled = true;
    return;
  }
  const channel = new BroadcastChannel(base.pathname);
  $('heading').textContent = `${kind} Worker ${isOwner ? 'owner' : 'observer'}`;
  status.textContent = `wasDiscarded=${document.wasDiscarded === true}`;
  if (isOwner) {
    const discarded = Number(document.wasDiscarded === true);
    fetch(new URL(`loaded/${discarded}`, ownerURL), {
      method: 'POST', credentials: 'omit', keepalive: true
    }).catch(() => report('Could not record this load.'));
  }

  if (kind === 'service' && isOwner) {
    const controlChanged = () => {
      const controlled = Boolean(navigator.serviceWorker.controller);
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
        !['idle', 'working', 'done', 'failed', 'busy'].includes(data.state)) return;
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

  function joinShared() {
    if (worker) return;
    worker = new SharedWorker(new URL('shared.js', ownerURL), {type: 'module', credentials: 'omit'});
    worker.onerror = () => report('Shared Worker error.');
    worker.port.start();
    report('Connected as a Shared Worker client. Probe to confirm a reply.');
  }

  if (isOwner) {
    addButton('start', async () => {
      if (kind === 'dedicated' && !worker) {
        worker = new Worker(new URL('dedicated.js', ownerURL), {type: 'module', credentials: 'omit'});
        worker.onerror = () => report('Dedicated Worker error.');
        report('Dedicated Worker requested. Probe to confirm a reply.');
      } else if (kind === 'shared') {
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
  if (kind === 'service') {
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
