# 发布操作

发布新版本依次完成准备、提交、发布和验收。版本变化写入 `docs/release/notes/vX.Y.Z.md`，实际测试结果记录在提交、PR 或发布反馈中。

## 每次先读

| 文件 | 核对内容 |
| --- | --- |
| [pubspec.yaml](../../pubspec.yaml)、[ShareExtension 配置](../../ios/ShareExtension/ShareExtension.xcconfig) | pubspec 是版本与构建号的唯一来源；iOS Runner 与 ShareExtension 均继承 Flutter 生成变量 |
| `docs/release/notes/vX.Y.Z.md`、上个 tag 到 develop 的 Git diff | 实际变更、升级提醒、已知限制 |
| [开发说明](../development.md) | 固定工具链和本地验证命令 |
| [CI](../ci.md)、Android / Windows / iOS 工作流 | 签名配置、触发规则和上传方式 |
| [依赖与分发边界](dependencies.md) | 依赖变化时更新许可清单；分发范围变化时核对许可与隐私 |
| [发布脚本](../../tool/publish_release.dart) | prepare / publish 检查与行为 |

## 1. 准备

正式版本在干净的 develop 上使用项目 Dart SDK：

```sh
dart tool/publish_release.dart prepare patch
dart tool/publish_release.dart prepare patch --apply
```

支持 patch / minor / major，内部构建号递增，只修改 `pubspec.yaml`。ShareExtension 的 Debug / Release / Profile 共用 xcconfig，从 `Flutter/Generated.xcconfig` 继承版本；prepare 与发布预检会拒绝缺失配置或 target 版本覆盖。已 prepare 的版本不要重复执行，先检查 diff；提交后再次 prepare 会继续递增。

同一基础版本从 beta 转为首次正式发布时使用 `prepare stable`，保持 `X.Y.Z` 并递增构建号；目标正式标签必须尚未发布。发布检查要求构建号高于已公开的所有正式 / beta 包。

按输出版本编写 `docs/release/notes/vX.Y.Z.md`，执行与改动相关的本地测试及必要分析、构建，记录实际结果和未测项。prepare 不提交、不推送、不打标签。

### 同版本 beta

日常测试版本使用 `prepare beta`，保留当前 `X.Y.Z`，仅递增 pubspec 中的内部构建号：

```sh
dart tool/publish_release.dart prepare beta
dart tool/publish_release.dart prepare beta --apply
```

脚本读取当前版本的本地及 origin 标签，选择下一个 beta 序号。每个版本从 `beta.1` 开始，beta 序号与内部构建号独立，例如：

| 标签 | 包版本与内部构建号 |
| --- | --- |
| `v1.2.1-beta.1` | `1.2.1+11` |
| `v1.2.1-beta.2` | `1.2.1+12` |

切换到新的 `X.Y.Z` 后，beta 序号从 1 开始，内部构建号继续递增。预览会显示建议标签；审阅、提交并推送 develop，通过质量检查后，使用输出标签发布：

```sh
dart tool/publish_release.dart v1.2.1-beta.1
dart tool/publish_release.dart v1.2.1-beta.1 --publish
```

beta 附注标签直接指向已同步的 develop 提交。Android APK、Windows Setup / ZIP、macOS DMG 与 iOS AltStore 兼容 IPA 进入 GitHub 预发布，Latest 指向正式发布。可在 `docs/release/notes/<beta-tag>.md` 提供说明，缺失时由 GitHub 自动生成。

## 2. 提交和发布

审阅并提交必要文件、推送 develop，再将 `vX.Y.Z` 替换为已准备版本：

```sh
dart tool/publish_release.dart vX.Y.Z
dart tool/publish_release.dart vX.Y.Z --publish
```

第一条只预览；第二条用于已获授权的正式发布。要求工作区干净、develop 与 origin/develop 一致、标签不存在、标签版本与 pubspec 一致，且 ShareExtension 版本继承结构完整。脚本优先快进 master，核对合并后的 pubspec、iOS 工程及扩展 xcconfig 与已验证的 develop 一致，再创建附注标签并原子推送 master / tag，成功后回到 develop。

master 仅是发布中间分支。tag 同时触发 Android 签名 APK、Windows x64 Setup / ZIP、macOS 通用 DMG与 iOS AltStore 兼容 IPA；四项均构建并校验成功后统一发布到 GitHub Release，不等待日常 CI，也不重复 UT / analyze。CI 绿色不能替代本地测试记录。

GitHub Release 优先读取 `docs/release/notes/<tag>.md`，缺失时自动生成。新 Release 先建立草稿，资产完整上传后公开；重跑核对已有附件的大小与摘要，只补齐缺失附件，内容变化需分配新的构建号和标签。手动编辑过的正文需在 GitHub 单独更新。

## 应用内更新

