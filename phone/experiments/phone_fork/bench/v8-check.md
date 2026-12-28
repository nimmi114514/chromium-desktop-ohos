# V8 沙箱布局与功能对照

仅适用于 Chromium 158 的 OHOS arm64 基线与本项目 `phone/fork/v8-sandbox.patch`。对照两版时分别冷启动，使用同样的独立测试配置与本地页面。功能与沙箱状态分开记录。

## 取数

只在开启回环调试端口且使用独立临时资料目录的诊断包上取数。调试连接只通过本机端口映射访问。确认连接的是该诊断实例后，仅打开和检查本轮测试页及内部直方图页。不要连接日常配置、枚举私人标签或读取私人页面。

1. 在本目录执行下列命令，把功能页单独放进临时目录并通过主机回环提供。需要在设备上运行时，经本轮获准的反向映射提供同一端口。在两个普通测试标签分别打开 `http://127.0.0.1:18792/v8-check.html` 和 `http://localhost:18792/v8-check.html`，保留两个站点的标签并等功能检查完成。两个站点不保证各自独占 Renderer。

   ```sh
   fixture_dir=$(mktemp -d)
   cp v8-check.html "$fixture_dir/"
   python3 -B -m http.server 18792 --bind 127.0.0.1 --directory "$fixture_dir"
   ```

2. 打开 `chrome://histograms/V8.Sandbox`，勾选「Include histograms from subprocesses」，点击「Refresh」。部分子进程样本异步导入。等候后再点一次「Refresh」，确认两项都有数据并观察计数是否稳定。计数仍变动时继续等待并刷新。每次采样使用同一轮刷新后紧接着读取的两项。
3. 在该诊断实例的 DevTools Protocol Monitor 中分别发送下面两条 `Browser.getHistogram` 命令。每条用其 `params` 对象作为命令参数。将两条原始 JSON 响应分别保存为 `mode.json` 和 `reservation.json`，可保存完整响应或其中的 `result` 对象。命令只读浏览器已汇入的样本，子进程刷新由上一步发起。

   ```json
   {"method":"Browser.getHistogram","params":{"name":"V8.SandboxMode","delta":false}}
   {"method":"Browser.getHistogram","params":{"name":"V8.SandboxReservationSizeGB","delta":false}}
   ```

用标准库把该轮原始响应转换成脚本输入。保留原始直方图的 `count`、`sum`，非空桶保留 `[low, count]`。

```sh
python3 -B - mode.json reservation.json > sample.json <<'PY'
import json
import sys

sample = {}
for path, expected in zip(sys.argv[1:], (
    "V8.SandboxMode", "V8.SandboxReservationSizeGB",
)):
    with open(path, encoding="utf-8") as source:
        response = json.load(source)
    histogram = response.get("result", response).get("histogram")
    if not histogram or histogram["name"] != expected:
        raise SystemExit(f"{path}: expected {expected}")
    sample[expected] = {
        "count": histogram["count"],
        "sum": histogram["sum"],
        "buckets": [[bucket["low"], bucket["count"]]
                    for bucket in histogram["buckets"] if bucket["count"] > 0],
    }
print(json.dumps(sample))
PY
```

每轮将 `sample.json` 另存为对应构建的文件名。测试结束只关闭本轮测试标签，停止服务，撤销本轮端口映射并移除上面创建的临时服务目录。

## 离线判读

每次只输入同一轮刷新后取得的两个累计直方图。以下为合成示例。

```json
{
  "V8.SandboxMode": {"count": 3, "sum": 2, "buckets": [[0, 2], [2, 1]]},
  "V8.SandboxReservationSizeGB": {"count": 3, "sum": 576, "buckets": [[64, 1], [256, 2]]}
}
```

在本目录按实际构建选择命令。省略文件名时从标准输入读取。

```sh
python3 -B v8_histograms.py --layout baseline before.json
python3 -B v8_histograms.py --layout 39bit after.json
```

脚本检查桶、计数、加权和以及两份分布是否相容。`absent`、空样本、重复键、矛盾或缺失时以非零状态退出，应重新取整组数据。退出成功表示输入有效。示例在 39 位布局下有 2 个模式 0 样本及 1 个模式 2 样本，`all_mode_0` 为假。

| 模式 | V8 预留 | V8 已确认 Smi 低地址连续保护 |
| --- | --- | --- |
| 0，`kSecure` | 完整 | 是 |
| 1，`kInsecure` | 原因不明 | 未知 |
| 2 | 部分 | 是 |
| 3 | 完整 | 否 |
| 4 | 部分 | 否 |

