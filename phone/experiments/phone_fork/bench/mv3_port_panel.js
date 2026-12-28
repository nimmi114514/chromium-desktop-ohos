'use strict';

(() => {
  // '?' has wildcard meaning in include_globs. Also check the complete URL
  // before adding any UI or contacting the extension worker.
  const pages = /* exact pages */ {};
  if (window !== window.top || !Object.hasOwn(pages, location.href)) return;
  const suffix = /* panel suffix */ '';
  const panel = document.createElement('section');
  panel.id = 'mv3-port' + suffix;
  panel.style.maxWidth = '95vw';
  const output = document.createElement('pre');
  output.id = 'mv3-port-state' + suffix;
  output.style.whiteSpace = 'pre-wrap';
  output.style.overflowWrap = 'anywhere';
  const state = {mode: '', status: 'ready', sent: 0, acks: 0, elapsedMs: 0,
                 disconnectMs: null, lastAckMs: null, sameWorker: null, error: ''};
  const render = () => { output.textContent = JSON.stringify(state); };
  const buttons = [];

  function start(mode) {
    if (state.status !== 'ready') return;
    for (const button of buttons) button.disabled = true;
    state.mode = mode;
    state.status = 'running';
    const startTime = performance.now();
    const elapsed = () => Math.round(performance.now() - startTime);
    let instance, nextSend, port;
    const deadline = setTimeout(() => finish('timeout'), mode === 'active' ? 90000 : 65000);
    function finish(status, error = '') {
      if (state.status !== 'running') return;
      clearTimeout(nextSend);
      clearTimeout(deadline);
      state.status = status;
      state.error = error;
      state.elapsedMs = elapsed();
      render();
    }
    function checkVisibility() {
      if (document.hidden) finish('invalid', 'hidden');
    }
    document.addEventListener('visibilitychange', checkVisibility);
    window.addEventListener('pagehide', () => finish('invalid', 'pagehide'));
    if (document.hidden) return checkVisibility();

    function receive(message) {
      if (state.status !== 'running') return;
      if (!message || typeof message.instance !== 'string' || !message.instance ||
          message.seq !== state.acks + 1 || state.acks >= state.sent) {
        return finish('invalid', 'unexpected-reply');
      }
      if (instance !== undefined) {
        state.sameWorker = message.instance === instance;
        if (!state.sameWorker) return finish('invalid', 'worker-changed');
      }
      instance = message.instance;
      ++state.acks;
      state.elapsedMs = state.lastAckMs = elapsed();
      if (mode === 'once') {
        if (state.lastAckMs < 30000) return finish('invalid', 'early-reply');
        return finish('replied');
      }
      render();
    }

    function send() {
      if (state.status !== 'running') return;
      try {
        port.postMessage(++state.sent);
      } catch {
        return finish('invalid', 'send-failed');
      }
      state.elapsedMs = elapsed();
      render();
      if (state.sent < 4) nextSend = setTimeout(send, 12000);
    }

    try {
      if (mode === 'once') {
        ++state.sent;
        render();
        chrome.runtime.sendMessage('mv3-once', message => {
          if (chrome.runtime.lastError) return finish('invalid', 'channel-error');
          receive(message);
        });
        return;
      }
      port = chrome.runtime.connect({name: 'mv3-' + mode});
      port.onDisconnect.addListener(() => {
        const failed = !!chrome.runtime.lastError;
        if (state.status !== 'running') return;
        state.disconnectMs = elapsed();
        if (failed) return finish('invalid', 'channel-error');
        if (mode === 'active' && state.acks !== 4) return finish('invalid', 'early-disconnect');
        finish('disconnected');
      });
      port.onMessage.addListener(receive);
      render();
      if (mode === 'active') send();
    } catch {
      finish('invalid', 'open-failed');
    }
  }

  for (const [mode, label] of [['idle', '空闲端口'], ['active', '连续消息'], ['once', '延迟回复']]) {
    const button = document.createElement('button');
    button.id = 'mv3-port-' + mode + suffix;
    button.textContent = label;
    button.addEventListener('click', () => start(mode));
    buttons.push(button);
    panel.append(button);
  }
  panel.append(output);
  (document.querySelector('main') || document.body).append(panel);
  render();
  const auto = pages[location.href];
  if (auto) start(auto);
})();
