# Terminus 控制台

原创 iOS 系统工具箱，只基于 Terminus（内核读写 + Duo RemoteCall）与 worse_query，不使用 Lara 的代码或资源。

交付文件：`TerminusConsole-1.0-unsigned.ipa`、`TerminusConsole-1.0-source.zip`、本 README、`NOTICE_Console.md`、`TEST_RESULTS_Console.md`、`SIGNING_Console.md`、`sign_console.sh`、`TerminusConsole.entitlements` 与截图。

## 功能

### 界面
- 原生 SwiftUI `TabView`，iOS 26+ 使用系统 Liquid Glass 底部标签栏。
- 页面背景跟随系统：深色纯黑、浅色纯白；系统分组列表，无自定义渐变或极光配色。
- 系统字体、系统语义色与原生控件（开关、Picker、Form/List、NavigationStack）。

### 内核
- Terminus 内核初始化（KASLR、基址、能力）。
- 只读内存查看。
- 实时 CPU、内存、电池、热状态与负载。
- 初始化日志。

### 桌面套装（RemoteCall module 8）
一次 RemoteCall 可组合以下效果：
- **隐藏图标标签**：`SBIconView -setLabelHidden:` 加图标列表布局 `showsLabels`；参考 NoLabelsX、iiKit 的做法。
- **透明 Dock**：`SBDockView -setBackgroundAlpha:` 并隐藏 `backgroundView`；参考 TruthfulDock、iiKit。
- **隐藏页面圆点**：`SBFolderView -setPageControlHidden:` / `pageControl` 隐藏；参考 iiKit、Kage112。
- **隐藏状态栏**：隐藏 `SBStatusBarWindow`。

