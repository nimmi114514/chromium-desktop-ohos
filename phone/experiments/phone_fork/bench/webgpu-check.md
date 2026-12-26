# WebGPU 缓冲区回读检查

使用目标 Chromium 构建，从本机 HTTP 回环地址打开 [webgpu-check.html](./webgpu-check.html)。保留当前 WebGPU 功能和后端配置。页面只创建两个 8 字节缓冲区，用三个数据样本检查写入、GPU 拷贝和 CPU 映射回读。

等待页面给出结果，或用 CDP `Runtime.evaluate` 读取 `window.webgpuCheck`，设置 `returnByValue: true`。对象仅有三个字段。

| 字段 | 取值 |
| --- | --- |
| `done` | 完成或超时后为 `true` |
| `status` | `running`、`insecure_context`、`api_unavailable`、`adapter_unavailable`、`adapter_failed`、`device_failed`、`operation_failed`、`readback_mismatch`、`passed` 或 `timeout` |
| `roundsPassed` | 已逐字节验证的轮数，范围 0–3 |

超时为 8 秒。只有 `passed` 和三轮通过才表示该次读回成功。API 不可用、没有适配器或环境不满足安全上下文时记录为未覆盖。设备、提交或映射失败需要结合构建和进程诊断判定。单次通过仅覆盖该页面的固定大小缓冲区和本次进程路径。用独立请求或冷启动复测时，记录构建版本和每次结果。

主机合成测试使用 Node 24，从 HAP 仓库根目录运行 `node --test phone/tests/fork_webgpu.mjs`。
