'use strict';

// No storage, tab listeners or polling. Only the experiment's own messages
// should renew the worker's idle deadline. The nonce stays in isolated JS.
const instance = crypto.randomUUID();
const connected = new Set();
chrome.runtime.onConnect.addListener(port => {
  connected.add(port);
  port.onDisconnect.addListener(() => connected.delete(port));
  if (port.name === 'mv3-active') {
    port.onMessage.addListener(seq => port.postMessage({seq, instance}));
  }
});

chrome.runtime.onMessage.addListener((request, sender, reply) => {
  if (request !== 'mv3-once') return false;
  setTimeout(() => reply({seq: 1, instance}), 40000);
  // Hold the one-shot reply open beyond the usual 30-second idle delay.
  return true;
});
