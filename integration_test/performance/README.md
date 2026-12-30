# Android Profile 探针

## 独立包（推荐）

在仓库根目录使用已按 [开发说明](../../docs/development.md) 配置好 FVM、依赖、Android SDK 和 JDK 的环境。需要 Python 3.9+、PATH 中的 adb 和一台已授权、解锁、竖屏的 ARM64 Android 手机。多设备时传 `--serial`，可用 `--adb` 指定路径。

```sh
python3 integration_test/performance/run_android.py --suite quick
python3 integration_test/performance/run_android.py --suite full
python3 integration_test/performance/run_android.py --suite fold
python3 integration_test/performance/compare.py --baseline before --candidate after
```

脚本在临时项目里构建仅限 Profile 的 Shiori Benchmark（`dev.shiori.reader.benchmark`），不使用发布密钥，不申请网络和安装权限，不注册外部打开入口。只在独立包内生成合成书、关闭自动更新。若发现已有同名包则拒绝运行。正常结束、场景失败和采样中断均默认卸载本次安装的探针；`--keep-installed` 只停止探针，保留数据供排查，重跑前须自行移除。USB 断连时需重新连接后确认清理结果。

- **quick**：使用生产分页组件。测首次及连续翻页、取消与图文、深跳与重复定位、进度面板、字号与横竖屏重排、快速试调、跨章后立即倒翻及预热就绪后倒翻。检查目标文字、位置、页界和进度写入。用 `--rounds 6` 可一次构建，在六个独立进程中复测同一版本。
- **fold**：单独测动态窗口。把生产阅读器按逻辑尺寸等比显示在手机内，在十万字单段和短段的约 93% 位置，测试 466×678 单页与 951×669 双页的直接切换、连续展开折回、拖宽及字号联动。另测图文五次往返，记录取图次数与显示过的图像句柄数。除全程耗时外，`settle` 从最后一次尺寸更新计至目标正文完成布局和绘制的帧末（ms），`discarded` 是被替换的中间版式累计测量块数。该模式测量真实设备上的应用重排，不模拟系统折叠事件或物理铰链。
- **full**：追加十万字单段、长段、短段、TXT 布局及富文本、三种完成页效果、真实 EPUB/TXT 入库续读及十轮图片解码。续读从 Dart main 计至书架就绪，书架就绪后等待 450 ms 或 5 s，再从抬手计至目标正文可见；同进程退回再开与翻页保存后重启单列。通过合成库的 SQLite 触发器检查中间写入。图片场景记录自然 GC 下的 RSS，不开启 VM service，不与旧版强制 GC 堆采样混比。

每轮在 `.tooling/reader-benchmark/runs/` 创建新目录，包含 `report.json` 和 `summary.md`。帧按引擎 buildStart 归入操作区间，`timingsUs` 依次为 vsync、UI、Raster（微秒）；UI 或 Raster 超出刷新周期即为超预算。RSS 采样间隔 100 ms；测量块数是操作结束时当前排版的累计值。报告含本机设备标识，仅供本地使用。

比较参数可传目录或报告文件。交错执行 A1、B1、A2、B2、A3、B3 后，传 `--baseline A1 A2 A3 --candidate B1 B2 B3`。先核对协议、样本、SDK、设备和显示条件，再比较页界、位置和保存结果。差值为候选减基线；ms 为耗时，rss 为 MiB，over 为百分点，chunks 为测量块数。少于三组交错对照、耗时差不到一帧或区间重叠时不判定退化。性能提示不影响退出码；正确性或报告错误返回 1，条件不兼容返回 2。

## 旧版入口（会覆盖安装正式包）

仅显式入口，不被生产 main 引用。使用 ProductionApp、SQLite 与图片持久层；正文滚动场景将开发用 ReaderViewport 接到 ReaderController，不代表生产分页或当前翻页性能。图片场景使用 ReaderScreen 内的分页视口。合成内容与平台无关；只有存储根目录通过 ProductionApp 的可选参数注入。

同一入口另有两个生产阅读组件分支，在 Profile 构建时选择一个 `--dart-define`：

