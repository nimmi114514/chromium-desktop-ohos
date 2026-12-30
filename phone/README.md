# Chromium for OHOS · 手机版

[下载发行版](https://github.com/nimmi114514/chromium-desktop-ohos/releases) · [构建与签名](docs/build.md) · [账号与密码](docs/accounts.md) · [反馈问题](https://github.com/nimmi114514/chromium-desktop-ohos/issues) · [桌面版](../README.md)

面向鸿蒙手机、折叠屏和平板的 Chromium 浏览器。ArkUI 原生界面会根据屏幕和窗口尺寸调整布局。在宽屏上，可直接拖动顶部标签页排序。折回外屏后，仍可继续浏览同一组标签页。

| 项目 | 说明 |
| --- | --- |
| 开发版本 | [1.1.4](app.json5)（预览） |
| 目标平台 | HarmonyOS / OpenHarmony · arm64 · API 26 |
| 网页渲染 | 普通标签页使用 Chromium 158.0.8116.0，无痕标签页使用系统 ArkWeb |
| 应用包名 | `com.example.ohos.chromium.phone` |

## 下载与安装

从 [GitHub Releases](https://github.com/nimmi114514/chromium-desktop-ohos/releases) 下载 `Chromium_phone_unsigned.hap` 后，**需要自行签名才能安装**。开发版本可能领先于发行版。

- **首次安装**　可使用第三方侧载工具为手机版 HAP 签名并安装，或按照[构建指南](docs/build.md)使用 DevEco Studio 配置签名、打包并安装。两种方式都请核对[签名所需权限](docs/build.md#签名与安装)。
- **覆盖升级**　沿用与已安装版本兼容的签名。手机版和桌面版包名不同，可以分别安装，不能相互覆盖。

## 主要功能

- **标签页**　左右滑动工具栏切换网页，在总览中管理标签组或撤销关闭。重启后可恢复普通标签页及其前进、后退记录。
- **个性化**　支持顶部或底部地址栏、自定义工具栏快捷方式、每日壁纸和壁纸取色。
- **媒体与下载**　长按图片即可预览和缩放。支持系统视频画中画、后台下载和通知栏进度。
- **本地文件**　在文件管理器中长按文件，选择「其他应用打开」里的 Chromium。支持 HTML、MHTML、PDF、文本和常用图片、音视频格式。文件在新的普通标签页中打开。
- **外部应用**　普通网页可以请求打开微信或支付宝。请核对来源网站，确认后再跳转。商家只提供二维码时，需要按商家的提示操作。
- **账号与登录**　支持 Google 账号同步、密码自动填充和通行密钥，也可从鸿蒙密码保险箱选择凭据。[查看使用指南](docs/accounts.md)
- **无痕浏览**　无痕网页和无痕标签总览使用系统窗口隐私保护。关闭最后一个无痕标签页后，浏览器会清理该会话的 Cookie 和站点存储。

## 多进程模式

1.1.4 的手机和折叠屏默认使用单进程。在「设置 → 关于 Chromium」连点 7 次「内核版本」，返回设置，进入「Developer options → 多进程模式」。阅读安全提示并确认后，重启 Chromium 生效。关闭也需重启。

平板默认使用系统原生多进程，开关只读。系统不支持时自动回退到单进程。

## 已知限制

- 多进程可减少网页崩溃对其他标签页的影响，但可能占用更多内存。不支持原生子进程的手机会在开启后使用[实验性多进程](experiments/phone_fork/README.md)，子进程与浏览器共用应用身份，可能降低安全性。建议仅在测试设备上试用，避免登录账号、付款或访问不受信任的网站。
- 手机版支持标准视频画中画。仅提供文档画中画（Document PiP）的网站无法打开自定义小窗。
- 无痕模式的网页能力取决于系统 ArkWeb 版本，部分网站的表现可能与普通模式不同。

## 参与开发

[构建指南](docs/build.md) 介绍了如何准备[内核仓库](https://github.com/nimmi114514/chromium-ohos)、生成独立的手机工程、签名和运行测试。界面源码位于 [ets/](ets/)，手机端补丁位于 [native/](native/)。

[提交问题](https://github.com/nimmi114514/chromium-desktop-ohos/issues/new)时，请附上设备型号、系统版本、应用版本和复现步骤，并注明使用的是普通还是无痕标签页。布局问题请注明内外屏及分屏状态。应用和内核版本可在「设置 → 关于 Chromium」中查看。