移动端通过「更多 → 关于与更新」、桌面端通过工作区导航进入更新页。自动检查可关闭，手动检查随时可用；下载由用户显式启动，取消和失败允许重试。检查、取消与资源所有权见[应用更新合同](../contracts.md#应用更新)。首个带更新能力的版本仍需通过现有安装方式获取。

Stable 只选择正式 Release，Beta 同时允许测试版与正式版。候选须匹配应用 ID、平台和架构，基础版本不低于当前版本且内部构建号严格递增；从 Beta 切回 Stable 不降级，等待符合条件的正式包。发布构建嵌入 tag、channel、version、build、commit 和更新公钥，核对实际安装身份后才启用正式更新源；单独执行 Release 编译不保证具备这些条件，开发构建不访问正式更新源。

客户端从本仓库 GitHub Releases 有界读取发布列表，不能仅使用 latest 接口发现 Beta。先验签清单原始字节，再接受平台资产；SHA-256 校验下载完整性，不替代清单签名或 Android 安装签名。扫描未穷尽且没有可靠候选时报告检查不完整，不误报最新版。下载绑定官方仓库的指定 Release / asset，限制重定向与资源大小。更新说明使用受限原生 Markdown 预览，不执行 HTML、加载图片或响应文内链接；完整说明通过独立发布页入口打开。

Android 使用系统 `PackageInstaller` 确认覆盖安装；Android 8+ 需授权当前来源安装应用，授权后重新发起安装。iOS 直接分发版通过 AltStore Classic 订阅源检查、签名并安装新版，不在应用内下载或覆盖安装 IPA。TestFlight 版通过 TestFlight 更新。Windows 流程见下方 [Windows 安装与更新](#windows-安装与更新)。

设备验证入口包括 [Android 安装 runner](../../android/app/src/androidTest/kotlin/dev/shiori/reader/UpdateInstallSmokeRunner.kt) 和[进程恢复脚本](../../tool/test_android_update_recovery.py)。runner 需显式指定 mode；恢复脚本的 `--require-retained` 要求 session 真正跨进程保留。同进程清理不代替进程死亡验证，本地安装测试不代替真实发布源升级或用户数据保留验证。

## 更新清单签名配置

Android / Windows / macOS 和 iOS 直接分发版的 tag 构建将发布身份与更新公钥写入 `assets/release/build-info.json`。唯一公开更新文件为 `shiori-update.json`：`schemaVersion: 2` 的 Envelope 包含 Base64 编码的原始 Manifest 和签名。签名协议为 RSA-3072 / PKCS#1 v1.5 / SHA-256，指数 65537；必须先对原始字节验签，再解析发布身份、目标变体、大小和 SHA-256。Windows 使用系统 CNG，macOS 使用系统 Security。

统一清单包含 Android APK 的证书身份、Windows 便携 ZIP 的逐文件清单、Windows Setup EXE 和 macOS DMG；原生安装器再次验证同一原始清单与实际包。内部 `receipts/` 只用于跨构建 Job 核对身份和产物字节，不上传 Release。公开附件仅有 APK、Windows Setup EXE、Windows ZIP、macOS DMG、AltStore 兼容 IPA 和 `shiori-update.json`，不再附带独立签名、校验 TXT 或平台元数据。

新协议从 v1.4.1 起使用；v1.4.0 用户需手动安装一次。客户端跳过退役协议的旧 Release；未来版本缺失新清单或必要资产时报告检查不完整。发布历史以验签后的新清单检查构建号，仅发布工具允许读取截至构建号 20 的旧 `release-info.json`，客户端不实现旧协议双读。

在安全的本地目录通过 OpenSSL 生成一次独立更新密钥：

```sh
python tool/update_manifest.py keygen --private-key /secure/update-private.pem --public-key /secure/update-public.json
```

GitHub Actions 需要以下仓库配置：

| 配置 | 内容 |
| --- | --- |
| Variable `UPDATE_PUBLIC_KEY_JSON` | 生成的 public JSON 原文，包含算法、模数、指数及 keyId |
| Secret `UPDATE_SIGNING_KEY_PEM_B64` | private PEM 完整字节的 Base64 |

公钥供构建与签名 job 读取，私钥仅供发布 job 签名。配置缺失或密钥不匹配时终止发布。私钥单独备份，公钥变更需要安排受旧公钥信任的过渡版本。开发构建使用仓库中标为 development 的身份文件；本地生成正式身份后，应恢复该文件再提交代码。

清单生成与发布规则测试使用隔离目录和测试密钥；Windows 原生验签互通测试入口为 `tool/test_update_signature.ps1`。

## 3. 验收

- Android：核对 APK、统一签名清单、版本与安装证书，验证覆盖安装保留数据。
- Windows：核对 Setup / ZIP 与统一签名清单；分别验证首次运行、升级与数据保留，安装版额外核对快捷方式、卸载注册和增删程序文件后的卸载。
- macOS：核对 DMG 与统一签名清单，检查只读挂载、Bundle 复制、卸载映像和中断恢复；分别验证 Apple Silicon / Intel 的首次安装、退出和更新后数据保留。构建与 ad-hoc 签名校验不代替目标系统运行验收。
- iOS AltStore 兼容 IPA：核对 Payload、arm64 真机平台、主应用 / 扩展版本及摘要，确认是 ad-hoc 签名且不包含开发者证书或描述文件；使用 AltStore 验证重签、安装和扩展分享，结构检查不代表设备可用。
- iOS 签名构建：核对现有独立流程的上传、处理和分发，再验证设备安装。构建成功不代表已可安装。
- 在发布操作反馈中说明实际结果和未测项。脚本成功仅表示 Git 推送成功。

失败先核对远端 refs 与工作流。冲突时不打标签；网络失败可能已被远端接收，不直接重建或覆盖标签。不要通过卸载或换签名解决升级问题。

## Windows 安装与更新

推荐下载 `shiori-reader-<tag>-windows-x64-setup.exe`，以当前用户权限安装，默认目录为 `%LOCALAPPDATA%\Programs\Shiori`，无需管理员权限。安装器使用固定版本 Inno Setup，提供开始菜单快捷方式、可选桌面图标和系统卸载入口；重复安装在原位置升级。安装与卸载仅管理程序文件，不删除单独存放的书库、进度、书签或偏好。未提供 Authenticode 签名，仍可能出现 SmartScreen 提示。

便携版 `shiori-reader-<tag>-windows-x64.zip` 应完整解压到独立可写目录后运行 `shiori.exe`，不创建卸载注册或快捷方式。两种包均包含 Flutter / 插件 DLL、资源、VC++ 运行库与许可；WebView2 Runtime 由系统提供，不随安装器联网安装。

安装版通过本地安装标记与当前用户卸载注册共同识别，自动更新下载签名清单指定的 Setup EXE；原生辅助程序重新验签、核对包摘要，等待正常退出后运行安装器，由 Inno 同步维护卸载文件清单、快捷方式和注册信息。便携版继续通过已签名 ZIP 的受控文件清单执行事务替换、备份和恢复，不转换为安装版。两种模式可在不同目录并存。

自动更新需要本地磁盘上的可写安装目录且没有其他运行实例，暂存位于 `<安装目录>.update`。安装器中断时保留更新包和恢复状态；若无法确认程序文件完整，需重跑已验证的 Setup 或手动安装完整新版。便携版无法恢复时重新解压完整 ZIP。更新程序不接管用户数据库、书籍或缓存。

## macOS DMG 与更新

最低 macOS 12.0，单个通用包包含 arm64 / x86_64。GitHub Release 提供 `shiori-reader-<tag>-macos-universal.dmg`，将完整 Shiori.app 拖入「应用程序」或其他当前用户可写目录后运行；不能在 DMG 中原位更新。构建与分发均不使用 Apple Developer ID、Apple 签名证书、公证或 App Store；打包脚本对嵌套代码及应用整体做 ad-hoc 签名，DMG 不签名。下载后仍可能受 Gatekeeper 限制，用户需自行决定是否通过系统「隐私与安全性」允许打开，不要求关闭系统安全保护。

首次安装和自动更新使用同一个 `shiori-reader-<tag>-macos-universal.dmg`，不发布 macOS ZIP。`tool/release_macos.py package` 验证通用架构、代码封装和包内身份后生成 DMG，并只读挂载复验实际产物。辅助程序再次核对统一清单与 DMG 摘要，通过系统 `hdiutil` 只读挂载，检查 Bundle、符号链接、大小和代码签名后复制到同卷暂存区，卸载映像，再执行原子替换。正常失败及中断后的恢复均清理本更新工作区的挂载点。不可从挂载映像直接运行更新后的应用。

安装交接与恢复边界见[更新合同](../contracts.md#应用更新)。只读目录、其他实例或系统隔离导致更新不可用时，关闭应用后手动替换完整应用；用户数据保存在应用支持目录，不在 `.app` 中。

## iOS AltStore 兼容 IPA

GitHub Release 提供一份 `shiori-reader-<tag>-ios-arm64-altstore.ipa`，适用于 iOS / iPadOS 15.0+ 真机。主应用和 ShareExtension 带有 App Group 权限声明的 ad-hoc 签名，不含开发者证书或描述文件，不能直接安装。安装和升级均使用 AltStore Classic 重新签名；历史版本的未签名 IPA 保持原样。

主应用成功安装后，即使 App Group 不可用，也能通过应用内选择 EPUB / TXT 或系统直接打开文件导入。系统分享要求主应用与扩展获得同一个 App Group 的授权。Shiori 可识别 AltStore 重签后的组名。如果共享权限不可用，扩展会提示改用应用内导入。收件箱切换与未处理文件保留见[导入规则](../local-import.md#ios)。

GitHub 附件摘要用于核对原始 IPA；重新签名会改变文件摘要。更改 Bundle ID、卸载应用或更换签名方式可能影响原有容器及数据，操作前先保全，不以卸载作为升级步骤。

AltStore 兼容 IPA 与其他三端产物在同一草稿验证并上传后统一公开，任何必需构建或校验失败都会阻止该次 GitHub Release；现有独立签名上传流程不受此依赖影响。IPA 不进入 Android、Windows 或 macOS 更新清单，不提供应用内自签或覆盖安装。

GitHub Release 完整公开后，发布流程维护对应渠道的 AltStore Classic 订阅源。添加源与维护规则见 [AltStore 侧载](../altstore.md)。
