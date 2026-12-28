'use strict';

// Run the generated scripts in separate worlds. The test supplies disconnects
// explicitly. Only Chromium can tell us when a worker actually stops.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const [folder, page, batch] = process.argv.slice(2);

function run(href, {child = false, corrupt = x => x, slot = 0, nodes = {}} = {}) {
  const dir = slot ? batch + '/mv3_' + slot : folder;
  const read = name => fs.readFileSync(dir + '/' + name + '.js', 'utf8');
  const panel = read('panel'), worker = read('worker');
  let now = 0, nextTask = 0;
  const tasks = new Map();
  const clock = {
    performance: {now: () => now},
    clearTimeout: id => tasks.delete(id),
    setTimeout(fn, delay) {
      tasks.set(++nextTask, {fn, time: now + delay});
      return nextTask;
    },
  };
  function advance(end) {
    assert.ok(end >= now);
    while (tasks.size) {
      const [id, task] = [...tasks].sort((a, b) => a[1].time - b[1].time)[0];
      if (task.time > end) break;
      tasks.delete(id);
      now = task.time;
      task.fn();
    }
    now = end;
  }

  const event = () => ({addListener(fn) { this.emit = fn; }});
  const background = {onConnect: event(), onMessage: event()};
  const sent = [], opens = [];
  const port = {onMessage: event(), onDisconnect: event()};
  const peer = {onMessage: event(), onDisconnect: event()};
  port.postMessage = seq => {
    sent.push([seq, now]);
    peer.onMessage.emit(seq);
  };
  peer.postMessage = message => port.onMessage.emit(corrupt(message));
  const runtime = {
    connect({name}) {
      opens.push(name);
      peer.name = name;
      background.onConnect.emit(peer);
      return port;
    },
    sendMessage(request, reply) {
      opens.push(request);
      assert.equal(background.onMessage.emit(request, {}, reply), true);
    },
  };
  vm.runInNewContext(worker, {
    ...clock, chrome: {runtime: background}, crypto: {randomUUID: () => 'test-instance-' + slot},
  });

  const element = () => ({
    style: {},
    append(node) {
      assert(!Object.hasOwn(nodes, node.id), 'Duplicate element ' + node.id);
      nodes[node.id] = node;
    },
    addEventListener(name, callback) { this[name] = callback; },
  });
  const window = element();
  window.top = child ? {} : window;
  const document = {...element(), body: element(), createElement: element, querySelector: () => null};
  vm.runInNewContext(panel, {...clock, chrome: {runtime}, location: {href}, window, document});
  return {
    nodes, sent, opens, advance,
    state() {
      const text = nodes['mv3-port-state' + (slot ? '-' + slot : '')].textContent;
      assert.doesNotMatch(text, /test-instance|raw-error/);
      return JSON.parse(text);
    },
    disconnect(error) {
      runtime.lastError = error;
      port.onDisconnect.emit();
      peer.onDisconnect.emit();
    },
    hide() { document.hidden = true; document.visibilitychange(); },
  };
}

for (const href of [page + 'xcase=idle', page + '?case=bad', page + '?case=idle&x=1', page + '?case=mixed',
                    page + '#fragment', page.replace(':18797', ':18798')]) {
  assert.deepEqual(run(href).nodes, {});
}
assert.deepEqual(run(page, {child: true}).nodes, {});

const idle = run(page);
assert.equal(idle.state().status, 'ready');
assert.deepEqual(idle.opens, []);
idle.nodes['mv3-port-idle'].click();
idle.nodes['mv3-port-active'].click();
assert.deepEqual(idle.opens, ['mv3-idle']);
idle.advance(32000);
assert.deepEqual(idle.sent, []);
idle.disconnect();
assert.equal(idle.state().disconnectMs, 32000);
assert.equal(idle.state().status, 'disconnected');

const active = run(page + '?case=active');
active.advance(66000);
assert.deepEqual(active.sent, [[1, 0], [2, 12000], [3, 24000], [4, 36000]]);
assert.equal(active.state().status, 'running');
active.disconnect();
active.advance(95000);
assert.deepEqual(active.state(), {
  mode: 'active', status: 'disconnected', sent: 4, acks: 4, elapsedMs: 66000,
  disconnectMs: 66000, lastAckMs: 36000, sameWorker: true, error: '',
});

