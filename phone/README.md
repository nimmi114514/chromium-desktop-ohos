# Chromium 手机版 1.1.2（预览）

手机版使用 ArkUI 构建界面，包名为 `com.example.ohos.chromium.phone`。普通网页由自编 Chromium 158 渲染，无痕网页使用系统 ArkWeb 的隐私组件。两个模式共用一个窗口，默认以 OpenHarmony 手机身份浏览。Google 搜索和百度首页会额外携带 Android 兼容标识，Client Hints 仍报告 OpenHarmony。手动切换「桌面版网站」优先。

## 浏览与系统集成

- 普通网页上长按已加载的网络图片，可在菜单中选择「预览图片」。预览支持双指缩放、双击、拖动和在新标签页打开。预览内容取自 Chromium 当前页面，只有主动打开原图时才会导航。
- 普通网页可以通过标准视频画中画接口打开鸿蒙系统小窗。手机版不向网站提供文档画中画接口（Document PiP），以便支持两种方式的播放器选用视频画中画。仅支持文档画中画的网站无法使用自定义小窗。能否自动进入还取决于网站、浏览器的自动画中画权限和系统支持。
- 无痕网页和无痕标签列表启用系统窗口隐私保护。保护未就绪时会遮挡内容，失败后可重试或返回普通标签页。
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

