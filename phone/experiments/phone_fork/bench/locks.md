# 后台释放 Web Lock 后的主动回收

比较旧包释锁、新包释锁、新包保持锁三组。每组用独立、未登录的普通测试配置，启用同一 `PhoneBackgroundTabDiscard:minimum_hidden_seconds/65` 短测参数。关闭内存节省模式，保留主页与 `chrome://process-internals`。

在本目录运行 `python3 -B eviction.py > trial.log`，将设备 18788 回环端口反向映射到服务同一端口。整轮使用同一服务，在另一个终端用 `tail -f trial.log` 观察事件。每轮单独保存日志，下一轮开始前更换文件名，汇总时使用对应文件。

## 获取和释放

1. 在 `http://127.0.0.1:18788` 下依次新开 `/hold1` 至 `/hold4`，每页等到 `ready 0`。四页各自持锁。另开 `http://localhost:18788/heavy`，确保该来源只有一个测试页。收到 `heavy ready 0` 后执行第一段脚本。
2. 两段脚本都只短暂连接原 `heavy`，等待 Promise 返回 `true` 后立即断开。使用 `Runtime.evaluate` 的 `awaitPromise: true`、`returnByValue: true`、`userGesture: false`。等待时持续连接调试会话可能保护页面。

```js
new Promise(resolve => {
  if (document.hidden || document.wasDiscarded || window.lockTrial) return resolve(false);
  const t = window.lockTrial = {released: false};
  t.done = navigator.locks.request('eviction-heavy', () =>
    new Promise(release => {
      t.release = release;
      resolve(true);
    }));
  t.done.catch(() => resolve(false));
})
```

3. 新开 `http://127.0.0.1:18788/front`，保持亮屏和前台。从 `front ready 0` 等约 110 秒。确认 `heavy hidden 0` 恰好一次，六页各仅一次 GET。核对本轮主进程 `CrForkDiscard` 在重页隐藏满 65 秒后有 `live=6 eligible=0`。在不切换页面的情况下执行第二段，保持锁组仅将末尾的 `false` 改为 `true`。

```js
(async keep => {
  const t = window.lockTrial;
  const held = async () => (await navigator.locks.query()).held.some(
    l => l.name === 'eviction-heavy' && l.mode === 'exclusive');
  if (!document.hidden || document.wasDiscarded || !t || t.released ||
      window.payload?.byteLength !== 67108864 || window.payload[1024] !== 1025 ||
      !(await held())) return false;
  if (keep) return true;
  t.released = true;
  t.release();
  await t.done;
  return document.hidden && !(await held());
})(false)
```

## 判读

- 记录第二段完成时点，再等 45 秒。两个等待时长均为目标值，分别记录实际耗时。服务的 `front_visible_ms` 覆盖整个等待期，不能当作释锁时点。保持 `front` 可见且不导航、不模拟压力。若主进程更换、锁屏或切走、页面提前显示或重载，该轮作废。
- 比较本轮带相对时间的扫描计数。新包释锁组应在约 30 秒后新增 `live=6 eligible=1` 和 `loaded=6 discarded=1`。更早排定的扫描也可能先执行。旧包释锁组和新包保持锁组用于排查其他触发。仅有日志尾部计数、缺少时间边界或已有扫描干扰时，不能把回收归因于释锁。
- 最后选中原 `heavy`，在清理前用 `python3 -B eviction.py --summary < trial.log` 核对事件。回收后应仅多一次 `get heavy`，出现 `heavy ready 1`、`document.wasDiscarded` 为真、旧标记消失。保留时应见 `heavy shown 0`、无额外 GET，`window.lockTrial.released` 与本组操作一致。复核数组长度和采样值。切回时间包含页面初始化，重载另含 650 ms 固定响应等待。
- 仅清理本轮测试标签、服务和端口映射。短测只覆盖最后一把 Web Lock 的释放。阻塞型 IndexedDB 锁、默认 30 分钟门槛、紧急回收及真实系统压力需另测。

## 阻塞型 IndexedDB 锁

沿用上述独立普通配置和 65 秒门槛。只保留主页和 `chrome://process-internals`。在本目录运行 `python3 -B indexeddb.py > indexeddb.log`，将设备回环端口 18790 反向映射到本机同一端口，用另一终端运行 `tail -f indexeddb.log`。同一服务一次只测一轮，分轮记录日志起点。每次请求 `/owner` 都为后续页面分配新的测试库名和通信通道。

1. 以 `http://127.0.0.1:18790` 为共同来源，依次独立新开 `/hold1`、`/hold2`、`/hold3`、`/owner`、`/blocker`、`/front`。每页等到 `ready 0 1` 才继续。三张控制页和 `blocker` 分别持有 Web Lock。`owner` 在主文档保留版本 1 的两个空闲连接，`blocker` 请求版本 2。核对 `owner change1`、`owner change2` 和 `blocker blocked` 均已到达。
2. 保持 `front` 前台亮屏约 100 秒。核对 `owner` 隐藏满 65 秒后，本轮主进程出现 `CrForkDiscard` 的 `live=6 eligible=0`。等待期间不连接 `owner` 调试会话。下述命令均在可见的 `front` 上通过短暂的 `Runtime.evaluate` 调用，设 `userGesture: false`，随后断开。返回 `true` 只确认已通过 `BroadcastChannel` 发送指令。
3. 调用 `window.releaseOwner(1)`，等到 `owner closed1`，再观察约 37 秒。记录仍留一个连接时的扫描。继续调用 `window.releaseOwner(2)`，核对 `owner closed2` 与 `blocker upgraded`，再观察约 37 秒。另做独立保留组时，用新开的六页重复前两步，在第一条关闭指令后保持第二个连接，等到相同的前台时长。
4. 切回原 `owner` 标签。记录额外 GET、`shown` 或 `ready`、`document.wasDiscarded` 及 `window.ownerState`。回收后重载不会重新开库。不要手动刷新。截取本轮事件后，仅关闭已核实身份的测试标签，最后关闭 `owner`。结束后撤销临时调试与服务映射，停止本地服务。

日志中的 `get` 行只记页面名。其余各列依次为页面名、事件、回收标志、可见标志和 UTC 日内毫秒。与设备日志对齐时换算时区并处理跨日，跨进程事件可能乱序。若出现 `error`、提前切换、控制页重载或主进程变化，该轮作废。

上游用例 `ObserveIndexedDBTransactionOnVersionChange` 验证版本升级的阻塞通知。普通事务争用未必发出同样通知。网页事件只说明连接关闭及升级进度。要直接复核页面锁位，另跑诊断组，在后台读取 `chrome://discards` 图中 `owner` 的 `is_holding_blocking_indexeddb_lock`，记录两次关闭前后的变化，完成后恢复原调试页开关。
