'use strict';
/* slot and count */

// Each extension runs in its own isolated world. Share only the visible table
// and the user gesture. Reading storage here never messages the service worker.
let panel = document.getElementById('mv3-counts');
if (!panel) {
  panel = document.createElement('section');
  panel.id = 'mv3-counts';
  const button = document.createElement('button');
  button.textContent = '读取累计计数';
  panel.append(button);
  const table = document.createElement('table');
  const header = table.insertRow();
  for (const label of ['号', '实例', '安装', '启动', '建页', '首个是建页']) {
    header.insertCell().textContent = label;
  }
  for (let index = 1; index <= count; ++index) {
    const row = table.insertRow();
    row.insertCell().textContent = index;
    row.insertCell().textContent = '—';
  }
  panel.append(table);
  document.querySelector('main').append(panel);
}

function summarize(events) {
  const sums = {start: 0, install: 0, startup: 0, tab: 0};
  let firstTab = 0;
  for (const [key, kind] of Object.entries(events)) {
    const [id, ordinal] = key.split('/');
    if (!Object.hasOwn(sums, kind) || (ordinal === '0') !== (kind === 'start') ||
        (ordinal !== '0' && !Object.hasOwn(events, id + '/' + (Number(ordinal) - 1)))) {
      throw new Error('Incomplete trial');
    }
    ++sums[kind];
    if (ordinal === '1' && kind === 'tab') ++firstTab;
  }
  if (!sums.start) throw new Error('No worker record');
  return [sums.start, sums.install, sums.startup, sums.tab, firstTab];
}

const row = panel.querySelector('table').rows[slot];
function show(values) {
  while (row.cells.length > 1) row.deleteCell(-1);
  for (const value of values) row.insertCell().textContent = value;
}
panel.querySelector('button').addEventListener('click', async () => {
  show(['…']);
  try {
    show(summarize(await chrome.storage.local.get(null)));
  } catch {
    show(['无效']);
  }
});
