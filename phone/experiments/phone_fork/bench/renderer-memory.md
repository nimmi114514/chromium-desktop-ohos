# 标签回收后，内存何时归还

这是后续取样方法，尚未实机验证。沿用[六页对照](README.md#独占和共享进程的回收代价)和独立、未登录的普通测试配置。仅用回环测试页，保持亮屏、前台和窗口尺寸不变。使用默认渲染进程复用目标 4，关闭 V8 低内存实验。65 秒门槛用于短测，另跑同样时长的默认 30 分钟门槛对照。

## 取样

1. 先按原流程跑一轮。另跑诊断组，各诊断组保持相同的诊断页数量。仅在隔离配置临时启用内部调试页。测试前打开 `chrome://discards`，暂停 Memory 页轮询，选 Graph。测试时只从后台检查图中测试页、主框架、进程及其中的其他框架和 Worker。按实际归属分成独占、只与后台共享、与前台共享三类。核对连接关系，多个进程可能同色。用浏览器会话的 `SystemInfo.getProcessInfo` 复核进程节点的系统 PID。`chrome://process-internals` 的 Frame 首个数字是 Chromium 内部宿主编号。
2. 在 `/heavy` 首次就绪、仍在前台时，短连该页的 DevTools 会话，依次调用 `Runtime.getIsolateId` 和 `Runtime.getHeapUsage`，立即断开，再打开 `/front`。等待期间不连接候选页，不强制 GC 或模拟压力。共享组仅短连同进程内保留的测试页，复查 isolate 标识相同才比较 `backingStorageSize`。它按字节统计整个 isolate 的 ArrayBuffer 后备存储及外部字符串，`usedSize` 只反映 JS 堆。独占组进程退出后不再取该 isolate 的值。
3. 前台就绪约 12 秒取基线。以本轮 `CrForkDiscard` 的 `discarded=1` 为零点，在约 10、40、120、300 秒重复取样，对照组按相同前台时长取样。记录实际时刻、耗时和 `python3 -B memory.py` 的整树与渲染进程合计 PSS。另用 `hidumper --mem <PID>` 核对原进程 total 行的 PSS、Private Dirty，按 KiB 换算。脚本的 `so_private_dirty` 只覆盖动态库。若原 PID 消失，单列退出与新增进程，进程总数可能不变。取样期间进程变化则重采，无法关联时只报告汇总值。
4. 最后切回原标签，按服务日志核对额外 GET 和 `document.wasDiscarded`。如前台提前隐藏、进程归属不明或控制页重载，单独标注。只保留相对时间、计数和内存差值，恢复调试页开关，撤销临时映射并关闭自建标签。

若两种读数不同步，另跑一轮浏览器级 `Tracing.start`，类别用 `-*,blink,memory_pressure,disabled-by-default-renderer.scheduler,disabled-by-default-v8.gc`。按原 PID 对照 `MainThreadSchedulerImpl::OnRendererBackgrounded`、`MemoryPurgeManager::PerformMemoryPurge()`、压力级别和名称以 `ARRAY_BUFFER_SWEEP` 结尾的事件的先后。以 `Tracing.end` 结束，仅汇总事件，不保存原始跟踪。跟踪本身有开销。V8 的 `ArrayBufferSweeper` 可以在后台先释放存储，合并结果时才扣减计数。

## 如何解释

- Chromium 158 的 V8 在主框架上下文销毁后可通知 MemoryReducer。由初始或完成状态进入等待时默认先等 30 秒，条件不满足可再等 8 秒。前台第 90 秒完成回收、第 104 秒取样只隔 14 秒，可能错过清理。参见 `v8/src/heap/memory-reducer.cc` 和 `v8/src/flags/flag-definitions.h`。
- OHOS 沿用 Blink 的后台渲染进程延时清理，默认随机等待 1～4 分钟，从进程进入后台计时。与前台共享的宿主可能始终在前台。当前构建关闭前台严重压力处理，Blink 给可见渲染进程的 V8 传递压力时会将严重降为中度。Android 的默认后台冻结和冻结时清理在这里默认关闭。见 `memory_purge_manager.cc`、`third_party/blink/common/features.cc` 和 `content/renderer/blink_isolates_pressure_listener.cc`。
- 本次 OHOS 构建中 `USE_PARTITION_ALLOC=1`、`USE_PARTITION_ALLOC_AS_MALLOC=0`。Blink 的 64 MiB 数组仍走独立 ArrayBuffer 分区，释放时走直接映射回收。通用分配器后台 10 秒后执行的 `ReclaimAll` 分支没有编入。若后备存储下降而整树 PSS 不降，先分开看原进程和其他进程。若后备存储也不降，仍需区分尚未清扫和仍有引用。单次差值不能证明泄漏、GC 触发来源或真实系统低内存表现。

## 用浏览器直方图交叉验证

每轮只回收一页，主动和紧急回收分开测。用浏览器会话的 `Browser.getHistogram` 按名称读取累计值。回收前后比较新增的桶，切回前和重载结束后比较计数。仅当 `count` 增加 1 时，`sum` 的差值才代表单次样本。

- `Discarding.AttemptFastKillForDiscardResult` 的 0 表示主框架渲染进程已开始快速关闭，1 表示跳过。实际退出仍要核对原 PID。
- `BrowserRenderProcessHost.FastShutdownIfPossible.DelayReason` 的 1 表示还有活动或待用视图，16 表示有 `visibilitychange` 监听。测试页常驻该监听，主动回收时即使独占进程也可能跳过快速关闭。
- `Tab.Discarding.Reload.LoadTime` 计到停止加载，单位毫秒。`Tab.Discarding.Reload.FreedMemoryMB` 仅在回收前页面私有内存估计非零时记录，按 MiB 取整。实际归还量需另测 PSS。