依据内核 `v8/src/api/api.cc` 的 `GetSandboxMode()`。Smi 指 V8 的小整数表示。只有全部样本为模式 0 时 `all_mode_0` 才为真。`full` 和 `partial` 按大小桶计数，`smi_accessible` 与 `smi_inaccessible` 沿用 V8 模式名，模式 1 单列 `unknown_reason`。`smi_accessible` 表示缺少连续保护的证明，不能据此推断某个地址实际可读写。

Chromium 158 的 `V8::IsSandboxConfiguredSecurely()` 只判断是否完整预留，模式 3 也会返回真。验收用 `GetSandboxMode() == kSecure`，同时要求 `v8/src/sandbox/sandbox.cc` 中的 `Sandbox::FinishInitialization()` 确认 `GetZeroSegmentSize()` 至少为 4 GiB 加 4 KiB。前者是沙箱自身的地址空间，后者是从地址零开始的保护区，两项独立记录。

`gin/v8_initializer.cc` 在 V8 初始化时记录两项，尺寸按字节右移 30 位，单位为 GiB。按 `v8/include/v8-internal.h` 和 `v8/src/sandbox/sandbox.cc`，完整预留上报沙箱本体加两端各 64 GiB 的保护区，不含额外尾部区域。基线为 1152 GiB，39 位布局为 256 GiB。部分预留比本体小，可逐次减半至 8 GiB。基线的 256 GiB 也可能是部分预留，因此不能从大小猜布局。

两份累计分布没有逐样本对应关系。子进程数据可能延迟并入，计数一致也不能证明已收齐。不要叠加同一进程多轮刷新结果，或据此指定某个 Renderer、推断当前进程数、物理内存用量和系统权限隔离。`process_roles` 和 `physical_memory_bytes` 始终为 `null`。

## 按进程角色核对预留

仅供内核仓库 `phone/fork/diagnostics/v8-reservation.patch` 的独立诊断构建。按上文汇入子进程样本后，以 `Browser.getHistograms` 读取 `{"query":"V8.Sandbox.OhosTrial.","delta":false}`。将响应的 `result` 对象保存为 `trial.json`，运行 `python3 -B v8_reservation.py trial.json`。连续刷新计数稳定后，每轮只保留最后一个累计样本。

- `Layout` 为沙箱本体大小，`Initial` 为 V8 计算的首次预留档位。前者大于后者时直接选择部分预留。部分预留时 `Reserved` 低于 `Initial` 表示至少降档一次。不同字段按角色各自汇总，存在多个取值时无法逐个进程配对。
- `Attempts` 为初始化期间符合筛选条件的大块匿名预留调用数。`Hint` 和 `NoHint` 区分是否传入地址提示。请求大小含适用的保护区、对齐余量，按 GiB 向上取整。值为系统错误码，0 仅表示该次映射成功。`HighRetry` 统计部分预留中映射成功后因位置偏高而释放重试的次数。
- `AddressLimit` 和 `DataLimit` 是初始化后读取的软限制，向上取整为 GiB。0 表示无限制，−1 表示读取失败，−2 表示上限为零。不能从单个错误码确定失败原因。
- 只有 V8 初始化返回后才发布。缺少样本时无法判断尚未尝试、初始化未完成或数据尚未汇入。零次调用、超出 80 条记录容量、样本计数不一致均拒绝解读。

## 本地功能页

打开自包含的 [v8-check.html](v8-check.html)。无需联网或输入数据。若本地服务附加 CSP，需允许页面内联脚本、Blob Worker 和 WebAssembly 编译。通过 CDP 的 `Runtime.evaluate` 按值读取 `window.v8Check`，等 `done` 为真。页面内 Worker 超时为 5 秒。超过外部等待期限仍未完成时记录未完成，不计为通过。

- `bytes`、`objects`、`floats`、`worker`、`intl`、`canvas` 分别检查字节数组、对象、浮点 DataView、专用 Worker 转移 ArrayBuffer、固定语言与时区格式化、二维画布。
- `wasm` 为 0 表示 API 未提供，1 表示加法模块运行成功，2 表示 API 存在但执行失败。JITless 可能出现 0，不能反推 JIT 状态。检查 `ok` 和 `timedOut` 后仍需单独比较两版 `wasm`，跳过这一项也可能得到 `ok=true`。

在 HAP 仓库根目录执行 `python3 -B -m unittest phone.tests.test_fork_v8_histograms` 和 `node --test phone/tests/fork_v8.mjs`。主机测试只用合成样本，Canvas 由测试替身提供。
