'use strict';

// New key space on each evaluation. Concurrent writes cannot overwrite an
// earlier event. Never read the tab, installation details or browser identity.
const instance = crypto.randomUUID();
let sequence = 0;
function record(kind) {
  chrome.storage.local.set({[instance + '/' + sequence++]: kind});
}
chrome.runtime.onInstalled.addListener(() => record('install'));
chrome.runtime.onStartup.addListener(() => record('startup'));
/* tab listener */
record('start');
