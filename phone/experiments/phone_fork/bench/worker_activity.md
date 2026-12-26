# 三类 Worker 的存活观察

用独立、未登录的临时浏览器配置。每轮运行 `python3 -B worker_activity.py` 并使用打印的两个回环地址。默认 18795 端口。保留两个地址的同一随机路径，将片段都设为 `#dedicated`、`#shared` 或 `#service`。每轮只选一种。页面加载时只开始被动观察。

1. 先在 owner 点 **Start Worker**，再点 **Probe Worker**，确认 `idle` 回执。Service Worker 要等 owner 显示 `controlled=true`。Shared Worker 做两轮，分别保留 owner 为唯一客户端，以及先在 observer 点 **Join as a Shared Worker client** 并探测确认两页收到同一实例回复。开始计时前先切回 owner，再切到 observer 并保持可见。仅打开 observer 不会连接 Shared Worker 或控制 Service Worker。
2. 空闲轮在门槛前后各探测一次，中间保持无任务。工作轮在预期回收前启动 **Start 12-second request**，等页面出现 `working` 且终端出现 `task started`。在请求完成后记录 `done`、`failed` 或缺失回执，再探测一次。每次比较回执的实例标识。Service Worker 的主动探测可能唤醒新实例，任务在 `event.waitUntil()` 内完成。终端的 `task response` 表示服务端到了发送响应的时点，Worker 回复 `done` 才证明它收到了响应。
3. 核对 owner 的请求次数。切回原 owner 查看 `wasDiscarded` 与新增 `get owner`。该页重载后不会自行重建 Worker。Service Worker 轮结束点 **Unregister Service Worker**，只移除此轮范围的注册。关闭两个测试页，停止服务，再结束此轮临时浏览器配置。

运行回收对照时按 [同目录的回收测试](worker-locks.md) 加四张持有文档 Web Lock 的保护页，使同一实验实例达到六个已加载 HTTP 标签。禁用常规内存节省，使用 65 秒短测参数，记录 `CrForkDiscard` 并核对任务实际覆盖回收扫描。请避开后台页和 Worker 的调试会话。可另外直接运行桌面 Chromium 检查夹具，桌面结果无法验证 OHOS 策略。

这里的工作是一次有上限的异步回环请求。它用于比较无任务和有请求的行为，覆盖范围不含 CPU 繁忙、锁、所有事件、内存收益或真实低内存。四秒无回执可能来自停顿或冻结。单凭它无法判定页面回收或 Worker 崩溃。Service Worker 的空闲退出和后续唤醒可以是正常生命周期行为。观察测试不修改产品回收策略。

从 HAP 仓库根目录运行 `python3 -B -m unittest -v phone.tests.test_fork_worker_activity`。自测覆盖本机 HTTP 路由和 Node.js 中夹具脚本的状态、回执与 Service Worker `waitUntil` 接线。回收和浏览器生命周期需另行实测。
