# 手动验证紧急回收

仅用独立、未登录的普通测试配置。在 `chrome://chrome-urls` 记下内部调试页开关原值，若未开启则临时开启。在本目录运行 `python3 -B urgent.py`，将设备回环端口 18789 反向映射到主机同一端口。下列测试页均位于 `http://127.0.0.1:18789`。

1. 打开 `/form`，在表单外的输入框 `#note` 键入虚构文字。点一次「打开空 POST 测试页」，确认新标签为 `/post`，服务仅收到一次 `POST post`。再分别新开 `/plain` 和 `/front`。后者可见时尝试保持亮屏。
2. 每页首次就绪时记下仅存在于当前文档内的 `window.marker`，随后断开该页的调试会话。服务输出中的 `ready` 表示文档就绪，`visibility` 表示可见性变化，`visible=1` 为可见，`visible=0` 为隐藏。
3. 打开 `chrome://discards`，依次检查 `/form`、`/post` 和 `/plain`。每次重新按完整地址与标题（如 `Local urgent form`）唯一匹配隐藏的测试页。记下状态和回收次数，只点该行的 `Urgent Discard`。匹配不唯一或按钮不可用时停止。不要点击全局回收按钮、该行的其他操作或无关标签。
4. 每次操作后，先在诊断页复查该行状态、回收次数及服务请求，再选中原测试标签，核对下列预期。出现重发提示时停止该项，切勿确认重发。完成或中止后都要恢复内部调试页开关原值，仅清理本轮测试页、服务及映射。

## 预期结果

- `/form` 和 `/post` 应保留原文档。回收次数不变，切回时仅报告可见性变化，不重复请求页面或报告 `ready`。核对两页的内存标记及 `/form` 的输入文字保持不变。仅凭没有第二次 POST 无法确认文档保留。
- `/plain` 应回收一次，切回时仅新增一次 `GET plain`，内存标记更新，出现 `ready plain discarded=1 visible=1`。`discarded=-1` 表示页面无法读取回收标志，需另行核对。

Chromium 158 的可回收提示和 `View Reason` 使用 `PROACTIVE` 规则。行内 `Urgent Discard` 使用 `URGENT`，跳过最短后台时间检查。验证 10 分钟保护窗口时请另开一轮。

## 模拟保护期内外的内存压力

1. 用临时本机 CDP 端口连接独立测试配置。保留主页，先打开 `chrome://process-internals/#general`（PI）和 `chrome://discards`，再按上文第 1、2 步准备四个新测试页。保持 `/front` 前台亮屏，不持续连接三个后台测试页。通过后台的 `chrome://discards` 按完整地址读取四行状态、可见性、回收次数和原因，不点回收按钮。确认前三页已隐藏、各页回收次数为零。
2. 在三个后台页均未隐藏满 10 分钟时做第一轮。从最后一页隐藏起用单调时钟计时，约 617 秒后再做一轮。期间不切页。若锁屏、切走、主进程更换或提前重载，停止该轮。
3. 每轮在浏览器会话用 `Tracing.start` 仅跟踪 `-*,memory_pressure`。在同一 PI 会话用 `Memory.setPressureNotificationsSuppressed` 设 `suppressed=true`，依次调用 `Memory.simulatePressureNotification`，`level` 分别为 `moderate`、`critical`，每次后等约 2 秒。每轮都在 `finally` 中设回 `suppressed=false`，约 2 秒后调用 `Tracing.end`，等待 `Tracing.tracingComplete`。按渲染进程核对级别变化和恢复情况，仅保留汇总。
4. 每轮前后及最后切回 `/plain` 后，用浏览器会话调用 `Browser.getHistogram`（`delta=false`），比较 `Discarding.DiscardCandidatesCount`、`Discarding.DiscardPageOnUIThreadOutcome`、`Tab.Discarding.Reload.LoadTime` 的计数与桶增量。要区分两级压力，在发送 `critical` 前再采一次。缺失或空值记为未观测到，不能填零。候选数为零仍应新增一个样本，成功回收对应结果桶 0。

预期中度压力不触发紧急回收。严重压力下，保护期内四页均保留，期满后四页中仅 `/plain` 应被紧急回收一次。每轮复查四行和请求次数。第二轮结束后核对受保护页的标记及输入，再切回原 `/plain`，按上文核对重载。

直方图覆盖全浏览器，诊断页本身也可能被回收。若计数增加而诊断页断连，先保留请求记录和四个标签，核对前台。仅重新激活原诊断页，检查 `document.wasDiscarded`，再回到 `/front`，按身份读取四页状态。若四页均未回收且诊断页刚刚重载，单独记录本轮结果，再发一轮模拟压力，分别记录两次候选数与实际目标。复测时不可将两轮都算成网页回收。

诊断页查询也会触发资格判断，仅凭 `DecisionResult.Urgent` 计数或通知送达无法确认回收。模拟不覆盖鸿蒙系统低内存处置。完成或中止后恢复调试开关原值，关闭本轮页面和服务，撤销映射，恢复无调试端口的实验包。

## 单独验证主框架等待响应

这组补测需要另加可延迟响应的本地站点，`urgent.py` 默认立即应答。每轮在独立配置新开一个无编辑的 GET 页，由空表单在本标签发起同源导航，分别试 POST 和 GET。服务器收到一次请求后先不返回响应头。立即断开该标签的调试会话，切回前台控制页，确认原文档已隐藏。仅对诊断页中仍显示上次已提交地址的唯一目标行执行一次紧急回收。若状态或归属不明确，直接放行响应并停止该项。

记录回收前后的状态及次数，再放行响应。预期同一后台标签完成一次导航，目标文档报告 `discarded=0`，无额外请求。分别记录服务端收到、放行、文档就绪三个事件。无需选中挂起页或重发表单。这个对照和已提交的 POST 文档保留是两个不同场景。

## 离线检查

在 HAP 仓库根目录运行 `python3 -B -m unittest -v phone.tests.test_fork_urgent`。服务只需 Python 3。测试使用随机回环端口，另用 Node.js 在模拟页面中检查事件时序和空 POST。建议使用 Node.js 24，若找不到 `node`，该脚本测试会跳过。
