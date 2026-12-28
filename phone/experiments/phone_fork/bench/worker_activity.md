# 三类 Worker 的存活观察

用独立、未登录的临时浏览器配置。每轮运行 `python3 -B worker_activity.py` 并使用打印的两个回环地址。默认 18795 端口。保留两个地址的同一随机路径，将片段都设为 `#dedicated`、`#shared`、`#service`、`#forward`、`#forwardshared`、`#forwardpair` 或 `#after`。每轮只选一种。页面加载时只开始被动观察。

1. 先在 owner 点 **Start Worker**，再点 **Probe Worker**，确认 `idle` 回执。Service Worker 要等 owner 显示 `controlled=true`。Shared Worker 做两轮，分别保留 owner 为唯一客户端，以及先在 observer 点 **Join as a Shared Worker client** 并探测确认两页收到同一实例回复。开始计时前先切回 owner，再切到 observer 并保持可见。仅打开 observer 不会连接 Shared Worker 或控制 Service Worker。
2. 空闲轮在门槛前后各探测一次，中间保持无任务。工作轮在预期回收前启动 **Start 12-second request**，等页面出现 `working` 且终端出现 `task started`。在请求完成后记录 `done`、`failed` 或缺失回执，再探测一次。每次比较回执的实例标识。Service Worker 的主动探测可能唤醒新实例，任务在 `event.waitUntil()` 内完成。终端的 `task response` 表示服务端到了发送响应的时点，Worker 回复 `done` 才证明它收到了响应。
3. 核对 owner 的请求次数。切回原 owner 查看 `wasDiscarded` 与新增 `get owner`。该页重载后不会自行重建 Worker。Service Worker 轮结束点 **Unregister Service Worker**，只移除此轮范围的注册。关闭两个测试页，停止服务，再结束此轮临时浏览器配置。

运行回收对照时按 [同目录的回收测试](worker-locks.md) 加四张持有文档 Web Lock 的保护页，使同一实验实例达到六个已加载 HTTP 标签。禁用常规内存节省，使用 65 秒短测参数，记录 `CrForkDiscard` 并核对任务实际覆盖回收扫描。请避开后台页和 Worker 的调试会话。可另外直接运行桌面 Chromium 检查夹具，桌面结果无法验证 OHOS 策略。

这里的工作是一次有上限的异步回环请求。它用于比较无任务和有请求的行为，覆盖范围不含 CPU 繁忙、锁、所有事件、内存收益或真实低内存。四秒无回执可能来自停顿或冻结。单凭它无法判定页面回收或 Worker 崩溃。Service Worker 的空闲退出和后续唤醒可以是正常生命周期行为。观察测试不修改产品回收策略。

从 HAP 仓库根目录运行 `python3 -B -m unittest -v phone.tests.test_fork_worker_activity`。自测覆盖本机 HTTP 路由和 Node.js 中夹具脚本的状态、回执、控制权切换、转发范围与 Service Worker `waitUntil` 接线。回收和浏览器生命周期需另行实测。

## 专用 Worker 经 Service Worker 转发

两个地址分别用 `owner/#forward` 和 `front/#forward`。在 owner 点 **Start Worker**，等到 `controlled=true` 且探测得到 `idle`。只有本轮 `owner/relay.js` 已控制 owner 时才会创建专用 Worker。切到 front，在预期回收前点一次 **Start forwarded request**。默认仍延迟 12 秒。使用 `--task-seconds 20` 可让请求跨过回收扫描。主机可设 1 至 80 秒。三种等待转发结果的模式上限为 30 秒，直接请求上限为 20 秒。提前响应后的独立请求另有 90 秒超时。

专用 Worker 发一次无正文的本地 POST。Service Worker 只匹配本轮精确的任务地址和省略凭据的空 POST，通过 `respondWith(fetch(...))` 转发并加入固定标记 `X-Worker-Relay: 1`。这项标记只用于区分夹具请求路径。未收到标记时服务端返回 403，记录 `task rejected forward`，该轮不计入转发结果。

| 信号 | 能确认的行为 |
| --- | --- |
| `task started forward`、`task response forward` | 服务端收到了带标记的请求，并到达尝试发送响应的时点 |
| front 上的 `done` | 专用 Worker 收到成功响应并广播给观察页 |
| `owner received forward` | 创建 Worker 的原文档通过专用消息通道收到成功回执，再单独上报。重载后的 owner 无法接收旧通道消息 |
| 新增 `get owner` 和 `owner wasDiscarded 1` | 返回 owner 时浏览器重新加载了被回收的文档 |

