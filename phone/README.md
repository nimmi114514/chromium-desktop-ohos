# Chromium 手机版预览

手机工程与桌面工程共用 Chromium 158 和系统桥接。手机使用独立包名和 ArkUI 界面。地址栏建议、标签切换、常用网站、历史记录、书签、下载和网站设置连接到 Chromium 的服务。普通页和无痕页均使用 Android Mobile UA 和对应的 Client Hints，内核版本分别取自 Chromium 158 和设备上的 ArkWeb。

在本仓库根目录、完成桌面内核及其依赖的编译后运行：

```sh
python3 phone/build.py
```

脚本在 WSL 的私有 overlayfs 挂载中应用 `native/phone-ui.patch` 并增量编译。HAP 构建从桌面 1.0.7 提取共用源码到 `phone/build/project`，在该副本中应用 `native/phone-hap.patch`，再用 Windows DevEco Studio 26 打包。只修改 ArkTS 后可运行 `python3 phone/build.py --reuse-phone-engine`。

包名为 `com.example.ohos.chromium.phone`。默认产物为 `phone/outputs/chromium-phone-0.1.0-arm64-unsigned.hap`。安装前需要为这个包名单独签名。如已有本机手机包签名配置，可通过 `--build-profile /path/to/build-profile.json5` 指定。

当前为 API 26 开发预览。V8 使用 JITless。启动时查询系统的 Native 子进程能力；手机不支持时使用 Chromium 单进程，网页与浏览器共享进程；「设置 → 关于 Chromium」显示实际渲染模式。此路径用于开发验证。当前支持常规浏览和本地标签分组。新标签页的账号图标和「设置 → 账号和 Google 服务」接入当前手机配置的 Chromium 登录与同步服务，可查看连接状态并选择同步内容。有无痕标签时，标签切换页提供普通标签、无痕标签和标签页组三个入口。普通网页使用自编 Chromium 158。无痕网页使用鸿蒙系统 ArkWeb 的隐私组件，和普通页共用同一个窗口。关闭最后一个无痕标签时清理 ArkWeb 隐私会话的 Cookie 和站点存储。参考 [Orbira 的手机运行模式](https://github.com/ShixmSimon/orbira-browser/blob/cc330252c0e014a64f4bf09ec5921df592e031e6/docs/OHOS_RENDERER_ISOLATION.md)。
