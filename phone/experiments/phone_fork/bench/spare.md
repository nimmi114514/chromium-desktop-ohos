# 备用 Renderer 导航样本的离线判定

`spare.py` 使用 Chromium 158 浏览器进程的累计直方图和手机 fork 实验的 `CrForkReuse` 计数，判定单次导航是否采用已经就绪的备用 Renderer，或在备用 Renderer 超时后新建网页 Renderer。它只读取文件或标准输入，输出计数差分和判定。

## 输入

每轮从同一浏览器进程取三个快照。`baseline` 在种子页触发预热后、计时等待前取得，`before` 紧贴目标导航前，`after` 紧贴同一次导航完成后。两个采样区间保持前台窗口与配置一致，只在第二段进行目标顶层导航。既有分配、地址栏预热、另开标签或跨站重定向均可能导致额外计数。

三个快照都用浏览器会话执行 `Browser.getHistograms`，参数为 `{"query":"BrowserRenderProcessHost.","delta":false}`。每个快照的 `histograms` 接受完整 CDP 响应、响应中的 `result` 或其中的 `histograms` 数组。直方图尚未产生首条样本时可以缺席，零计数桶也可以省略。保留 `name`、`count`、`sum` 和各桶的 `low`、`high`、`count`。如果调用报错，保留错误并停止该轮，避免把失败的响应当空数组。

`reuse` 可填对应快照之前最近一条、同一浏览器进程的 `CrForkReuse` 累计值，字段为 `fresh`、`unassigned`、`web`、`reused`。无有效样本时省略或用 `null`。前后两个有效快照恰好新增一次已知 HTTP(S) 站点的新建分配，才可判定超时后新建。保留两次真实快照，避免为缺失的日志填零。

```json
{
  "baseline": {"histograms": {"histograms": []}, "reuse": null},
  "before": {"histograms": {"histograms": []}, "reuse": null},
  "after": {"histograms": {"histograms": []}, "reuse": null}
}
```

把示例中的空数组替换为实测内容，从 HAP 仓库根目录执行 `python3 -B phone/experiments/phone_fork/bench/spare.py sample.json`。省略路径时从标准输入读取。文档示例的空样本输出 `uncertain`。

## 判读

下表内直方图名称都带 `BrowserRenderProcessHost.` 前缀。数字为相应桶内新增的一条样本。

| 判定 | 等待期间 | 导航期间 |
| --- | --- | --- |
| `warm` | 相关直方图无增量 | `SpareRendererDispatchResult` 为 0，`SpareProcessMaybeTakeAction` 及其 `.NavigationRequest` 子项均为 4，`SpareRendererTaken.IsReady` 为 1。若提供了前后 `reuse` 计数，须只增加一次 `reused`。 |
| `cold` | `SpareRendererDispatchResult` 为 1 | `SpareProcessMaybeTakeAction` 及其 `.NavigationRequest` 子项均为 0，`NoSparePresentReason2` 为 2。`reuse` 的 `fresh` 和 `web` 均增加一次，其余两项无增量。 |
| `uncertain` | 或导航期间出现不符合上述计数组合的活动 | 多次分配、少了超时或采用证据、已存在宿主、计数回退及证据缺失均可能出现。 |

只要有完整的等待期 `reuse` 快照，这段的计数也必须保持不变。默认 60 秒来自 `phone/fork/renderer.patch` 中 `StartDestroyTimer` 使用的 `kAndroidSpareRendererTimeoutSeconds`。同一备用进程可在新的 `WarmupSpare` 请求中重新计时，超时组依据本轮新增 `kTimeout` 桶确认超时。浏览器汇总计数需要单次导航的采样窗口才能归因，工具无法用它们核对实际提交文档使用的系统进程。

`wait` 保存 `baseline` 到 `before` 的各桶差分，`navigation` 保存 `before` 到 `after` 的差分。输出不携带进程编号或网址。格式损坏或累计总数与桶不一致时，命令以退出码 2 报错。格式有效而证据不足的轮次保留 `uncertain` 和相应原因。已有 [本地测量页](README.md) 从网页本身记录 `fcp_ms` 和 `response_end_ms`。将测量值与通过判定的轮次配对，CDP 往返和 ArkUI 动画耗时另计。

## 第九轮 70 RS 初测

2026-12-26 使用手机默认实验布局的诊断包、临时配置及同一浏览器进程。种子页和目标页分别从两个回环主机加载，在前台同一标签跨站导航。保留 `bench.html` 的 360 组固定内容和初始排版，去掉自动滚动与提交。两次进入测量页前后都保持可见。记录 Performance Timeline 返回的毫秒值。

| 判定 | 观察到的变化 | responseEnd | 首个内容绘制 |
| --- | --- | ---: | ---: |
| 就绪备用被采用 | 导航采用、已就绪、已使用、复用各加 1 | 16.1 | 380 |
| 超时后新建 | 等待期超时加 1，导航未命中且原因为超时，新建和网页分配各加 1 | 45.5 | 492 |

每条路径各一次，先短后长。响应时间也发生了变化，不能把 112 毫秒差值全部归因于进程启动。下一组应交错顺序，同时在等待前后、目标导航前测 PSS。时间以实际事件计，种子页创建和采样本身也消耗时间。

从 HAP 仓库根目录执行 `python3 -B -m unittest phone.tests.test_fork_spare` 验证合成样本。