记录这些事件的先后顺序。仅缺少完成回执不能断定回收。重载后不会自动重建专用 Worker。结束时点 **Unregister Service Worker**，只移除此轮 owner 范围内的注册。用新的随机路径做下一轮。

2026-12-28 在 Linux Chromium 独立临时资料中核对了三种结果。2 秒和 23 秒延迟均有原文档回执。请求期间手动刷新，第二次加载报告 `wasDiscarded 0`。在独立一轮用临时扩展调用 `tabs.discard` 回收指定测试页，回访报告 `wasDiscarded 1`。后两轮均未收到原文档回执。这些结果只验证夹具能分辨三种时序，鸿蒙端自动回收需要单独测量。

## 单客户端共享 Worker 经 Service Worker 转发

新起一轮，仅打开一个 `owner/#forwardshared` 和一个 `front/#forwardshared`。在 owner 点 **Start Worker**，等到 `controlled=true` 后用 **Probe Worker** 确认 `idle`。只有 owner 连接 `owner/forwardshared.js`。front 只经广播通道探测和发送任务，不显示 **Join** 按钮。切到 front 点一次 **Start forwarded request**。

本轮的 `owner/relayshared.js` 只转发精确匹配 `task/forwardshared` 的空 POST。凭据和标记校验与专用 Worker 轮相同。服务端应依次记录 `task started forwardshared`、`task response forwardshared`、`owner received forwardshared`。最后一项由原文档从共享 Worker 的首个专属端口收到成功消息后上报。广播中的 `done` 只能确认共享 Worker 收到了响应。切回原页时另查 `get owner` 和 `owner wasDiscarded`。结束后点 **Unregister Service Worker**。

2026-12-28，Linux Chromium 156 独立临时资料中，2 秒和 23 秒请求均有原页回执。3 秒请求中途手动刷新后，服务端尝试返回响应，原文档没有回执，重载标记为 `wasDiscarded 0`。这只验证夹具，未测鸿蒙自动回收。

## 同一共享 Worker 的两个后台客户

使用同一轮随机路径，分别在三个独立标签打开以下相对地址。不要用保留 opener 的窗口，避免关联窗口规则影响回收。转发任务上限 30 秒，本轮使用 `python3 -B worker_activity.py --task-seconds 24`。

1. 在 `owner/#forwardpair` 点 **Start Worker**。等待 `controlled=true` 和服务端的 `owner connected forwardpair`。此时探测应返回 `waiting`，任务不会发出。
2. 在 `owner/peer#forwardpair` 点 **Start Worker**。`peer` 末尾没有斜杠，仍在同一个 Service Worker 的控制范围内。等待 `controlled=true` 和 `peer connected forwardpair`。两页连接相同的 `owner/forwardpair.js`，分别用私有端口登记。重复登记不能替换原端口。
3. 切到 `front/#forwardpair`，让两个客户同时留在后台。此页只做广播观察，不连接共享 Worker。探测得到 `idle` 后点一次 **Start forwarded request**。确保 `task started forwardpair` 到 `task response forwardpair` 之间覆盖两个客户各自的回收检查。计时应分别从两个页面离开前台时起算。
4. 只有 `owner/relaypair.js` 给精确匹配的 `task/forwardpair` 空 POST 加上标记，服务端才接受。核对一次请求、一次响应和两个私有端口分别触发的 `owner received forwardpair`、`peer received forwardpair`，后两者顺序不限。仅有广播 `done` 无法证明两个原文档都收到回执。
5. 保持两页隐藏，观察请求结束后宽限期和后续检查。分别回访时，核对 `get owner`、`get peer` 和各自的 `wasDiscarded`。若有一个隐藏页在请求期间被回收，它的私有回执可能缺失，仍需检查回收记录。重载不会自动连接。最后点 **Unregister Service Worker**，只移除本轮注册。

使用每标签省内存定时器时，分别记录两页到期时间。使用手机主动扫描时，它每次只选一个候选，页面数降低后可能不再满足回收门槛，不能据此断言第二页仍被保护。

## 提前响应后由 Service Worker 完成写请求

