# Chromium for OHOS

适配 HarmonyOS / OpenHarmony（arm64 / API 26）的 Chromium 158.0.8116.0 浏览器 HAP 工程，桌面版和手机版的应用版本均为 1.1.2。

| 版本               | 适用设备   | 架构与界面                                                   |
| :----------------- | :--------- | :----------------------------------------------------------- |
| **桌面版**         | 平板、2in1 | Chromium 158.0.8116.0 桌面浏览器，支持多窗口                 |
| **手机版（预览）** | 手机       | ArkUI 原生手机界面，使用 Chromium 158 内核 |

## 下载与安装

**安装前需要自行签名。** 请选择以下任一方式。

- **第三方侧载工具**　从 [GitHub Releases](https://github.com/nimmi114514/chromium-desktop-ohos/releases) 下载对应的 `Chromium_desktop_unsigned.hap` 或 `Chromium_phone_unsigned.hap`，使用支持鸿蒙 HAP 签名的侧载工具签名并安装。
- **DevEco Studio**　按照[桌面版构建与安装流程](#快速构建与安装桌面版)或[手机版构建与签名指南](phone/docs/build.md)配置签名、打包并安装。

## 仓库架构与前置依赖

本仓库仅包含应用壳与打包工程，**无法单独编译出完整浏览器**。构建前需先在配套内核仓库编译原生库与运行资源：

| 仓库                                                         | 职责                                              |
| :----------------------------------------------------------- | :------------------------------------------------ |
| **[chromium-ohos](https://github.com/nimmi114514/chromium-ohos)** | Chromium 158 内核源码补丁、依赖适配与原生构建工具 |
| **[chromium-desktop-ohos](https://github.com/nimmi114514/chromium-desktop-ohos)**（本仓库） | ArkTS 应用壳、系统接口桥接、应用配置与 HAP 打包   |

## 核心特性与版本说明

- **桌面版通行密钥**支持鸿蒙系统认证器、Google 密码管理工具和其他设备扫码。可选方式取决于网站请求、设备能力和已有凭据。扫码界面只在蓝牙扫描启动后显示二维码，关闭弹窗即停止扫描。
- **手机版**：
  - 提供独立手机版界面（新标签页、标签总览、历史、书签、下载），包名为 `com.example.ohos.chromium.phone`，输出路径 `phone/outputs/`（详见 [手机版构建说明](phone/README.md)）。
  - 支持 Google 账号登录与同步、系统分享、图片选择、密码自动填充及冷启动标签恢复。
- **相对 132 基线的核心改进**：
  - 升级接入 Chromium 158 与 API 26 构建配置，压缩打包原生库并排除冗余 `.pak.info` 映射文件。
  - 按实际构建配置选择 V8 快照，保留全部语言资源 PAK。
  - 补充显示 HDR、亮度与色彩能力桥接，恢复屏幕锁定认证与 PIN 能力查询。

## 现状与已知限制

- **渲染与媒体**：支持 AVC/HEVC 硬件解码、DrDc 独立合成线程、Vulkan/Dawn WebGPU 及基础 HDR 播放；网站 HDR 选流与面板色准尚未完整验收。
- **未启用/未支持项**：Graphite、TreesInViz、WebNN 暂未启用；DRM 受保护内容（如 Widevine 会员视频）暂不支持。
- **账号同步**：支持 Google 账号登录与同步（需要自备 OAuth client id / 代理环境）。

## 目录结构

```text
AppScope/                              # 应用身份、名称、图标等全局配置
chromium/                              # 桌面版 HAP 入口模块
├── libs/arm64-v8a/                    # [构建产物] 同步后的原生库（不入库）
web_engine/                            # ArkTS 系统桥接与浏览器核心封装
├── src/main/resources/resfile/        # [构建产物] 同步后的 ICU、PAK 与 V8 快照（不入库）
phone/                                 # 手机版 ArkUI 界面、补丁与独立打包脚本
scripts/                               # 内核运行时准备脚本
build-profile.json5                    # API 26 构建配置模板
```

## 快速构建与安装（桌面版）

> **环境要求**：Windows DevEco Studio 26（含 API 26 SDK）+ WSL2（用于编译原生内核）。首次构建请先完整执行[内核仓库构建流程](https://github.com/nimmi114514/chromium-ohos#从两个仓库构建完整-hap)。

### 1. 克隆项目（保持同级目录）

```sh
git clone https://github.com/nimmi114514/chromium-ohos.git chromium158-ohos
git clone https://github.com/nimmi114514/chromium-desktop-ohos.git chromium-2in1-hap
```

### 2. 编译原生内核

```sh
cd chromium158-ohos
python3 scripts/build_native.py --stage chrome --jobs 4 --keep-going 1
```

### 3. 配置本地签名

使用 DevEco Studio 打开 `chromium-2in1-hap`，在 **Project Structure → Signing Configs** 中为包名 `com.example.ohos.chromium` 配置个人签名证书（勿将私钥或密码提交至 Git）。

桌面版的 `chromium/src/main/module.json5` 已声明 `ohos.permission.ACCESS_FIDO2_ONLINEAUTH`。签名 Profile 的 `allowed-acls` 也要包含这项权限。若更新前的 Profile 没有该项，请在 DevEco Studio 中为桌面包名更新授权和签名配置。手机版的授权不能代替桌面版的授权。

> **提示**：可执行 `git update-index --skip-worktree build-profile.json5` 避免本地签名修改污染 Git 状态。

### 4. 同步资源并打包 HAP

在 `chromium158-ohos` 目录下执行自动同步与打包：

```sh
python3 scripts/build_hap.py --stage install
python3 scripts/build_hap.py --stage hap --build-mode release
```

*若通过 DevEco Studio 手动打包，需先在 WSL 中执行运行时同步脚本：*

```sh
cd ../chromium-2in1-hap
bash scripts/prepare_chromium_runtime.sh ../chromium158-ohos/src ../chromium158-ohos/src/out/OHOS
```

### 5. 安装与启动

构建产物生成于 `outputs/Chromium_desktop_signed.hap`，使用 `hdc` 安装至设备：

```sh
hdc install -r outputs/Chromium_desktop_signed.hap
hdc shell aa start -a EntryAbility -b com.example.ohos.chromium
```

## 开源致谢

- **[Nyaacho0v0/chromium-2in1-hap](https://github.com/Nyaacho0v0/chromium-2in1-hap)**：本项目基于其 Chromium 132 HAP 工程（提交 [`cc241f6`](https://github.com/Nyaacho0v0/chromium-2in1-hap/commit/cc241f6d431c52144afe58f3d4232ca7c9658c43)）继续开发，保留原有版权与许可声明。
- **[OpenHarmony-TPC](https://github.com/OpenHarmony-TPC/chromium_src)**：提供 `pc_chromium_132` 平台适配参考实现。
- **[Chromium 项目](https://chromium.googlesource.com/chromium/src/)** 及 **Haitai FangYuan** 等相关社区贡献者。
