# Renderer 启动资源的只读传递

2026-12-26，手机版 dev，Chromium 158.0.8116.0。**可行性核对，尚未接入。** 当前 Renderer 按路径读取资源。改传只读文件描述符（FD）能减少它对目录访问的依赖。限制访问浏览器数据仍取决于[系统隔离与权限验收](sandbox.md)，同 UID 实验不能证明这一点。

## 当前资源

`phone/build.py` 先运行共享壳的 `scripts/prepare_chromium_runtime.sh`，再用手机内核同轮生成的 `resources.pak` 覆盖共享包。核对本轮未签名实验 HAP 的 `resources/resfile/`，每个 Renderer 可按以下六个**独立文件**准备资源。

| 用途 | 文件 | 子进程可复用的 Chromium 接口 |
| --- | --- | --- |
| 国际化 | `icudtl.dat` | `InitializeICUWithFileDescriptor` |
| V8 | `snapshot_blob.bin` | `V8Initializer::LoadV8SnapshotFromFile` |
| 语言 | `locales/<实际语言>.pak` | `ResourceBundle::InitSharedInstanceWithPakFileRegion` |
| 通用和缩放资源 | `resources.pak`、`chrome_100_percent.pak`、`chrome_200_percent.pak` | `AddDataPackFromFileRegion`，分别沿用无缩放、100%、200% |

包内有 228 个语言包，含变体。由浏览器按实际解析的语言和包内清单选一个，保持回退语言与 ICU 默认语言一致。本轮 `gen/tools/v8_context_snapshot/buildflags.h` 关闭 context snapshot。V8 地址空间或快照配置变更后重新核对生成头、实际快照和主库版本。

[Lumie 159 的启动实现](https://github.com/miramira8295/chromium-hmos/blob/c535d47eb0bdc8b959f4d318b2efacd88fdf04d2/overlay/base/process/launch_ohos.cc#L331-L431)在同 UID fork 分支提前返回。它给系统隔离 Renderer 增加六个必需 FD，另可选主题字体缓存，并按[快照配置](https://github.com/miramira8295/chromium-hmos/blob/c535d47eb0bdc8b959f4d318b2efacd88fdf04d2/overlay/base/process/launch_ohos.cc#L481-L488)选择文件。本项目首轮只考虑表中六项，系统字体仍要单独核对。

## 接入点与限制

- 现有 `CmdArgsHelper.ets` 把 `resourceDir` 放进 `--bundle-installation-dir`，内核 `content/browser/renderer_host/render_process_host_impl.cc` 传给 Renderer，`base/base_paths_ohos.cc` 解析为 `DIR_ASSETS`。先在浏览器侧确认设备能逐个打开这些资源，检查只读、非空普通文件和版本。不要下发整个 HAP、目录、用户配置或主题缓存。当前 OHOS 的 `GetMapping()` 只传 FD 和逻辑 ID，丢失文件范围，不能靠 ZIP 偏移限定访问。
- 可在 `content/browser/child_process_launcher_helper_ohos.cc` 的 `BeforeLaunchOnLauncherThread` 中仅对目标 Renderer 增加六个不冲突的数字 ID，在取映射前用 `PosixFileDescriptorInfo::Transfer` 接管 FD。计入 Mojo、共享内存和 sandbox socket 后检查最终总数。本项目 `phone/fork/fork_server_ohos.cc` 上限为 16，原有项最多可占 10 个。[系统原生启动](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/capi-nativechildprocess-development-guideline/)也限制为 16 项，每个名称最多 20 字符。严格启动实验使用十进制数字名，并将序列化参数含末尾 NUL 的总量限制在 150,000 字节内。这是工程采用的保守阈值。缺项、重复或超限应终止本次试验启动，保留普通启动路径原有行为。
- `base/process/launch_posix.cc` 将映射交给 `ChildProcessManager`。实验路径经 `SCM_RIGHTS`、`RunBrowserChild` 和 `AppSpawnCommunication`，到 `content/app/content_main_runner_impl.cc` 才填充 `GlobalDescriptors`。此处可用 `TakeFD` 取出并移交 ICU、V8，随后在 `chrome/app/chrome_main_delegate.cc` 加载语言包和通用包。注意 `AddDataPackFromFileRegion` 失败只记日志，须另验各包实际加载结果。
- `content/browser/v8_snapshot_files.cc` 当前没有 OHOS 预载分支。直接追加 `--shared-files` 会使 `content/app/content_main.cc` 更早按物理 FD 表读取，假设 FD 为逻辑 ID 加 3，与此处的重映射不符。

## 验证范围

WSL 离线验证已从 `phone/build/fork-project` 的资源目录以只读方式打开六个文件，经本地套接字传给独立 Python 子进程。发送端立即关闭 FD，接收端核对只读模式和文件类型，建立只读映射后关闭 FD，逐项比对未签名 HAP 的大小与 CRC32。两组均匹配，`zh-CN` 共 34,444,421 字节，`en-US` 共 34,435,655 字节。这只验证文件一致性与主机传递。

配套内核仓库 `phone/fork/isolated/host.sh` 另用六项只读资源验证了原生参数封装。可指定可信 HAP、暂存目录和语言。先逐项核对文件大小和 SHA-256，随后将同一批已打开的只读描述符交给测试进程，避免校验后重新按路径打开。默认实验和 39 位实验的中文包均已验证。主机端模拟重新编号和反序传递，使用真实的 `NativeChildProcessArgsWrapper::Parse` 核对接收端逻辑 ID。源描述符无效、目标重复、参数拆分丢失和独立 UID 配置失败时都拒绝启动。模拟启动不代表系统已授予独立身份。

设备验收仍需分别确认系统身份与权限、最终 FD 数量、并发启动与退出后的句柄回收。用合成页面验证日期和语言、JS、两档图片及错误页。缺失或损坏必需资源时应明确失败，不能静默改回路径加载。只记录类别、计数和结果，避免输出路径、命令行和用户信息。