每轮只发一次任务。两个独立标签分别使用 `owner/#after` 和 `front/#after`。观察页在本轮 Service Worker 的控制范围外。使用 45 秒每标签回收诊断包时，在主机运行 `python3 -B worker_activity.py --task-seconds 60`，也可用 55 到 65 秒。默认的 12 秒无法覆盖这一回收窗口。

1. 在 owner 点 **Start Worker**，等到 `controlled=true` 并探测到 `idle`。切到 front，保持前台。在 owner 隐藏约 5 至 8 秒时点一次 **Start forwarded request**。
2. 专用 Worker 向 `task/after` 发空 POST。控制它的 `owner/relayafter.js` 立即通过 `respondWith` 返回 202。只有专用 Worker 经私有端口把这一状态交给原文档后，服务端才会记录 `owner accepted after 202`。原请求上限 20 秒。
3. 同一次 fetch 事件同步调用 `waitUntil`。Service Worker 另发一个独立的空 POST，带转发标记和自己的 90 秒超时，不继承原请求的取消信号。服务端记录 `task started after`，它与原文档回报的先后顺序不固定。检查原请求结束后的 30 秒宽限是否早于回收检查到期，回收是否早于服务端的 `task response after`。保持 owner 隐藏，不再发送消息或探测。
4. 后台请求收到 204 后，Service Worker 在 `waitUntil` 结束前回报结果。它只检查任务前后受控客户是否存在，包含窗口和 Worker，不输出客户信息。最后的回报单独限时 5 秒。看到回报后才回访 owner 并核对 `get owner` 和 `owner wasDiscarded 1`，最后移除本轮注册。

| 回报 | 含义 |
| --- | --- |
| `service received after empty` | 任务开始时有受控客户，收到 204 后检查时已没有。结合回收时间与回访标记判断原页是否先于响应被回收 |
| `service received after present` | 请求完成，检查时仍有受控客户。可另用不回收的对照组核验 |
| `service received after unknown` | 请求完成，未确认初始客户存在或客户查询失败 |
| `service failed after` | 后台请求异常或响应码非 204 |

只有 `task response after` 表示服务器尝试返回。缺少最终回报可能来自 Worker 终止、网络异常或回报失败。整个应用退出、注册被移除、Worker 崩溃、超时和系统内存强杀均不在本轮范围。不要据此承诺真实写请求一定持久化，也不要自动重发。

## 70 RS 的 16 秒写请求对照

2026-12-28，1.1.4_dev，独立临时资料和六个本地页面。主动回收门槛只在试验中缩为 65 秒，普通包仍为 30 分钟。前台页发起任务后，Worker 以 POST 请求本地服务。延迟响应设为 16 秒，客户端上限 20 秒。观察是否收到同一实例对应的“已完成”消息。服务端只记录收到请求与尝试返回的时刻。表中时间均从观察页可见后开始算，首次观察到回收有轮询误差。

| 修复前场景 | 发起请求 | 发现回收 | 服务端返回 | 观察页收到完成通知 |
| --- | ---: | ---: | ---: | --- |
| 专用 Worker | 80.14 秒 | 86.90 秒 | 96.14 秒 | 否 |
| 共享 Worker，仅一个客户端 | 80.30 秒 | 87.70 秒 | 96.30 秒 | 否 |
| 共享 Worker，观察页也连接 | 79.94 秒 | 84.68 秒 | 95.94 秒 | 是 |
| Service Worker 使用 `waitUntil` | 80.05 秒 | 88.38 秒 | 96.05 秒 | 是 |

四轮回访原页均发现 `document.wasDiscarded` 为真。专用 Worker 和单客户端共享 Worker 在回收后也不再回应探测。另有一次专用 Worker 的 12 秒任务在回收前已完成，该轮有回执，未作为中途回收样本。

| 修复后场景 | 发起请求 | 服务端返回 | 观察页收到完成通知 | 随后探测仍为同一实例 | 首次观察到回收 |
| --- | ---: | ---: | --- | --- | ---: |
| 专用 Worker | 80.64 秒 | 96.64 秒 | 是 | 是 | 150.15 秒 |
| 共享 Worker，仅一个客户端 | 79.73 秒 | 95.73 秒 | 是 | 是 | 149.42 秒 |

