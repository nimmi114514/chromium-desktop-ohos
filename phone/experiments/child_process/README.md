# 手机版原生子进程实验

用当前手机版包名、签名和调用进程测试鸿蒙是否允许本应用启动原生子进程。仅在下面的显式实验构建中加入探针。普通构建和桌面工程都不会引入实验库，两个手机版构建共用同一套浏览器启动判断。探针不修改启动参数、权限或 Profile。

## 独立 UID 和系统沙箱

2026-12-25 在 Mate 70 RS、API 26、1.1.3_dev 和原签名下，用测试专用目录冷启动一次。先请求 `NCP_ISOLATION_MODE_ISOLATED` 和 `SetIsolationUid(true)`，两项成功后才调用带配置的启动接口。即使能力查询为否也记录实际返回码。以下是两次独立请求的结果。

| 纯测试入口 | 配置模式 | 配置独立 UID | 启动结果 | FD 通信和子进程权限 |
| --- | ---: | ---: | ---: | --- |
| 隔离 | 0 | 0 | 16010004 | 未运行 |
| 普通对照 | 0 | 未请求 | 16010004 | 未运行 |

两个能力查询均为 0。父进程的 INTERNET 权限检查为 1，子进程未创建，无法判断其权限。独立请求禁止降级，若系统接受启动就结束本轮，避免占用剩余名额。普通对照只在隔离启动未获接受时单独记录。探针只检查权限，不连接网络或访问用户文件。

[华为原生子进程接口](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/capi-native-child-process-h/)说明了不同设备的支持范围。OpenHarmony 的 [AppMgr 启动检查](https://github.com/openharmony/ability_ability_runtime/blob/a0047a48162ef9b18dd403c14925058d506c3d0f/services/appmgr/src/app_mgr_service_inner.cpp#L11142-L11178)在[分配独立 UID、设置隔离和禁网](https://github.com/openharmony/ability_ability_runtime/blob/a0047a48162ef9b18dd403c14925058d506c3d0f/services/appmgr/src/app_mgr_service_inner.cpp#L11230-L11280)前执行。[AppSpawn](https://github.com/openharmony/startup_appspawn/blob/751538e417925348ef212077030f464355da71a4/modules/common/appspawn_adapter.cpp#L54-L80)还处理渲染进程的权限令牌。这些公开实现有助于理解启动顺序，商用系统仍需实测。

后续若获准启动，先核对 FD 应答、进程身份、父子 UID 不同、父进程有 INTERNET 而子进程没有。再对照两个并存子进程的身份、测试专用空文件可见性、直接回环连接与浏览器代理联网，最后核实 Chromium 实际渲染进程。仅配置成功、启动成功或单项权限检查均不足以确认完整隔离。

## 早期普通模式实测

2026-12-25 在一台系统报告为 phone、API 26 的手机上，以 1.1.3 原有签名覆盖安装。两次冷启动都得到以下结果。

```text
ark=0 supported=0 socket=0 config=0 start=16010004 plain=16010004 pong=-1 pidDistinct=-1 pidMatch=-1 uidSame=-1 legacy=16010004
```

两种能力查询都返回不允许。套接字和配置创建成功，三个启动接口均返回 `NCP_ERR_MULTI_PROCESS_DISABLED`。没有启动子进程，未测到跨进程通信。此结论只适用于本次设备、系统和应用身份。系统或授权变化后可以重复验证。

## 构建和读取

在 HAP 仓库根目录按[手机构建指南](../../docs/build.md)准备 API 26 SDK、匹配的手机内核和签名配置。探针使用独立的 `phone/build/probe-runtime/`，仅在已有匹配的探针内核时加上 `--reuse-phone-engine`。

```sh
python3 -B phone/build.py --child-process-probe \
  --build-profile phone/build/project/build-profile.json5
```

实验工程位于 `phone/build/child-process-probe/`，产物位于 `phone/outputs/child-process-probe/`。只在获准的测试机上覆盖安装完整实验 HAP。包名和正式包相同，会中断浏览，不能和正式版并存。恢复时使用原签名正式 HAP 覆盖安装，禁止卸载和清数据。

用 SDK 的 HDC 预先监听 `hdc -t "$device" shell hilog -T CrChildProbe`，冷启动普通窗口。构建参数生成约 5 秒后在后台线程尝试一次，跳过密码验证专用启动。每个进程最多执行一轮。只记录状态和错误码，不输出 PID、UID、页面或账号信息。若无日志，先检查当前进程及日志级别，不能据此判定系统拒绝。

| 字段 | 含义 |
| --- | --- |
| `ark` | 实际启动路径中的 ArkTS 能力查询。1 允许，0 不允许，-1 查询抛错 |
| `supported` | 后台线程独立调用 API 26 的 C 接口查询 |
| `isolated` | 1 为强制隔离及独立 UID 请求，0 为普通对照 |
| `socket`、`config`、`uidConfig` | 本地 socketpair、隔离模式、独立 UID 配置。0 成功，-1 未执行，-2 配置对象创建失败 |
| `start`、`plain` | 依次对应 StartNativeChildProcessWithConfigs 和 StartNativeChildProcess。仅普通组前者返回 801 或 16010004 时才尝试后者 |
| `pong`、`pidDistinct`、`pidMatch` | 只有三者均为 1 才确认经传入 FD 双向通信成功、执行进程与父进程不同且与系统报告的子进程一致。两端各有 3 秒 IPC 时限 |
| `uidSame` | 双方 UID 相同为 1。仅凭独立进程不能确认沙箱隔离 |
| `parentInternet`、`childInternet` | 两端各自调用 OH_AT_CheckSelfPermission 的结果，1 允许，0 拒绝，-1 未收到结果 |
| `legacy`、`callback`、`proxy` | 前两条路径均未启动时试 CreateNativeChildProcess。单独记录同步返回、异步结果和代理是否存在。旧接口的空入口不提供 FD 回环 |

启动接口的 -1 表示未调用。801 和 16010004 的定义见[华为原生子进程 API](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/capi-native-child-process-h/)。通过本实验后仍需单独验证真实 Renderer 的 Mojo 握手、沙箱和异常恢复。

## 主机验证

令 `T` 指向已导入 SDK 的 Chromium 源树。在 WSL 模拟系统启动决策并用独立 Linux 进程验证通信。覆盖拒绝、通信成功、FD 名称错误、PID 不匹配、超时及第二个入口成功。隔离组还检查两项配置失败时均拒绝启动、拒绝后不降级，以及权限结果不同但 UID 仍相同的情况。测试代码不打进 HAP。

```sh
X=phone/experiments/child_process
test_dir=$(mktemp -d)
"$T/third_party/llvm-build/Release+Asserts/bin/clang" -std=c11 -Wall -Wextra -Werror \
  -Wno-ignored-attributes -Wno-unknown-attributes -Wno-availability \
  -idirafter "$T/ohos_sdk/openharmony/native/sysroot/usr/include" \
  "$X/probe.c" "$X/host_test.c" -o "$test_dir/probe"
timeout 12 "$test_dir/probe"
```