const once = run(page + '?case=once');
assert.deepEqual(once.opens, ['mv3-once']);
once.advance(39999);
assert.equal(once.state().acks, 0);
once.advance(40000);
assert.equal(once.state().status, 'replied');
assert.equal(once.state().lastAckMs, 40000);
assert.equal(once.state().acks, 1);

const early = run(page + '?case=active');
early.disconnect();
early.advance(40000);
assert.equal(early.state().error, 'early-disconnect');
assert.equal(early.sent.length, 1);
const changed = run(page + '?case=active', {
  corrupt: m => m.seq === 2 ? {...m, instance: 'changed'} : m,
});
changed.advance(40000);
assert.equal(changed.state().error, 'worker-changed');
assert.equal(changed.state().sameWorker, false);
const unexpected = run(page + '?case=active', {corrupt: m => ({...m, seq: 3})});
assert.equal(unexpected.state().error, 'unexpected-reply');
const failure = run(page + '?case=idle');
failure.disconnect({message: 'raw-error'});
assert.equal(failure.state().error, 'channel-error');
const hidden = run(page + '?case=once');
hidden.hide();
hidden.advance(70000);
assert.equal(hidden.state().error, 'hidden');
assert.equal(hidden.state().acks, 0);
const timeout = run(page + '?case=idle');
timeout.advance(65000);
timeout.disconnect();
assert.equal(timeout.state().status, 'timeout');
assert.equal(timeout.state().disconnectMs, null);

if (batch) {
  const mixed = ['idle', 'idle', 'active', 'active', 'once', 'once'];
  for (const mode of ['mixed', 'idle', 'active', 'once']) {
    const nodes = {}, trials = [];
    // The order of content-script injection is not part of the contract.
    for (const slot of [5, 1, 3, 6, 4, 2]) {
      trials[slot - 1] = run(page + '?case=' + mode, {nodes, slot});
    }
    const modes = mode === 'mixed' ? mixed : Array(6).fill(mode);
    assert.deepEqual(trials.map(t => t.state().mode), modes);
    assert.equal(Object.keys(nodes).length, 6 * 5);
    for (const [i, trial] of trials.entries()) {
      assert(nodes['mv3-port-' + (i + 1)]);
      assert.equal(trial.state().status, 'running');
      nodes['mv3-port-active-' + (i + 1)].click();
      assert.deepEqual(trial.opens, ['mv3-' + modes[i]]);
      trial.advance(30000);
      if (modes[i] === 'idle') trial.disconnect();
      if (modes[i] === 'once') assert.equal(trial.state().acks, 0);
    }
    for (const [i, trial] of trials.entries()) {
      trial.advance(40000);
      const s = trial.state();
      assert.equal(s.error, '');
      if (modes[i] === 'idle') {
        assert.equal(s.status, 'disconnected');
        assert.equal(s.disconnectMs, 30000);
        assert.equal(s.sent, 0);
      } else if (modes[i] === 'active') {
        assert.deepEqual(trial.sent, [[1, 0], [2, 12000], [3, 24000], [4, 36000]]);
        assert.equal(s.acks, 4);
        assert.equal(s.sameWorker, true);
        trial.advance(66000);
        trial.disconnect();
        assert.equal(trial.state().disconnectMs, 66000);
      } else {
        assert.equal(s.status, 'replied');
        assert.equal(s.acks, 1);
        assert.equal(s.lastAckMs, 40000);
      }
    }
  }
  const nodes = {};
  const manual = mixed.map((_, i) => run(page, {nodes, slot: i + 1}));
  nodes['mv3-port-idle-2'].click();
  manual[1].disconnect({message: 'raw-error'});
  assert.equal(manual[1].state().error, 'channel-error');
  assert.equal(manual.filter(t => t.state().status === 'ready').length, 5);
  assert.deepEqual(run(page + '?case=mixed', {child: true, slot: 1}).nodes, {});
  for (const suffix of ['?case=mixed&x=1', '?case=mixed#x', 'xcase=mixed']) {
    assert.deepEqual(run(page + suffix, {slot: 1}).nodes, {});
  }
}