两项各复测一次，任务完成后都能回收。原页回访只多出一次 GET，四张持锁页无新增主文档请求。回收时间取首次看到的调度结果，复核原页的 `document.wasDiscarded`。这里的时间受 30 秒扫描间隔影响，不能据此推算普通包的精确回收时刻。

手机 fork 的主动回收会根据内核创建的网络工厂标识和 Worker 实例标识，将非安全 HTTP 方法的在途请求关联到活动文档。重定向、取消、请求完成和工厂销毁均沿用外层请求的生命周期。最后一个请求完成后再留一个 30 秒复查间隔。不检查请求正文、网址或用户身份。该策略依赖网络服务在浏览器进程内运行。它无法确认所有脚本善后已完成，也不覆盖 Service Worker 先响应再继续的任务、长时间 GET、仅计算任务或系统强制回收。服务端收到 POST 后不自动重发。

## 70 RS 的 Service Worker 转发对照

2026-12-28，1.1.4_dev，独立测试资料。只在临时包中为回环页启用每标签省内存定时器，首轮计时缩到 30 秒。未改系统内存或用户设置。测试服务器将转发请求的响应延迟设为 20 秒。计时起点为原页切到后台时第一个观察页发出的主文档请求。每个 POST 只受理一次，转发标记必须匹配。

| 原始请求 | 服务端收到 | 第一次检查 | 服务端返回 | 原文档收到 | 后续检查 |
| --- | ---: | --- | ---: | ---: | --- |
| 专用 Worker 转发，修复前 | 18.23 秒 | 回收 | 38.24 秒 | 未收到 | 回访重新请求 |
| 专用 Worker 转发，修复后 | 16.71 秒 | 延后 | 36.71 秒 | 36.76 秒 | 第二次延后，第三次回收 |
| 单客户端共享 Worker 转发，修复后 | 16.59 秒 | 延后 | 36.59 秒 | 36.64 秒 | 第二次延后，第三次回收 |

共享 Worker 轮在原页和观察页之间另开同源的 `front/#dedicated` 空闲页，无需启动任务。原页收到回执后切回该空闲页，观察到 `document.wasDiscarded`，两个观察页合计请求三次。共享 Worker 的唯一连接仍来自原页。

对照的专用 Worker 直接发出 16 秒 POST 时，原有逻辑已能延后回收，观察页收到完成通知。直接请求的超时为 20 秒，不能将延迟同样设为 20 秒来判定丢失回执。

转发时，网络服务看到的请求可能属于 Service Worker。修复后由原始专用或共享 Worker 的加载器保留一条生命周期管道，浏览器按发起方确认所属 Worker，最后一个请求完成后保留 30 秒宽限。网络回退可能同时持有两份引用。关闭管道与释放网络请求分别减计数。异步注册和最后一次回收资格检查仍存在时序窗口。服务端响应、观察页的广播和原文档回执分别核对。已回收的原页均在回访时报告 `document.wasDiscarded`，主文档共请求两次。

### 70 RS 双客户端复测

另用 45 秒计时的临时包。两张后台页先后连接同一共享 Worker，第三张观察页只收广播。以下时间从观察页请求到达测试服务器开始计算。

- 两页均未持有 Web Lock。第 26.04 秒服务端收到唯一一次转发 POST，两个标签到期时都选择重试。
- 第 50.04 秒服务端响应，两张原页各自在第 50.13 秒报告一次来自私有端口的完成消息。
- 第二轮检查仍在写入完成后的 30 秒宽限期内，两页都延后。第三轮检查分别回收两页。逐页回访时，各自的主文档累计请求两次，均报告 `wasDiscarded 1`。

该样本验证了一次写入同时保护两个已连接的后台文档。未测两个客户端分别发起多个并行写请求或真实系统低内存。

### 70 RS 提前响应后继续写入

同一套 45 秒临时包，独立测试资料，按观察页请求的到达时间计算。后台 POST 在第 6.12 秒到达服务器。原文档在第 6.16 秒通过专用 Worker 收到 202，第一次检查允许回收，第 50.04 秒前已确认回收。服务端第 66.12 秒返回 204，第 66.17 秒收到 Service Worker 的独立回执 `service received after empty`。回访原文档得到 `wasDiscarded 1`，共请求两次。

本轮只覆盖 `waitUntil` 持有的独立空 POST。测试没有复用原请求的取消信号，也没有关闭浏览器。保持 Chromium 默认的 Service Worker 生命周期，不据此延长原文档的保护期。
