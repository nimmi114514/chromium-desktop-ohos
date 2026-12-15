# Chromium 手机版 1.0.9（预览）

手机版使用 ArkUI 构建界面，包名为 `com.example.ohos.chromium.phone`。普通网页由自编 Chromium 158 渲染，无痕网页使用系统 ArkWeb 的隐私组件。两个模式共用一个窗口，默认以 OpenHarmony 手机身份浏览。Google 搜索和百度首页会额外携带 Android 兼容标识，Client Hints 仍报告 OpenHarmony。手动切换「桌面版网站」优先。

## 浏览与系统集成

- 标签总览支持切换普通和无痕标签、标签分组，以及撤销关闭。普通模式会保存当前标签和前进、后退记录，等待撤销的标签会从恢复列表中排除。关闭最后一个无痕标签会清理该隐私会话的 Cookie 和站点存储。
- 地址栏建议、常用网站、历史记录、书签、下载和网站设置接入 Chromium 服务。可从首页头像或「设置 → 账号和 Google 服务」登录、查看同步状态并选择同步内容。
- 选中文字可调用系统分享，上传图片可选择图库、相机或文件。在「设置 → 自动填充和密码 → Google 密码管理工具」中可开启「填充密码前验证身份」。
- 手机桌面图标采用白底蓝色 Chromium 圆标。「设置 → 关于 Chromium」分别显示应用版本、内核版本和实际渲染模式。

## 构建与安装

在本仓库根目录、完成桌面内核及其依赖的编译后运行：

```sh
python3 phone/build.py
```

脚本在 WSL 的私有 overlayfs 挂载中应用 `native/phone-ui.patch` 并增量编译。HAP 构建从固定的桌面壳提交提取共用源码到 `phone/build/project`，在该副本中应用 `native/phone-hap.patch`，再用 Windows DevEco Studio 26 打包。只修改 ArkTS 后可运行 `python3 phone/build.py --reuse-phone-engine`。

默认产物为 `phone/outputs/Chromium_phone_unsigned.hap`。若已有与手机包名匹配的本机签名配置，可复用上一步编译的手机内核，生成签名包并安装：

```sh
python3 phone/build.py --reuse-phone-engine --build-profile /path/to/build-profile.json5
hdc install -r phone/outputs/Chromium_phone_signed.hap
```

## 运行限制

当前为 API 26 开发预览。自编 Chromium 的 V8 使用 JITless，启动时会查询系统是否支持 Native 子进程。在不支持的手机上，普通网页与浏览器共享一个进程。可参阅 [Orbira 的手机运行模式](https://github.com/ShixmSimon/orbira-browser/blob/cc330252c0e014a64f4bf09ec5921df592e031e6/docs/OHOS_RENDERER_ISOLATION.md)。
