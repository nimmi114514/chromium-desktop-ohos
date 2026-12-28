# 专用 Worker 持锁与后台回收

比较持锁、释放和空闲三组。每组使用独立、未登录的普通测试配置，关闭内存节省模式，启用 `PhoneBackgroundTabDiscard:minimum_hidden_seconds/65` 短测参数。除主页和诊断页外，只保留下列六个 HTTP 标签。用同一主进程本轮的 `CrForkDiscard` 记录对照页面事件。

## 启动与操作

在本目录运行 `python3 -B worker_locks.py > held.log`。每轮单独启动服务并更换日志名。空闲组加 `--idle-worker`。服务只监听 `127.0.0.1:18791`，可用 `--port` 改端口。将设备回环端口反向映射到主机对应端口，在另一终端用 `tail -f held.log` 观察事件。

1. 以 `http://127.0.0.1:18791` 为共同来源，依次独立新开 `/hold1` 至 `/hold4`、`/owner`、`/front`。每页等到 `ready 0 1` 再继续。四张控制页各持一把文档 Web Lock。`owner` 的专用 Worker 就绪后才报告 `ready`，默认组此时已经持有独占锁。首次应有六个页面 GET 和一次 `get worker`。
2. 保持 `front` 可见、亮屏，不连接后台页或 Worker 调试会话。仅在 `front` 通过短暂的 `Runtime.evaluate` 执行 `window.probeOwner()`，设 `userGesture: false`，随即断开。`true` 只表示已发送。独立的 `BroadcastChannel` 直接由 Worker 回答，等本次 `front held 0 1` 或空闲组的 `front idle 0 1`。每次请求须等回执再进行下一次，禁止轮询锁列表。
3. 用 `owner hidden 0 0` 作为起点。接近 65 秒前再探测一次，随后等待跨过门槛的完整扫描，通常可预留 100 至 110 秒。记录 `live=6`、`eligible`、`loaded` 与 `discarded`，确认主进程未变化。再次探测并记录结果。若已经回收，直接做激活检查。
4. 释放组仅在仍收到 `held` 时调用 `window.releaseOwner()`。Worker 等锁请求结束才回复 `released`。收到 `front released 0 1` 后再观察约 45 秒，记录是否新增扫描。持锁组保持同样时长，末尾再探测一次。空闲组没有锁可释放。
5. 切回原 `owner`，保留时应有 `owner shown 0 1` 且无额外 GET。回收时应仅多一次 `get owner`，随后出现 `owner ready 1 1`，不会再次创建 Worker。记录后只关闭已确认的六个测试标签，停止服务并撤销临时映射。

## 证据边界

事件各列依次为页名、阶段、`document.wasDiscarded`、可见性和 UTC 日内毫秒。与设备日志对齐时换算时区并处理跨日。每次 `/owner` 请求分配新的随机通道，日志只记录固定事件和数字。前台可检查 `window.workerReply` 和 `!window.testWakeLock.released`。四秒无回执记作 `timeout`，冻结、线程停顿或回收都可能导致超时，必须结合激活结果判定。出现 `error`、提前切页、控制页重载或屏幕唤醒锁失效时该轮作废。

在 HAP 仓库根目录运行 `python3 -B -m unittest -v phone.tests.test_fork_worker_locks`。需使用提供 `worker_threads.locks` 的 Node.js 24。离线测试使用真实线程、锁和广播通道，模拟 DOM、可见性与屏幕唤醒。页面回执只能验证 Worker 当时的响应，无法单独证明 Chromium 的 `PageNode` 已收到锁事件。默认 30 分钟门槛、紧急回收、共享 Worker 和 Service Worker 均需另测。

## 70 RS 实测结果

2026-12-28，1.1.4_dev，三份独立测试资料，均使用 65 秒门槛。每次开始及约 53 秒时，前台都收到预期回执。控制页每轮各请求一次，浏览器主进程不变。

| 专用 Worker | 跨过门槛后 | 回访原页 |
| --- | --- | --- |
| 空闲无锁 | 约 108 秒时已收不到回执，扫描记录一次回收 | 第二次 GET，报告已回收 |
| 持锁后释放 | 约 108 秒仍持锁，候选数为零。收到释放回执后约 51 秒内看到回收记录 | 第二次 GET，报告已回收 |
| 一直持锁 | 约 163 秒仍回答持锁，未见成功回收 | 原文档重新可见，没有第二次 GET |

另一次在唤醒确认时中止，未纳入统计。上述结果只覆盖专用 Worker 的 Web Lock 和主动回收，不能据此推断一般后台请求或紧急回收的行为。