构建前请同步更新 HAP 仓库和 [chromium-ohos 内核仓库](https://github.com/nimmi114514/chromium-ohos)。脚本在 WSL 的私有 overlayfs 挂载中先应用本目录的 `native/phone-ui.patch`，再应用内核仓库的 `phone/phone-media.patch`，最后增量编译。HAP 构建从固定的桌面壳提交提取共用源码到 `phone/build/project`，在该副本中应用 `native/phone-hap.patch`，再用 Windows DevEco Studio 26 打包。只修改 ArkTS 后可运行 `python3 phone/build.py --reuse-phone-engine`。更新原生补丁后需先重新编译手机内核，或换用同一版本的手机版 `libadapter.so`、`libchrome_main_web.so` 和 `resources.pak`。旧版运行库无法向菜单提供预览数据。

默认产物为 `phone/outputs/Chromium_phone_unsigned.hap`，包含网页通行密钥权限声明。安装需要已获该权限的手机签名 Profile。没有授权时，请使用下文的兼容包。若已获授权，可复用上一步编译的手机内核生成签名包并安装。

```sh
python3 phone/build.py --reuse-phone-engine --build-profile /path/to/build-profile.json5
hdc install -r phone/outputs/Chromium_phone_signed.hap
```

## 运行限制

当前为 API 26 开发预览。手机版声明了 `ohos.permission.kernel.ALLOW_WRITABLE_CODE_MEMORY`。构建前请确认手机签名 Profile 已包含该授权。每次启动时，只有确认系统未开启高级安全模式、应用具备该权限，且一页临时内存通过 V8 所需的权限切换检查，才启用 JIT。查询异常、结果未知或检查失败时自动使用 JITless。浏览器还会单独查询系统是否支持 Native 子进程。在不支持的手机上，普通网页与浏览器共享一个进程。可参阅 [Orbira 的手机运行模式](https://github.com/ShixmSimon/orbira-browser/blob/cc330252c0e014a64f4bf09ec5921df592e031e6/docs/OHOS_RENDERER_ISOLATION.md)。

## 网页通行密钥

在「设置 → 自动填充和密码 → 通行密钥」选择普通网页创建新通行密钥时的保存位置。默认优先使用获授权且可用的鸿蒙系统通行密钥。系统服务不可用而 Google 密码管理工具可用时，默认选中 Google。选择「每次询问」可在创建时从可用方式中选择。手动指定的保存位置不可用时，创建时会询问其他可用方式。点「恢复默认保存位置」可重新跟随设备能力。

保存偏好仅在当前设备生效。它不会转移已保存的通行密钥，也不会限制登录来源。登录时可使用与当前网站匹配的 Google 通行密钥，在支持系统服务的设备上也可主动选择「鸿蒙系统通行密钥」。取消选择会结束本次弹窗。

Google 同步状态可在本页的「密码和通行密钥」查看。密码和通行密钥共用一个开关，内核分别同步这两类数据。「通行密钥同步已开启」表示通行密钥数据类型正在运行、下载状态为最新且本地模型已就绪。首次使用仍可能需要验证身份或输入 Google 密码管理工具的 PIN 码。

在网站的账号安全设置中发起创建，确认网站、账号和保存位置。下次网站发起通行密钥登录时，可以点登录框里对应的通行密钥，或使用网站的通行密钥按钮。完成验证后浏览器会向网站返回签名，密码框可以保持为空。

在网站请求身份验证时，手机可以通过鸿蒙系统验证来创建和使用 Google 密码管理工具中的通行密钥。优先使用已录入的指纹，没有可用指纹时使用符合要求的人脸识别。通行密钥仍由 Google 密码管理工具保存和同步。首次启用、重新验证账号或在其他设备上恢复时，Google 仍可能要求输入 PIN 码。

如果这台设备以前只使用 Google PIN，可以在 Google PIN 提示里点「启用生物验证」，也可从「设置 → 自动填充和密码 → 通行密钥」进入。Chromium 会询问是否重启进入 Google 验证页。确认前请保存未提交的输入和需要的无痕页。只有新的设备注册成功加入当前账号后，Chromium 才会替换本机原有的 PIN 注册记录。取消时不会删除 Google 通行密钥。

同时支持两种验证方式的设备，可以在同一页关闭「优先使用生物验证」来改用 Google PIN。取消指纹或人脸验证将取消本次操作。该选项与密码自动填充的验证开关、鸿蒙系统通行密钥的验证方式相互独立。

Google 密码管理工具需要辅助 PIN 码时，手机使用 ArkUI 密码输入框。首次设置时点「下一步」，可在数字 PIN 和字母数字 PIN 之间切换。输入完成后点确认或键盘完成键。已有 PIN 的验证页可使用「忘记 PIN 码」入口。取消或切换标签页后，之前的输入不会提交给新的请求。

网站允许跨设备登录时，点「使用其他设备上的通行密钥」并选择「使用手机或平板电脑」。打开两台设备的蓝牙，允许 Chromium 使用蓝牙，用保存了通行密钥的另一台设备扫描本机显示的二维码，并在那台设备上确认。网站只允许 USB 安全密钥时，浏览器直接提示插入安全密钥。

二维码面板使用独立的蓝牙低功耗扫描会话。只有扫描成功启动后才显示配对码。关闭面板、切到后台或蓝牙关闭时停止扫描，扫描满两分钟也会暂停。登录请求仍有效时可以点「重试」。只要网页仍在请求通行密钥，取消后再点原登录框即可重新选择。网页结束请求后入口会消失。

在单进程手机上，如果 Google 要求解锁通行密钥，Chromium 会先询问是否重启进入隔离验证页。继续操作会保存普通标签页并关闭无痕页，未提交的输入可能丢失。验证完成后返回原网站，重新发起登录或创建通行密钥。原网站的请求不会跨重启保留。

跨设备使用需要把通行密钥保存在同一个 Google 账号的 Google 密码管理工具中。iPhone 和 iPad 可按 [Google 的设置说明](https://support.google.com/chrome/answer/13168025?co=GENIE.Platform%3DiOS&hl=zh-Hans) 选择 Chrome 作为提供方。保存在其他提供方的通行密钥不会随 Chromium 的密码开关自动迁移。

### 可选的鸿蒙系统通行密钥

手机内核通过 HarmonyOS SDK 的 [Online Authentication Kit](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/passkey/) 接入 WebAuthn。设置页分别检查设备上的平台认证器和浏览器的网页通行密钥授权。两者均可用时可选择「鸿蒙系统通行密钥」，创建和登录都由系统验证，不依赖 Google 登录和同步。系统成功返回且浏览器校验通过后，页面底部会显示「通行密钥已保存到鸿蒙系统」。取消时不会转向其他密码管理工具。

华为要求为手机包名 `com.example.ohos.chromium.phone` 申请 [ohos.permission.ACCESS_FIDO2_ONLINEAUTH](https://developer.huawei.com/consumer/cn/doc/doccenter-capabilities/restricted-permissions/)。本地安装也需要授权。默认构建保留 `phone/module.json5` 的声明。首次生成工程后，在 DevEco Studio 中打开 `phone/build/project`，同步工程，确认 `chromium/src/main/module.json5` 的 `requestPermissions` 包含该权限。

请在 DevEco Studio 的 Signing Configs 中核对 Profile 授权列表。若安装报 `9568289` 并点名上述权限，请检查开发者中心的授权状态并更新调试 Profile。覆盖安装还需保持签名身份与已安装版本兼容。脚本默认保留 IDE 的签名配置，仅在显式指定 `--build-profile` 时替换它。保留旧脚本的 `--native-passkeys` 参数时，产物输出到 `phone/outputs/native-passkeys/`。

没有该权限的签名可以单独构建兼容包。它使用 `phone/build/compat-project` 和 `phone/outputs/compat/`，不会修改主工程的权限声明或签名配置。

```sh
python3 phone/build.py --reuse-phone-engine --without-native-passkeys --build-profile /path/to/build-profile.json5
```

最终权限以系统检查结果为准。普通模式下，使用 HTTPS 的网站可调用鸿蒙系统注册或验证通行密钥。在支持多种方式的网站上，选择「每次询问」后，创建时可选择「鸿蒙系统通行密钥」「Google 密码管理工具」或「其他设备或安全密钥」。仅接受外接安全密钥的请求不会显示鸿蒙系统选项。条件式登录需要用户在建议栏点选「鸿蒙系统通行密钥」才会拉起系统验证。无痕页由 ArkWeb 处理。

验证系统流程时请使用证书有效的 HTTPS 站点。部分鸿蒙设备允许在 `localhost` 上创建通行密钥，登录时却拒绝该域名。为避免保存无法使用的凭据，回环地址的创建和登录均使用 Chromium 自带的流程。
