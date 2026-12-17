# Chromium 手机版 1.1.0（预览）

手机版使用 ArkUI 构建界面，包名为 `com.example.ohos.chromium.phone`。普通网页由自编 Chromium 158 渲染，无痕网页使用系统 ArkWeb 的隐私组件。两个模式共用一个窗口，默认以 OpenHarmony 手机身份浏览。Google 搜索和百度首页会额外携带 Android 兼容标识，Client Hints 仍报告 OpenHarmony。手动切换「桌面版网站」优先。

## 浏览与系统集成

- 标签总览支持切换普通和无痕标签、标签分组，以及撤销关闭。普通模式会保存当前标签和前进、后退记录，等待撤销的标签会从恢复列表中排除。关闭最后一个无痕标签会清理该隐私会话的 Cookie 和站点存储。
- 地址栏建议、常用网站、历史记录、书签、下载和网站设置接入 Chromium 服务。可从首页头像或「设置 → 账号和 Google 服务」登录、查看同步状态并选择同步内容。
- 如果账号提示需要验证身份才能同步密码，在账号页点「请验证是您本人在操作」。单进程设备会先提示保存普通标签页，重启进入仅允许 Google 账号站点的验证页。请事先保存未提交的内容，无痕标签页将关闭。完成后点「返回 Chromium」恢复普通标签页。网络中断不会取消已选的同步项目。
- 选中文字可调用系统分享，上传图片可选择图库、相机或文件。在「设置 → 自动填充和密码 → Google 密码管理工具」中可开启「填充密码前验证身份」。
- 普通网页可从键盘上方直接填充此网站的匹配账号，或点击钥匙、「选择密码…」、长按登录框选择「自动填充」打开密码面板。在 HTTPS 登录页，验证身份后可按网站或用户名搜索本机与 Google 账号中已同步到本机的网站密码。填入不同网站或端口前，面板会列出两个地址并请求确认。
- 「填充密码前验证身份」控制当前网站的推荐密码。打开完整密码列表始终需要身份验证，有效期两分钟，切到后台或离开当前页面即失效。鸿蒙密码保险箱由系统验证身份。
- 无痕页在可识别的 HTTPS 登录表单上显示键盘密码建议栏。可点选当前网站的账号，或点钥匙选择其他 Chromium 密码、鸿蒙密码保险箱。只有选中的凭据才会交给当前无痕页，切换标签或表单后需要重新选择。无痕模式不自动填入，也不提示保存或更新密码。跨域嵌入的登录框等不支持此建议栏，可尝试长按密码框，选择「自动填充」调用系统保险箱。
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

## 网页通行密钥

手机内核通过 HarmonyOS SDK 的 Online Authentication Kit 接入 WebAuthn。构建时使用 DevEco Studio 的 `hms/native` 头文件，设备端按权限动态加载系统库。默认包保留 Chromium 原有的验证方式。

华为要求网页通行密钥服务申请 [ohos.permission.ACCESS_FIDO2_ONLINEAUTH](https://developer.huawei.com/consumer/cn/doc/doccenter-capabilities/restricted-permissions/)，本地安装也需要授权。为手机包名取得授权并更新签名配置后，使用以下命令生成带权限声明的 HAP。

```sh
python3 phone/build.py --native-passkeys --build-profile /path/to/build-profile.json5
```

该配置输出到 `phone/outputs/native-passkeys/`。权限由系统授予，签名配置和设备能力仍需匹配。普通 HTTPS 页面可调用系统注册或验证通行密钥。条件式登录需要用户在建议栏点选「此设备」才会拉起系统验证。无痕页由 ArkWeb 处理。
