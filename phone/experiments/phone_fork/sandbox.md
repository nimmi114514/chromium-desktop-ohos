# 手机版渲染进程的安全隔离与发布评估

2026-12-28，Chromium 158.0.8116.0，70 RS，API 26。

**结论**　已发布的单进程手机版和 dev 的同 UID 多进程都没有证明具备独立的渲染器权限边界。dev 能隔开地址空间，部分渲染进程故障不再带走浏览器，也有额外的系统调用过滤。保留实验入口，在系统支持、实际权限和发布条件核清前，不建议默认启用这条路径。

## 先区分三层保护

| 范围 | 正式手机版在本机的回退路径 | dev 实验路径 |
| --- | --- | --- |
| 应用与其他应用之间 | 受[鸿蒙应用沙箱](https://github.com/openharmony/docs/blob/master/zh-cn/application-dev/file-management/app-sandbox-directory.md)和系统授权约束 | 同样受应用级限制 |
| 普通网页渲染器与浏览器之间 | 同进程，渲染线程不单独进入渲染器沙箱 | 不同进程，共用应用 UID。渲染器主线程观察到额外的系统调用过滤 |
| 网页之间 | 同源策略、站点权限等网页规则仍有作用。没有靠不同地址空间隔离普通网页 | 保留站点和存储分区检查。多个标签仍可能用同一个渲染进程 |

同进程不代表普通网页脚本可任意读写应用文件。需要额外防范的是渲染器自身出错或失去可信性后，系统还能否限制它接触浏览器数据和设备能力。[Chromium 多进程架构](https://www.chromium.org/developers/design-documents/multi-process-architecture/)与[站点隔离](https://www.chromium.org/Home/chromium-security/site-isolation/)分别说明进程边界和站点分配。

上述结论限于自编内核普通页。无痕页的 ArkWeb、系统 PDF 预览以及其他设备上的系统原生子进程都要分别验收。正式包的能力判断见 `phone/native/phone-hap.patch`，单进程渲染线程见内核 `content/renderer/in_process_renderer_thread.cc`。

## 70 RS 上实际测到的保护

在 1.1.3_dev 的临时测试配置打开六个本地 HTTP 页，间隔约 9 秒采样两次。两次均有 7 个进程，只观察到 1 个应用 UID。表中“主线程”指每个进程的线程组首线程。

| 角色 | 进程数 | 与浏览器同 UID | 主线程 seccomp 过滤器层数 | 主线程 NoNewPrivs 为 1 | 进程报告的线程总数，两次采样 |
| --- | ---: | ---: | ---: | ---: | --- |
| 浏览器 | 1 | 1 | 2 | 0 | 80、75 |
| 启动服务 | 1 | 1 | 2 | 0 | 1、1 |
| Renderer | 4 | 4 | 3 | 4 | 44、50 |
| Utility | 1 | 1 | 2 | 0 | 9、9 |

撤销测试映射并覆盖恢复无临时参数的默认 `1.1.3_dev` 后，再取样一次。9 个进程仍共用一个 UID，6 个 Renderer 的主线程均为 3 层过滤、NoNewPrivs 为 1。浏览器、启动服务和 1 个 Utility 的主线程仍为 2 层过滤、NoNewPrivs 为 0。只统计进程角色，未读取原有标签内容。

[seccomp](https://docs.kernel.org/userspace-api/seccomp_filter.html) 可限制系统调用，[NoNewPrivs](https://docs.kernel.org/userspace-api/no_new_privs.html) 限制通过执行新程序取得额外特权。层数没有说明具体拒绝哪些调用。相同 UID 也不能证明访问令牌、文件视图或系统服务权限相同。设备拒绝通过调试 shell 枚举线程目录，未验证每个线程。Utility 的样本不能推广到其他子类型。

在 HAP 仓库根目录运行以下只读采样。先将唯一连接的目标手机停在测试用普通页，等进程分配稳定。

```sh
python3 -B phone/experiments/phone_fork/bench/sandbox_status.py --hdc hdc.exe
python3 -B phone/experiments/phone_fork/bench/sandbox_status.py --hdc hdc.exe --renderer-threads
python3 -B -m unittest phone.tests.test_fork_sandbox_status
```

2026-12-28，70 RS 的 1.1.4_dev 在启动服务设置 NoNewPrivs 之前，打开六个本地页面后，稳定样本含浏览器、启动服务、一个 Utility 和四个 Renderer，只有一个应用 UID。前三类主线程有两层过滤，四个 Renderer 主线程均有三层并设置 NoNewPrivs。HDC 可读进程主线程状态，但无权枚举 Renderer 的线程目录。诊断工具对此单独报错，不能据此推断其余线程的过滤状态。

第二条命令另对 Renderer 的线程列表和启动时刻取两轮样本，校验线程归属和状态一致后仅汇总数量。系统不支持读取、线程数改变或记录不全都会放弃该轮。首线程结果单独保留。OHOS 的 `RendererMainPlatformDelegate::EnableSandbox` 在承诺提供 seccomp 时会检查实际启动标志。多线程安装路径请求 TSYNC，支持位仅表示平台具备该能力。源码检查无法替代逐线程观测。

脚本仅汇总本应用进程树。进程集合、父子关系变化，角色仍在启动，或字段不完整时丢弃样本。角色由线程组首线程的名称推断，无法识别的归为 `other`。不会输出原始进程号、身份编号、名称或页面。两次枚举间复用相同进程号和父进程号的情况仍可能漏检。输出没有自动判定“沙箱通过”的字段。

### 1.1.4_dev 的线程内复核

内核仓库的临时 `renderer-thread-status.patch` 只让渲染主线程、IO 线程和 Blink Worker 在各自的启动回调读取自己的状态。首轮在 70 RS 上，用独立资料打开一个创建专用 Worker 的本地页面，再合并子进程累计统计。五次 Chromium 渲染器沙箱启动均走多线程同步路径。主线程 5 次、IO 线程 5 次、Worker 1 次，读取各自的 `/proc/thread-self/status` 均得到 `NoNewPrivs=1`、`Seccomp=2`、`Seccomp_filters=3`。独立查询只拿到 NoNewPrivs，组合查询不可用。没有更改过滤以便查询。

加上专用、共享和服务 Worker 等四轮独立配置，五轮合计收到了 33 次主线程、33 次 IO 线程和 6 次 Worker 线程的状态，均为上述值。这五轮记录的 33 次沙箱启动也都走多线程同步路径。

以上是启动回调次数。一个 Worker 线程可承载不同任务，多个历史进程的样本也可能已经合并。不能把次数当作同时存活的线程数或进程数。辅助进程单独核对。默认包不读取这些状态文件。

手机 fork 实验还会在渲染线程建立前核实实际的 Chromium 过滤启动结果，并在启动服务中检查收到的句柄。其他应用沙箱、网页同源策略及站点隔离均不能代替独立的渲染器权限边界。[Lumie 159 的手机说明](https://github.com/miramira8295/chromium-hmos/blob/c535d47eb0bdc8b959f4d318b2efacd88fdf04d2/docs/OHOS_PHONE_FORK.md#L208-L209)也明确区分了同 UID 与权限隔离。其[启动参数](https://github.com/miramira8295/chromium-hmos/blob/c535d47eb0bdc8b959f4d318b2efacd88fdf04d2/overlay/arkweb/ohos_nweb/src/aura_shell/ohos_chrome_main_runner.cc#L667-L678)不作为本项目的过滤配置依据。

### 手机 fork 启动限制与服务兼容性

1.1.4_dev 在浏览器发送描述符前和子进程登记映射前各检查一次启动通道。沿用同版本 `content_descriptors.h` 的键，Renderer 和 Utility 必须各有一个 Mojo 流式套接字，只有 Renderer 接收一个有序分组的沙箱套接字。两端都须为未命名的本地地址。

启动前先确认两种套接字都能返回完整的 [SO_PEERCRED](https://man7.org/linux/man-pages/man7/unix.7.html)。每次启动还要核对创建套接字对时的进程号、有效用户和组。浏览器在创建服务前记录自己的进程号，子进程从服务继承这个值，不从启动参数读取。主机覆盖同 UID 的其他进程、凭据截断、查询失败、用户或组不匹配，以及两种通道的正常收发。70 RS 加入检查后 Renderer 和 Utility 均能启动，合成 XML 与 1×1 PNG 解码通过。凭据只反映创建时的身份，无法确认描述符转交后的当前持有者，也不改变应用权限。

启动服务在加载内核之前设置并读回 `NoNewPrivs`。设置失败或没有得到确认时，启动服务不进入握手，沿用启动前已有的回退流程。主进程不改此状态。根据 [Linux 内核说明](https://docs.kernel.org/userspace-api/no_new_privs.html)，该状态由后续创建的进程和线程继承，限制执行新程序时额外获取权限。它不改变 UID，也不撤销已经授予应用的目录和服务访问权限。

在独立临时资料中，对同一默认内核做了以下核对。一次写入虚构值后停止应用，重新打开同一资料，再核对两项值和进程状态。统计均为线程组首线程。

| 角色 | 重启前与重启后的数量 | NoNewPrivs | 系统调用过滤层数 |
| --- | ---: | ---: | ---: |
| 浏览器 | 1 | 0 | 2 |
| 启动服务 | 1 | 1 | 2 |
| 存储服务 | 1 | 1 | 2 |
| 渲染器 | 2 | 1 | 3 |

两个样本都只有一个应用 UID。localStorage 和 IndexedDB 的虚构值重启后均可读回。专用、共享、服务 Worker 各一次本地异步请求均有同一实例的完成回执。

恢复无诊断参数的默认开发包后，普通窗口一次抽样记录到浏览器、启动服务、一个 Utility 和六个 Renderer。九个进程仍共用一个 UID，各角色主线程的 NoNewPrivs 和过滤层数与上表一致。普通窗口未询问具体服务类型。渲染进程复用目标为 4，实际总数可以更高。

另外用独立诊断包尝试按原有沙箱类型启动辅助进程。常驻的辅助服务经 Chromium 进程类型核对为 `storage.mojom.StorageService`。批量启用后短时出现不同的存储宿主，同时启动服务收到重复的 SIGSYS 终止状态。已停止该试验，未用真实资料复测。另一次只选择 `data_decoder.mojom.DataDecoderService` 及其原有的 `kService` 策略。原配置能解析合成 XML 并解码 1×1 PNG，新策略下 XML 请求失去响应结果且子进程因 SIGSYS 退出，浏览器和存储服务仍在。两个试验都未进入默认包。

单独的诊断构建无法确认 SIGSYS 处于默认处理状态，按预设条件停止了该次解码启动，没有替换处理函数。该次退出由诊断代码主动触发，不能当成另一次系统拦截。

后续用独立资料分别测试平台默认调度、保留原线程调度、预热 Linux 上游会缓存的系统和线程池信息，以及在过滤启动后再初始化跟踪和 HangWatcher。启用 `kService` 的这些样本均未取得 XML 结果。为避免主线程和 IO 线程互相覆盖，最后两种组合用累积标记独立记录执行点。标记已到达主线程启动消息循环前，尚未见 IO 线程绑定 ChildProcess 接收器，也没有进入 XML 解析的记录。无法据此确定哪个线程触发了 SIGSYS。

启用新通道检查后，按原策略重新验证了合成 XML 和 1×1 PNG。在独立资料中写入两项虚构值，随后将本地站点切到只读版本再重启。站点仅收到读取与校验请求，localStorage 和 IndexedDB 均读回原值，排除了重启时再次写入的影响。

再加 `kService` 仍有同一退出状态。独立试验中用 [HiAppEvent 的崩溃事件](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-guides/hiappevent-watcher-crash-events/)只筛选本轮时间窗内的 NativeCrash 和 SIGSYS。注册成功，当前和下一次启动的观察窗口内均未收到匹配的栈。未读取外部日志，也未更换信号处理函数。继续按服务分别验证启动兼容性，保留现有过滤。日常包不带上述诊断。

同一台 70 RS 另用独立测试资料对比两个启用时点。一个在创建 I/O 线程后立即启用，另一个等待该线程执行就绪任务后再启用。两个时点均在接收服务请求前，均保留原版 `kService`。两次都在 XML 返回前收到 SIGSYS。同期原配置能完成两种解码。继续保留默认策略，具体触发调用仍待确认。

### 解码服务回归检查

内核仓库的 `phone/fork/diagnostics/decoder-smoke.patch` 只用于独立诊断构建。70 RS 在原有策略下启动一次 DataDecoderService，XML 和 PNG 接口均完成版本查询，合成 XML 的解析结果和 1×1 PNG 的像素都符合预期，随后服务正常退出。同包关闭测试开关后未触发用例。这里验证的是当前可用的功能路径。额外的 `kService` 过滤仍未通过兼容性验证，进程仍与浏览器共用 UID。

## V8 进程内沙箱

手机版当前构建已启用 V8 沙箱和指针压缩。Chromium 158 的 OHOS ARM64 目标沿用通用 Linux 的 1 TiB 沙箱布局。参照 [Lumie 的 159 补丁](https://github.com/miramira8295/chromium-hmos/blob/c535d47eb0bdc8b959f4d318b2efacd88fdf04d2/patches/ohos-v8-sandbox-39bit-159.patch)，独立实验把 V8 沙箱布局调整为 128 GiB，并采用 V8 针对小地址空间的类型化数组访问掩码。主机快照生成工具和设备端必须保持一致。这里讨论虚拟地址预留，不能用它推算物理内存降幅。[V8 进程内防护](https://v8.dev/blog/sandbox)与系统对应用身份和文件访问的限制分别验证。

### 第八轮实测

2026-12-26 在 70 RS 上按[取数说明](bench/v8-check.md)分别运行默认 fork 和 39 位实验。使用独立临时配置、相同的渲染进程目标 4、JIT 自动策略，均未开启 V8 低内存选项。先在两个回环站点运行同一[功能页](bench/v8-check.html)，保留两页取进程与内存快照，再用 `chrome://histograms/V8.Sandbox` 纳入子进程并读取两项累计直方图。仅操作本轮测试标签。

| 诊断包 | V8 模式 | 预留量 | 整树 PSS | Renderer 合计 PSS |
| --- | --- | --- | --- | --- |
| 默认 fork | 7 个模式 4 | 7 个 8 GiB | 564.0 MiB | 269.7 MiB |
| 39 位，首次启动 | 5 个模式 4 | 5 个 8 GiB | 560.3 MiB | 273.2 MiB |
| 39 位，再次冷启动 | 6 个模式 4 | 6 个 8 GiB | 534.9 MiB | 278.8 MiB |

**这台设备上未见 V8 沙箱模式提升，保留显式实验开关。** 三轮都落在部分预留的最小档，Smi 低地址范围也未达到 V8 的保护要求。模式 0 才是 `kSecure`。默认组在已运行的基线配置中取样，有两个原有标签。39 位组从一个空白标签开始，两轮均复刷到计数稳定。两项直方图是各自的累计分布，不能跨轮相加或归到具体进程。三轮进程快照均为浏览器、服务、一个 Utility 和四个 Renderer 共用一个 UID。Renderer 主线程均有三层 seccomp 过滤且 NoNewPrivs 为 1，其他主线程均为两层。进程状态与线程数有差异，样本不足以认定内存收益。

两个站点三轮均通过字节数组、对象、浮点、Worker 转移、国际化和 Canvas 检查。六次页面检查都没有 WebAssembly API，跳过该项。未测 JIT 各档、长时间稳定性及其他机型。

### 预留失败的范围

Chromium 158 的 `v8/src/sandbox/sandbox.cc` 在完整预留失败后按档减半。39 位布局完整预留需 128 GiB 本体和两段各 64 GiB 保护区。`v8/src/base/platform/platform-posix.cc` 为 4 GiB 对齐临时多申请 4 GiB 减一页，完整请求接近 260 GiB，之后的部分预留请求接近 68、36、20 和 12 GiB。

另用一次独立诊断，在启动 fork 服务前由浏览器逐个申请匿名、不可访问的私有映射，使用 `MAP_NORESERVE`，不指定地址。页大小 4096 字节。260 GiB 减一页返回 `ENOMEM`，68、36、20、16 和 12 GiB 各减一页均成功并立即释放。仅记录请求规模与结果，未读写映射。**可以排除这次浏览器早期只能申请 8 GiB 的猜测。** 该探针没有复现 V8 初始化的时点、地址提示和进程角色，不能由此推断系统固定位宽、精确上限或 V8 各次失败的原因。

### 第九轮实际预留路径

2026-12-26 在默认布局的单独诊断构建中，两次冷启动分别汇入 6、7 个 V8 通用样本，全部为模式 4、预留 8 GiB。按[分角色采样](bench/v8-check.md#按进程角色核对预留)，两轮各取得 5 个 Renderer 初始化记录。其余通用样本没有对应的角色记录，无法逐一配对。各轮每个 Renderer 的档位和结果一致。

| 观测 | 结果 |
| --- | --- |
| 沙箱本体和首次预留目标 | 均为 1024 GiB，尝试了完整预留 |
| 带地址提示的实际申请，向上取整为 GiB | 1380、516、260、132、68、36、20 全部返回 `ENOMEM`，12 成功 |
| 最终状态 | 对齐后预留 8 GiB。没有观测到因地址过高而释放重试 |
| 初始化后读取的软限制 | `RLIMIT_AS` 无限制，`RLIMIT_DATA` 为 16 GiB |

本轮确认了 V8 逐档回退的原因是映射失败。OHOS Renderer 在 Blink 和 V8 初始化前运行 `SandboxLinux::LimitAddressSpace`，其中调用 `ResourceLimits::Lower(RLIMIT_DATA, …)`。仅凭失败档位无法确定内核是否把这些不可访问的映射计入该限制，也没有测到连续可映射空间的上限。保留现有保护。前一轮启动早期浏览器的独立探针不代表 Renderer 的实际环境。没有对 39 位实验逐次采样。

两轮的两个站点共四次基础功能检查通过，均未提供 WebAssembly。相同的 [WebGPU 小缓冲区](bench/webgpu-check.md) 首轮未取得适配器，第二轮冷启动后写入、拷贝和回读通过 3/3。第二轮报告 WebGPU 和硬件合成启用。仍需确定首次适配器未就绪的具体原因。

2026-12-28，1.1.4_dev 的三次独立冷启动分别收集到 9、7、7 个 Renderer 样本。每次映射尝试均将请求字节数与初始化前后的数据段软限制配对。23 个样本的限制均为 16 GiB，七档较大请求共 161 次均高于限制且返回 `ENOMEM`，最小请求 23 次均低于限制且成功。最终均为模式 4、部分预留 8 GiB，无高地址重试。这只能说明失败与该边界吻合，尚未证明内核将相应映射计入数据段。测试保留了系统限制与 V8 原有回退行为。

低地址保护还需单独解决。Chromium 158 的 `gin/v8_platform.cc` 从 PartitionAlloc 读取零段大小。当前 OHOS 构建未启用用户零段，`PartitionAddressSpace::GetZeroSegmentSize()` 只能返回零。V8 需要至少 4 GiB 加 4 KiB 的连续保护证明。即使改进了沙箱本体预留，沿用这套构建仍只会得到模式 3，无法通过[模式 0 验收](bench/v8-check.md)。这是源码推论，实机尚未观察到完整预留。适配库和后加载的 Chromium 库依赖共用的 libc 堆，保留现有分配器和系统限制。

[只读资源传递评估](resource-isolation.md)单独记录跨 UID 资源装载的前提。配套内核仓库 `phone/fork/isolated/` 有禁止降级的独立启动器主机测试，未改动手机实际启动选择。

## 系统支持与上线条件

[现有启动探针](../child_process/README.md)已请求隔离模式和独立 UID，两项配置均返回成功。在这台手机和现有签名下，ArkTS、NDK 能力查询均为否，隔离与普通创建都返回 `16010004`。华为的 [Native 子进程 API](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/capi-native-child-process-h/) 将该状态定义为多进程模式关闭，公开支持范围列出 PC/2in1 和 Tablet。本机 SDK 的 `AbilityKit/native_child_process.h` 还注明，独立 UID 配置从 API 21 提供，只在隔离模式下生效。没有证据表明给普通手机包多声明一个权限就能解决。

[EmbeddedUIExtensionAbility](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-guides/embeddeduiextensionability/) 需要设备具备多进程配置，其用途是嵌入界面。公开资料未确认它能在普通手机托管自研渲染器并分配独立 UID。系统 ArkWeb 的进程模式只适用于对应的系统组件。

当前以手机同 UID fork 为基线。项目暂不计划通过官方应用市场分发，平台咨询草稿仅供存档。上线前重点核对当前实现的权限边界，以及不支持 fork 或服务启动失败时的回退。

用专用测试目录、合成空文件和本地服务对照父进程与两个并发子进程。分别验证直接访问和浏览器授权的访问，按用途单独验收 Utility。将来若使用系统隔离接口，先核实真实身份和权限，再接入渲染器。

### 已核对的构建与启动路径

- 普通手机版与实验包分别构建。打包前检查 `libadapter.so` 和 `libchrome_main_web.so` 中的 `IsPhoneForkBrowser` 动态符号，两库的实验模式都要与本次选择一致。复用内核时同样检查。用两套实际库交换组合，8 种模式中只接受 2 种匹配组合。另核对了两个已签名包中的双库和 ArkTS 启动标志。增加子进程回收接口后，用实际实验库验证旧库配旧库、新库配新库可用，任一方向的新旧混用均在打包时被拒绝。这项检查不能证明两库来自同一提交，仍需保证它们与资源包来自同一轮构建。
- 实验启动脚本只在系统明确回答不支持、设备为手机且满足普通启动条件时主动选择同 UID 路径。系统支持时优先走平台接口。离线测试在启动参数中加入重复的旧实验标志，核对系统支持、查询异常、崩溃恢复、凭据验证与显式单进程。后四种在系统不可用时保持现有单进程策略。版本名后缀只用来辨认测试包，不能代替产物检测。
- 在 HAP 仓库运行 `node --test phone/tests/jit.mjs` 与 `python3 -B -m unittest phone.tests.test_fork_build`。这两项覆盖应用侧选择和构建配置。另按[探针主机验证](../child_process/README.md#主机验证)复核强制隔离请求在配置或系统启动失败时不会尝试普通启动，测试只覆盖探针。

### 内核接入前的检查

- 手机 fork 实验只接受普通启动。调用方显式要求隔离时，两个 `base::LaunchProcess` 入口和适配器均在派发前拒绝。Renderer 保留调用方的隔离要求及 Chromium 原有沙箱描述符。打开 `ENABLE_ISOLATED_CHILD_PROCESS` 的构建不能使用这个同 UID 实验。当前支持系统子进程的设备仍使用普通 appspawn。实验补丁同时去掉了启动和接收处的整条命令行日志。
- 非实验包仍使用原系统路径。Chromium 158 的 `content/browser/child_process_launcher_helper_ohos.cc` 为 Renderer 请求隔离。默认 `isolated_level = 0` 时，`ohos/adapter/multiprocess/child_process_manager.cc` 会将其转成普通启动。即使打开隔离宏，具名配置路径在设置隔离模式失败后仍可能继续，也没有同时请求独立 UID。70 RS 系统能力查询为否，尚未在支持系统子进程的手机上回归。
- 未来的强制隔离模式需要单独保留请求语义。缺少构建支持、配置接口、独立 UID 支持，或设置、启动、身份确认任一步失败时都应结束该次尝试。禁止重试普通模式、旧接口或实验服务。先验证系统分配的身份与访问范围，再交付浏览器资源。保持其他产品原有启动行为，单独回归不要求隔离的角色。
- `content/renderer/BUILD.gn` 在 OHOS 选用 `renderer_main_platform_delegate_ohos.cc`。它调用 Chromium 的沙箱初始化，并在报告支持 seccomp BPF 时检查过滤器已启动。`sandbox/policy/linux/bpf_base_policy_linux.cc` 选用 OHOS 基线，`sandbox_linux.cc` 在多线程初始化时请求同步过滤器。默认选项没有启用命名空间沙箱。下一步由应用内部对实际承担网页工作的线程做匿名自检。
- `content/utility/utility_main.cc` 中 Linux 与 ChromeOS 的沙箱初始化分支未包含 OHOS。下一步按具体服务类型核对启动和过滤策略、继承或显式传递的文件描述符、资源和系统服务权限。不能把 Renderer 的结果套用到 Utility。
- 对照单进程基线，另验新增启动服务、共享预载、句柄生命周期、异常退出和回退。独立 UID 只是身份信号之一。功能回归、内存、长时稳定性和安全性分别给出结论。

### 可供提交的技术咨询

> 我们正在将 Chromium 自研内核适配 HarmonyOS 手机。API 26 的手机测试环境中，Native 子进程能力查询为否，普通及隔离启动均返回 16010004。请问普通第三方浏览器是否有受支持的多进程渲染方案，或可申请的正式能力？如有，请说明适用设备、系统版本、签名条件、进程数限制及应用市场分发要求。我们需要确认多个渲染器可否分别取得不同的系统身份，能否限制其访问浏览器私有目录、直接联网和调用敏感系统服务，并仅通过主进程授权的 IPC 取得必要资源。