- `SHIORI_PROFILE_PAGINATION=true`：卷曲、覆盖和滑动各采样章内翻页、会话首次跨章、图文翻页及字号重排，并检查重排后的语义位置。每组从首章开头开始，沿用正常预取和共享的内存缓存，首次跨章不等于冷缓存加载。
- `SHIORI_PROFILE_COMPLETION=true`：完成页的三种翻页效果，以及进入／返回时的取消和提交。

这两个分支使用离线内存 Fixture，章间导航挂载 `BookReaderScreen`，独立图文场景挂载 `ReaderContentView`。结果保存在同一专用目录的 `report.json`；分页分支包含显示刷新率、逻辑窗口尺寸、UI／Raster 分位数与峰值、超预算帧数及原始帧时间。运行错误也写入报告。下方 `run_android.py` 编排的是默认探针流程；这些分支通过 Flutter Profile 入口直接运行。

运行前连接已授权的 ARM64 Android 手机，并准备可恢复的生产 APK。沿用 `docs/development.md` 的 JDK / Flutter 镜像设置：

```sh
PUB_HOSTED_URL=https://pub.flutter-io.cn fvm flutter build apk --profile --target-platform android-arm64 --no-pub --target integration_test/performance/probe.dart
python3 integration_test/performance/run_android.py \
  --adb "$HOME/Library/Android/sdk/platform-tools/adb" \
  --serial DEVICE_SERIAL \
  --profile build/app/outputs/flutter-apk/app-profile.apk \
  --restore build/app/outputs/flutter-apk/app-release.apk \
  --output .tooling/evidence/test003
```

脚本覆盖安装 Profile 包；仅创建/删除应用 support 目录下专用 `test003` 目录，不卸载、不 clear-data、不更改手机刷新率或生产书架。finally 恢复指定 APK 并启动。不要把探针 APK 当生产包使用。

阶段：

1. 预置 500 本无封面的合成书架，关闭数据库。此阶段不计入冷启动。
2. 3 次 force-stop 后启动正式组合根，轮询真实 BookshelfView 的 shelfReady 与 500 项，在完成布局的帧末记录就绪时间。主机另记从启动命令到观测到就绪的保守上界（包含 adb 与轮询开销）。不等同系统重启后的存储冷缓存。
3. 真实正文 Scrollable 的 drag 接口，通过 AnimationController 在 10 秒内匀速移动 6000 logical px，共 3 次。记录 FrameTiming 原始时间、p95、懒构建计数、位置前进、真实成功进度写入次数与生命周期额外写入；不足 300 帧、正文未前进或没有进度写入会失败，避免静止页面误测。
4. 2000 块中的第 1500 块深恢复；十万字单段的 75% 横向/纵向位置映射与懒测量。
5. 20 张内容不同的合成 PNG（19 张 1200×1800、一张 1200×6000），10 个独立章节会话，每章逐图等待目标 SourceImage 下的 RawImage 解码。使用持久图片层和正式解码缓存；同一组图片重复阅读，各章 MediaRef 独立，文件按内容去重符合生产行为。每章卸载后请求 VM GC，记录 Dart heap、external、RSS、100ms 周期峰值、网络内存保留与 body 数量。未填满磁盘或访问真实 Source。

`--suite-only` 只复跑阅读部分，`--images-only` 只复跑图片部分，`--scroll-only` 只复跑正文滚动与深恢复。计时器、VM service 请求、合成数据和报告只存在探针中。Trace 为 VM `getVMTimeline` 的 Dart/GC 流；逐帧 UI/raster 数据另存 `report.json` 中的 `timingsUs`（vsync 时间、UI、raster，单位微秒）。Trace 缓冲区有界，不保证保存整个运行的全部历史；GC 与图片生成位于滚动计时窗口之外。

脚本保留 `cold.json`、`report.json`、`timeline.json`、`meminfo.txt`；超时也尽量复制部分报告并恢复应用。测量结果仅适用于当次设备与场景，不代表其他平台表现。