### 降雪（独立「降雪」页面，功能对齐 SnowHelper）
参考 [SnowHelper](https://github.com/jiuyi155/SnowHelper)（GPLv3）实现的功能集合，并用本工程的独立代码与自绘素材实现：
- **三个区域**：主屏、锁屏、Dock 栏，各自挂载 `CAEmitterLayer`；进入其它 App 自动不可见，不拦截触摸。
- **颜色**：纯白、冰蓝、樱粉、流金、深色（5 张自绘贴图及其柔化版）。
- **参数**：密度（每秒生成数 1–80）、速度（5–100，映射为 `-30 × 速度/50` 的初速度并配合向下加速度）、风力（-80–80，横向加速度）。粒子初始方向采用 SnowHelper 的负速度写法，雪花居中下落，不会整体飘向一侧。
- **层次**：雪在图标前方或后方。
- **停止与热更新**：再次应用会先按图层名移除旧雪层，再按新参数重建；「停止降雪」移除全部雪层。
- **参数保存**：密度、速度、风力、颜色、范围与层次保存在 UserDefaults，下次打开保留。
- 通过远程调用把 `CAEmitterLayer`/`CAEmitterCell` 挂到 SpringBoard 主屏窗口图层、锁屏窗口图层和 Dock 图层；几何结构体属性用 KVC + `NSValue` 写入，`CGFloat` 属性按 double、float 属性按 float 注入，避免寄存器类型错配导致 `scale` 为 0。
- SpringBoard 目标 PID 不再固定：每次 RemoteCall 开始时扫描内核 PID 哈希表解析当前 SpringBoard PID（用户态 `sysctl` 在沙盒内被拒绝）；SpringBoard 重启/换 PID 后仍可部署。
- 操作耗时约 30–60 秒；每次应用/停止会执行一次 RemoteCall，连续多次可能使 ANE/SpringBoard 卡住。

### Terminus 自带桌面效果
- 悬浮图标、快捷球、动态日期（module 0/1/2）。

### worse_query
- 浏览 App Group 与 Data/System，支持文本/图片/十六进制预览、编辑、删除和清空 `Library/Caches`。
- MobileGestalt `CacheExtra` 查看、预设切换、任意键值、备份和恢复。
- 本机 iPhone14,2 / iOS 27.0.1 (24A446) 实测：App Group 与 Data/System 可用；Application、SystemGroup、PluginKit、InternalDaemon 返回 `-6`；SystemGroup 内的 MobileGestalt plist 文件仍可读写。
- 未成功读取 MobileGestalt 时禁止修改/写入，避免误覆盖。

### 后台保活
- `silence.wav`（44.1 kHz 单声道静音）+ `UIBackgroundModes = audio`。
- 可在「控制台」或「设置」中开关；默认关闭。
- 会增加耗电，并占用音频会话（可能显示媒体控制）。
- 启动参数 `--console-keepalive` 可强制开启并输出 `[ConsoleKeepAlive]` 日志，便于无触摸测试。

## 限制与边界

- 桌面套装与 Terminus 自带效果仍按「每个启动周期一次」限制（界面与状态均按此提示）；重启后才能再次部署。部署时请保持 App 在前台，耗时可能约一分钟；成功会自动退出到桌面。
- 降雪页面可重复应用/停止（同一启动周期内多次 RemoteCall 实测可成功，但连续调用有 ANE 卡死风险）。若 SpringBoard 无响应，请强制重启后再试。
- 桌面效果是对当前 SpringBoard 的一次性修改，不是常驻越狱插件；重启后消失。
- 内核读写只提供只读查看，不提供内核写入 UI。
- 不包含全盘 root、应用解密/JIT、系统字体/Liquid Glass 全局替换、launchd 持久化。
- 隐藏标签作用于当前可枚举到的图标列表/图标视图；文件夹内或未枚举到的视图可能仍显示标签。
- 隐藏状态栏通过隐藏 `SBStatusBarWindow` 实现。
- 降雪已在本机确认：雪层挂载到主屏、锁屏、Dock 三个图层，调整数值后真机可见雪花；旧的调试标记（`--flags` 的 `64` 位）会显示一个大雪花，正常从 App「降雪」页面应用时不带该位。停止/热更新与动态 PID 的最终回归见 `TEST_RESULTS_Console.md`。
- 后台保活在模拟器无音频设备时无法启动，真机驻留效果需最终确认。
- 本工程是全新的桌面效果与界面实现；旧的 Lara 工具箱已弃用，不包含在交付中。

## 构建

要求：macOS 26 / Xcode 26.2+、iOS 26.2 SDK。应用只支持 arm64e，目标设备为 iPhone14,2。

```bash
cd console
xcodebuild -project Demo.xcodeproj -scheme Demo -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/console_rel \
  CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY='' \
  CODE_SIGNING_REQUIRED=NO CODE_SIGN_ENTITLEMENTS='' build
```

产物为 `TerminusConsole.app`。工程文件沿用 Terminus Demo 的 `Demo.xcodeproj` 与 scheme `Demo`；最终产品名为 `TerminusConsole`，Bundle ID 为 `com.cheng.terminus.console`，显示名为「Terminus 控制台」。

## 签名（必须带 App Group）

worse_query 需要 App Group：

- Bundle ID：`com.cheng.terminus.console`
- App Group：`group.com.cheng.terminus.console`
- Entitlements：`console/app/console.entitlements`

步骤：
1. 在开发者账号中为明确 App ID `com.cheng.terminus.console` 开启 App Groups，并创建/登记 `group.com.cheng.terminus.console`。
2. 生成包含该 App Group 和测试设备 UDID 的 Provisioning Profile。
3. 把描述文件嵌入 `TerminusConsole.app/embedded.mobileprovision`，用对应证书签名并附带 entitlements。可参考 `console/sign_console.sh`：

```bash
./sign_console.sh TerminusConsole.app /path/to/profile.mobileprovision \
  "Apple Development: 你的名字 (TEAMID)"
```

签名后检查：

```bash
codesign -d --entitlements :- TerminusConsole.app
```

输出中必须包含 `com.apple.security.application-groups` 与 `group.com.cheng.terminus.console`。

说明：Xcode 构建使用 `console/app/console.entitlements`；`sign_console.sh` 默认从描述文件中提取完整 Entitlements（其中必须含 App Group），效果接近 Xcode 自动签名。详细步骤见 `SIGNING_Console.md`。

免费个人团队同样可以配置 App Group（本项目在 iPhone14,2 上验证过），但签名工具需要支持写入 entitlements；如果工具不支持，请在 Xcode 中自动签名。

## 真机自动测试入口

安装后可用 `devicectl` 传入参数：

```bash
xcrun devicectl device process launch --console --terminate-existing \
  --device "iPhone" com.cheng.terminus.console --console-test state
```

`--console-test` 支持：

- `group`：App Group 检测
- `wq`：worse_query 根目录与 MobileGestalt 读取
- `mg` / `mgwrite`：MobileGestalt 读取与写入往返
- `fileops`：worse_query 文件写/读/删
- `kernel`：Terminus 内核初始化
- `remote --module N --option N [--after-kernel 1]`：Terminus 自带 RemoteCall 模块
- `suite --flags N --density 0/1/2 [--snow "密度,速度,风力,颜色"]`：module 8 桌面套装。flags：`1` 隐藏标签、`2` 隐藏页点、`4` 透明 Dock、`8` 隐藏状态栏、`16` 降雪、`32` 深色雪花、`64` 调试标记、`128` 雪在图标后方、`256` Dock 降雪、`512` 停止降雪、`1024` 锁屏降雪。`--snow` 的四个整数分别对应密度、速度、风力、颜色（0 白 / 1 冰蓝 / 2 樱粉 / 3 流金 / 4 深色）；不传时按 `--density`（轻/中/重）与 `32` 位决定。例如 `--flags 1296 --snow "10,50,0,4"` 表示深色雪 + 主屏/Dock/锁屏。
- `state`：启动周期与 RemoteCall 使用状态
- `shot --name NAME [--console-tab N ...]`：App 内截图到 App Group 容器

UI 调试参数：`--console-tab 0..3`、`--console-open-suite`、`--console-open-snow`、`--console-open-mg`、`--console-open-root PATH`、`--console-settings`、`--console-kernel-start`、`--console-keepalive`。

## 目录

- `console/`：App 工程与源码
- `console/sign_console.sh`：签名脚本
- `console/tools/gen_snow.py`、`gen_silence.py`：雪花贴图与静音文件生成脚本（Pillow / 标准库）
- `sources/`、`third_party/`、`resources/`：Terminus 引擎与固件模板
- `device_profiles/`：已验证的 iPhone14,2 / 24A446 档案参考
- `README_Console.md`、`NOTICE_Console.md`、`TEST_RESULTS_Console.md`、`SIGNING_Console.md`

## 许可

Terminus 与 worse_query 均为 GPLv3。本 App 及其对应源码按 GPLv3 发布，完整许可文本见 App 包内 `LICENSE_Terminus.txt` 与 `LICENSE_worse_query.txt`。Terminus 内嵌的 MIT 组件与旧越狱插件参考见 `NOTICE_Console.md`（App 包内也包含该文件）。
