# 构建 Chromium 手机版

[返回手机版首页](../README.md) · [内核构建指南](https://github.com/nimmi114514/chromium-ohos#快速构建指南) · [账号与密码](accounts.md)

已有签名包可直接查看[安装命令](#安装到设备)。自行编译时，以下命令均在 WSL2 中从 **HAP 仓库根目录**执行。

## 准备环境

- Windows 端安装 DevEco Studio 26、API 26 SDK 和 [Online Authentication Kit](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/passkey/)。WSL2 中需要 Python 3.11+、Git、GNU patch 和 OverlayFS。
- 按[内核构建指南](https://github.com/nimmi114514/chromium-ohos#快速构建指南)完成第 1 至 4 步，生成 `chromium158-ohos/src/out/OHOS`。手机构建复用这些编译产物，无需先打包或签名桌面版。
- 保留 HAP 仓库的 Git 历史。[构建脚本](../build.py)会从固定提交提取共用源码，下载的源码 ZIP 不包含所需历史。

默认目录布局如下。若目录不同，可给 `phone/build.py` 传入 `--port` 指定内核仓库，或用 `--studio` 指定 DevEco Studio 的 WSL 路径。

```text
chromium/
├── chromium158-ohos/       # 内核源码、补丁和工具链
└── chromium-2in1-hap/      # 在此目录执行命令
    └── phone/
```

## 首次构建

根据手机版签名 Profile 的授权选择一种构建方式。两种构建使用相同的包名，分别生成工程和安装包。

从 1.1.4 起，默认包和兼容包均包含[多进程模式](../README.md#多进程模式)，无需额外参数。手机默认关闭，平板优先使用系统原生子进程。内核仓库需包含 `phone/fork/`，从旧版单进程内核升级时请先完整构建一次。

| 构建方式 | 鸿蒙网页通行密钥 | DevEco 工程 | 产物目录 |
| --- | --- | --- | --- |
| 默认 | 声明系统 FIDO2 权限 | `phone/build/project/` | `phone/outputs/` |
| 兼容 | 移除系统 FIDO2 权限声明 | `phone/build/compat-project/` | `phone/outputs/compat/` |

**默认包**

```bash
python3 phone/build.py
```

**兼容包**

```bash
python3 phone/build.py --without-native-passkeys
```

不传 `--build-profile` 时，脚本只导出 `Chromium_phone_unsigned.hap`，并移除同一产物目录下旧的 `Chromium_phone_signed.hap`。本地签名配置会保留。

HAP 仓库在 `dev` 分支时，[多进程实验](../experiments/phone_fork/README.md)的 `--experimental-phone-fork`、`--phone-fork-probe` 和[系统探针](../experiments/child_process/README.md)的 `--child-process-probe` 会给生成工程的 `versionName` 加上 `_dev`，例如 `1.1.5_dev`。包名和 `versionCode` 仍取自 `phone/app.json5`。同分支的默认包和兼容包保留原版本名。实验包与正式包共用应用数据，来回覆盖时沿用同一套手机签名。

## 签名与安装

用 DevEco Studio 打开上表中对应的工程，在 **Project Structure → Signing Configs** 为 `com.example.ohos.chromium.phone` 配置签名并应用。桌面版的 Profile 对应不同包名。请勿提交证书、私钥或签名密码。

| 检查项 | 适用范围 |
| --- | --- |
| `ohos.permission.ACCESS_FIDO2_ONLINEAUTH` | 默认包需要 Profile 授予此[受限权限](https://developer.huawei.com/consumer/cn/doc/doccenter-capabilities/restricted-permissions/)。安装报错 `9568289` 且点名该权限时，更新 Profile 或改用兼容包。 |
| `ohos.permission.READ_PASTEBOARD` | 两种包都需要此[受限权限](https://developer.huawei.com/consumer/cn/doc/doccenter-capabilities/restricted-permissions/)。添加权限后请在手机工程中更新并应用签名 Profile。用户在地址栏点按剪贴板建议或允许网站读取时，应用才会请求系统授权。 |
| `ohos.permission.kernel.ALLOW_WRITABLE_CODE_MEMORY` | 两种包都声明该权限，请核对 Profile 授权。安装后若系统安全模式或内存权限检查不允许 JIT，浏览器会自动使用 JITless。 |

完成首次构建后，复用手机内核并显式传入刚配置的工程文件，即可同时导出签名包和未签名包。

**默认包**

```bash
python3 phone/build.py --reuse-phone-engine \
  --build-profile phone/build/project/build-profile.json5
```

**兼容包**

```bash
python3 phone/build.py --reuse-phone-engine --without-native-passkeys \
  --build-profile phone/build/compat-project/build-profile.json5
```

旧脚本中的 `--native-passkeys` 仍可使用，产物会写入 `phone/outputs/native-passkeys/`。默认包已包含该权限声明，无需额外指定此参数。

### 安装到设备

连接已启用 USB 调试的设备。以下使用 Windows SDK 的 `hdc.exe`，并假定它已加入 PATH。若使用兼容包，将第一行路径改为 `phone/outputs/compat/Chromium_phone_signed.hap`。

```bash
hap=phone/outputs/Chromium_phone_signed.hap
hdc.exe install -r "$(wslpath -w "$PWD/$hap")"
hdc.exe shell aa start -a EntryAbility -b com.example.ohos.chromium.phone
```

## 增量开发

修改 [ArkUI 源码](../ets/)、资源或 [HAP 补丁](../native/phone-hap.patch)后，可重复上面的签名构建命令。请直接修改仓库中的源文件，下次构建会覆盖 DevEco 工程中的源码副本。

修改 [手机内核补丁](../native/phone-ui.patch)、原生头文件或内核仓库的 `phone/phone-media.patch`、`phone/fork/` 原生实现后，去掉 `--reuse-phone-engine` 重新编译。[内核脚本](../build-engine.sh)在临时 OverlayFS 中依次应用手机界面、媒体和多进程补丁，结果写入 `phone/build/runtime/`，不会覆盖桌面内核。

`--experimental-phone-fork` 单独生成参数对照包，使用 `phone/build/fork-runtime/`。两种诊断探针共用不含多进程启动器的 `phone/build/probe-runtime/`。各自首次构建均需去掉 `--reuse-phone-engine`。

复用预编译产物时，`libadapter.so`、`libchrome_main_web.so` 和 `resources.pak` 必须来自同一版手机构建。打包仍会从内核工作区读取其余资源和校验脚本。

## 运行测试

以下检查无需连接设备。JavaScript 测试使用 Node.js 的 `stripTypeScriptTypes`，建议使用 Node.js 24。

```bash
node --test phone/tests/*.mjs
python3 -B -m unittest discover -s phone/tests -p 'test*.py'
c++ -std=c++17 -fsyntax-only phone/tests/passkey_policy.cc
```

两端共用内核仓库的网络通知过滤逻辑。将 `K` 设为已准备好源码的内核仓库根目录。网络通知测试使用鸿蒙 SDK 的结构体，覆盖相同属性重复上报、网络切换、路由与 DNS 变化和无效数据。把 `STUDIO` 设为 DevEco Studio 的 WSL 路径。只引入网络头文件，避免与主机的标准库冲突。

```bash
(
  set -eu
  scratch=$(mktemp -d)
  trap 'rm -rf "$scratch"' EXIT
  mkdir -p "$scratch/network/netmanager"
  cp "$STUDIO/sdk/default/openharmony/native/sysroot/usr/include/network/netmanager/net_connection_type.h" "$scratch/network/netmanager/"
  c++ -std=c++20 -I"$scratch" -I"$K/src" "$K/tests/network_change_ohos.cc" -o "$scratch/network_change"
  "$scratch/network_change"
)
```

要复测启动时的 Cookie 查询，可在用于测试的临时源码树中依次应用 `phone-ui.patch`、`phone-media.patch` 和 `phone/tests/startup_cookies.patch`。最后一份只添加测试，不参与 HAP 发布构建。`net_unittests` 覆盖按域读取、公共后缀回退、分区、过期清理、恢复时的数据库读取顺序和关闭后重新打开数据库时的持久化结果。`extensions_unittests` 验证查询分流、连接中断和扩展的网站访问权限。下面以已编译上述两个测试目标的主机目录 `out/Default` 为例。

```bash
out/Default/net_unittests --gtest_filter='RegistryControlledDomainTest.StrictSubdomainRegistryRules:DeferredCookieTaskTest.DomainRead*:SQLitePersistentCookieStoreTest.StartupHintPreservesSameSiteOrder:SQLitePersistentCookieStoreTest.UnmatchedStartupHintKeepsLoadOrder:SQLitePersistentCookieStoreTest.StartupDomainReadSurvivesReopen'
out/Default/extensions_unittests --gtest_filter='CookiesHelperUnittest.OnlyNonEmptyDomainUsesCandidates:CookiesHelperUnittest.DisconnectedDomainRequestRepliesOnce:ExtensionCookiesTest.DomainCandidatesRequireMatchAndHostPermission'
```

安装了主机版 Protobuf 开发库并能通过 `pkg-config` 找到 `protobuf-lite` 时，还可以用合成卡片验证 Discover 展示字段与文章链接的匹配、缺图回退及损坏数据处理。

```bash
c++ -std=c++20 phone/tests/discover.cc $(pkg-config --cflags --libs protobuf-lite) -o /tmp/phone-discover-test
/tmp/phone-discover-test
```
