# Chromium for OHOS · 手机版

[下载发行版](https://github.com/nimmi114514/chromium-desktop-ohos/releases) · [构建与签名](docs/build.md) · [账号与密码](docs/accounts.md) · [反馈问题](https://github.com/nimmi114514/chromium-desktop-ohos/issues) · [桌面版](../README.md)

面向鸿蒙手机和折叠屏的 Chromium 浏览器。ArkUI 原生界面会根据屏幕和窗口尺寸调整布局。在宽屏上，可直接拖动顶部标签页排序。折回外屏后，仍可继续浏览同一组标签页。

| 项目 | 说明 |
| --- | --- |
| 开发版本 | [1.1.4](app.json5)（预览） |
| 目标平台 | HarmonyOS / OpenHarmony · arm64 · API 26 |
| 网页渲染 | 普通标签页使用 Chromium 158.0.8116.0。无痕标签页在多进程模式下使用 Chromium，单进程下使用系统 ArkWeb |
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
- **在线 PDF**　普通标签页使用 PDFKit，可从浏览器菜单下载原文件，滚动查看页码，双击放大或恢复适宽。长按选字后可使用系统菜单，支持的服务取决于设备。多进程无痕标签页会先询问是否下载。

## 已知限制

- 在不支持原生子进程的设备上，普通网页与浏览器共用一个进程，缺少独立渲染进程提供的隔离。
- 手机版支持标准视频画中画。仅提供文档画中画（Document PiP）的网站无法打开自定义小窗。
- 单进程模式下，无痕网页由系统 ArkWeb 渲染，部分网站的表现可能与普通模式不同。

## 参与开发

[构建指南](docs/build.md) 介绍了如何准备[内核仓库](https://github.com/nimmi114514/chromium-ohos)、生成独立的手机工程、签名和运行测试。界面源码位于 [ets/](ets/)，手机端补丁位于 [native/](native/)。

[提交问题](https://github.com/nimmi114514/chromium-desktop-ohos/issues/new)时，请附上设备型号、系统版本、应用版本和复现步骤，并注明使用的是普通还是无痕标签页。布局问题请注明内外屏及分屏状态。应用和内核版本可在「设置 → 关于 Chromium」中查看。
