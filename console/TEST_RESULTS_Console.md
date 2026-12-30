# 测试记录 — Terminus 控制台

## 环境

- 真机：iPhone 13 Pro（`iPhone14,2`），iOS 27.0.1（`24A446`）
- 开发机：x86_64，macOS 26.0，Xcode 26.2（iOS 26.2 SDK）
- 模拟器：iPhone 17 Pro，iOS 26.3.1
- 真机测试包 Bundle ID：`com.Cheng.Terminus.demo`（Team `U3Y2CW86VS`，含 App Group 与设备 UDID）

## 最终构建状态（2026-12-29）

- Release 未签名构建成功，产物：`TerminusConsole.app`
  - Bundle ID：`com.cheng.terminus.console`
  - 显示名：`Terminus 控制台`
  - 可执行文件：`TerminusConsole`（arm64e）
  - `UIBackgroundModes = audio`
  - 已打包雪花贴图（10 个：白/冰蓝/樱粉/流金/深色，各含柔化版）、`silence.wav`、两个 GPLv3 许可文件、README/NOTICE
- 带 App Group 的 Release 签名测试构建成功（仅用于真机测试）
  - 嵌入描述文件含 `group.com.cheng.terminus.console`
  - `codesign --verify --deep --strict` 通过
- 签名脚本 `sign_console.sh` 已用现有描述文件与证书实测通过（默认从描述文件提取完整 Entitlements）。

## 真机已验证

### 基础能力（同一 Terminus 引擎的最终签名 Release 测试包）

- **安装与启动**：`devicectl device install app` 成功，App 正常启动。
- **App Group**：`--console-test group` 通过（`ready=true`，`group.com.cheng.terminus.console`）。
- **启动周期状态**：重启后 `remoteUsed=false`，状态正确复位（`kern.bootsessionuuid` 被系统屏蔽，已改用 `kern.boottime` 作为启动周期键）。
- **worse_query**：App Groups 根目录可列出 169 项；Data/System 可列出 23 项；Application、SystemGroup、PluginKitPlugin、InternalDaemon 返回 `-6`；MobileGestalt 读取 11239 字节、`CacheExtra` 含 91 个键、写入往返一致；文件写/读/删通过。
- **内核**：`--console-test kernel` 成功（KASLR slide `0x2fe2c000` / base `0xfffffff036e38000`，重启后 slide `0x3e5d4000` / base `0xfffffff0455e0000`，约 4.5 秒）。
- **RemoteCall module 0（悬浮图标）**：`RUN END result=PASS path=duo-remotecall`。
- **新界面**：真机截图确认原生 Liquid Glass 底部标签栏、系统黑白背景、系统分组列表与设置页正常。
- **module 8 雪层挂载（最新构建）**：
  - `--console-test suite --flags 1392 --snow "10,50,0,4"` 日志：`RC DUO SUITE SNOW cells=1`、`RC DUO SUITE SNOW lock=yes`、`RC DUO SUITE SNOW attached=3 home=1 lock=1 dock=1`、`RC DUO PLUGIN PASS feature=8`、`RUN END result=PASS`。
  - 说明主屏、锁屏、Dock 三个图层的挂载调用均成功。
  - DVT 截图确认调试标记图层可见，即雪层所在的主屏窗口图层可见；但**粒子当时不可见**（原因见下）。
- **module 8 透明 Dock（安全链版本）**：
  - `--console-test suite --flags 4` 日志：`RC DUO SUITE TRANSPARENT-DOCK alpha=1 backgrounds=2`、`RUN END result=PASS`，SpringBoard 未重启。
  - 但该版本会沿父视图链隐藏两个 `backgroundView`，随后 DVT 截图显示 Dock 图标也消失；已改为只处理第一个支持 `setBackgroundAlpha:` 的 Dock 视图并只隐藏其背景视图，**该限制改动尚未在真机复测**。
- **同一启动周期重复 RemoteCall**：第二次部署成功（`RUN END result=PASS`）；第三次连续调用触发 `KRW TRANSPORT THROTTLE ... timeout` / `write64_max transport failure`，SpringBoard 与 App 无响应，等待 AP 恢复后重启设备才恢复。说明“停止/热更新”技术上可行，但连续调用有 ANE 卡死风险。

### 已定位并修复的降雪问题

1. **旧 Dock 调用链**：旧版使用 `iconManager → rootFolderController → dockIconListView` 并在父视图链上隐藏背景，导致 iOS 27 上 SpringBoard 重启或 Dock 图标消失。
   - 改为 iOS 26/27 实际可用的 `iconManager.dockListView`（回退 `iconController.dockListView`），所有私有 selector 先 `respondsToSelector:` 检查。
   - 目标进程内查找类改用 `objc_getClass`（C 字符串），避免把 C 字符串传给 `NSClassFromString`；此前在 App 进程用 `RCDuoClass` 查 `SBIconController` 必然得到 0。
2. **粒子不可见（根因一）**：`setEmitterSize:` / `setEmitterPosition:` 是 **CGSize / CGPoint 结构体参数**，旧代码把 `NSValue` 对象指针当作参数传给 `objc_msgSend`，导致发射器几何变成无意义数据；`frame` 通过 KVC 设置，所以调试标记可见而粒子不可见。
   - 修复：发射器几何改用 KVC `setValue:forKey:` + `NSValue`（键 `emitterSize` / `emitterPosition`）。
3. **粒子不可见（根因二）**：`CAEmitterCell` 的 `scale`、`velocity`、`velocityRange`、`xAcceleration`、`yAcceleration`、`emissionRange`、`scaleRange`、`spin`、`spinRange` 在 64 位上是 `CGFloat`（double），旧代码对这些属性统一用 `strtof` 注入 float 寄存器，结果 `scale` 等为 0，粒子不可见；而 `birthRate`、`lifetime`、`lifetimeRange`、`alphaRange`、`alphaSpeed` 是 float，早先回读正常掩盖了问题。
   - 修复：float 属性用 `strtof`（s0），CGFloat 属性用 `atof`（d0），与 SnowHelper 的做法一致。
   - 已在模拟器用与引擎相同的 Objective-C 调用方式（`+[CAEmitterLayer layer]`、`+emitterCell`、`valueWithBytes:objCType:` + KVC、float/double setter）验证：白底深色雪可见，连续截图差异约 0.83%。
4. **SpringBoard 重启/崩溃（根因）**：清理旧雪层时正向遍历 `CALayer.sublayers` 并在循环中 `removeFromSuperlayer`。`sublayers` 是随删除实时变化的数组，删除一个元素后旧下标访问越界；单独复现时 forward 循环直接 SIGABRT，backward 循环正常。上一次部署留下了“雪层 + 调试标记”两个同名图层，正好触发该问题。
   - 修复：清理改为从最后一个下标向前遍历；不再出现越界。
   - 已在模拟器用带两个 `TerminusSnow` 图层的图层树复现 forward 崩溃并确认 backward 正常，随后又用完整降雪构造验证“清理 + 重新挂载”后进程存活、雪花继续显示。
5. **旧“每周期一次”限制**：App 层限制已放开降雪页面（可重复应用/停止），其他模块仍保持一次。
6. **App 内按钮失败 / SpringBoard PID 变化**：旧引擎在 iPhone14,2 / 24A446 上把 SpringBoard PID 固定为 37；SpringBoard 重启后 PID 变成 1843，App 内点击部署找不到目标，而我用 `--rc-target-pid 1843` 的 CLI 调用可以成功。
   - 用户态 `sysctl(KERN_PROC_ALL)` 在 App 沙盒内返回 errno 1（EPERM）；`KERN_PROC_PID` 只允许查询自身。
   - 修复：每次 RemoteCall 在内核读会话建立后，用容错扫描遍历内核 PID 哈希表（`pid_hash_descriptor` 表，proc_name + proc_pid）查找当前 SpringBoard PID；失败才回退到 sysctl / 37。SpringBoard 重启换 PID 后无需再传参数。
   - 该动态 PID 逻辑已在真机编译安装；03:19 的验证被设备 ANE 资源耗尽（`no ANE resources`）阻断，仍需一次干净重启后的回归。

## 模拟器验证（只替换引擎的 UI 预览包）

为了在手机离线或锁定时检查界面，构建了一个仅用于模拟器的 UI 包：保留全部原生 Swift 界面代码，用桩函数替换 Terminus 引擎；未验证任何内核或注入行为。使用 iPhone 17 Pro（iOS 26.3.1）：

- 原生 `TabView` 底部栏呈现 Liquid Glass 胶囊，四个 Tab（控制台/桌面/容器/内核）正常。
- 浅色/深色模式：页面背景分别为纯白/纯黑，使用系统分组列表；无自定义渐变或极光。
- 新增「降雪」页面：菜单入口、范围开关（锁屏 / Dock / 雪在图标后方）、颜色选择、密度/速度/风力滑杆、应用与停止按钮、底部风险提示均正常渲染（截图 OCR 验证）。
- 桌面套装页面已移除降雪设置，只保留隐藏标签、透明 Dock、隐藏页点、隐藏状态栏。
- 内核（桩数据）、容器、MobileGestalt 读取失败禁用保护等页面正常。
- 降雪粒子渲染（独立样例 `SnowDir` / `SnowCmp`，参数与注入代码一致）：
  - 单 cell `CAEmitterCell`（出生率可调、`scale` 0.06、`emissionRange` 0.4、`scaleRange` 0.03）在 iOS 模拟器生成持续雪花。
  - 通过 KVC `setValue(NSValue(cgSize:/cgPoint:/cgRect:), forKey:)` 设置 `emitterSize` / `emitterPosition` / `frame` 的路径与旧版直接赋值一致，均能生成雪花（像素统计：4 秒截图约 1 万个亮像素，黑底无其它 UI）。
  - 漂移对比（`SnowCmp`，按亮像素质心统计）：旧参数（velocity 84、yAcceleration 24）质心从 x≈521 移到 x≈690，雪花整体向右飘；改用 SnowHelper 的负速度 `-30×(速度/50)`（velocityRange = vel×2/3）并保留 yAcceleration 24 后，质心在 x≈596→540 附近且 y 均值从 1091 移到 1181，雪花居中下落，不再整体贴边。
  - 这验证了 geom 写入方式（NSValue + KVC）在 iOS 上有效，但不能代替真机 RemoteCall 验证。
- 后台保活：模拟器没有音频输出设备；`AVAudioPlayer.play()` 返回失败，界面显示「静音音频无法播放。」。这是宿主环境限制（本机 `system_profiler SPAudioDataType` 没有任何音频设备），不能代表真机。

## 待真机复验（手机重启并解锁后）

> 时间线：2026-12-29 12:57 的第二次部署因正向删除 `sublayers` 越界崩溃（已修复）；2026-12-29 23:02 用正确的 `--rc-target-pid 1843` 在真机成功挂载主屏/锁屏/Dock 雪层并看到雪花（含调试大标记）；随后多次测试使 ANE 资源耗尽，03:19 的验证失败在 `no ANE resources`，不是代码错误。手机需强制重启恢复 ANE。

1. 强制重启手机并解锁，安装最新构建（含动态 PID、居中下落参数、逆序清理、错误显示），**不要先跑其它内核测试**，直接运行 `--console-test suite --flags 1296 --snow "10,50,0,0"`，确认日志出现 `RC DUO TARGET resolved SpringBoard pid=...`，且主屏可见白色雪花、无大标记、不漂向边缘。
2. 在 App「降雪」页面直接点「应用降雪」，确认无需命令行参数即可成功（验证动态 PID 的 App 路径）。
3. 连续再部署一次（热更新）确认不再崩溃，旧雪层被移除、新雪层生效。
4. `--console-test suite --flags 16|512`（停止降雪）确认三个区域的旧雪层被移除。
5. `--console-test suite --flags 4`（透明 Dock，已限制为只处理第一个 Dock 视图）确认 Dock 图标仍可见、背景透明。
6. `--console-test suite --flags 15`（隐藏标签 + 透明 Dock + 隐藏页点 + 隐藏状态栏）确认不触发 SpringBoard 重启。
7. 后台保活：`--console-keepalive` 应打印 `[ConsoleKeepAlive] active=true`，切到后台后检查进程是否驻留。
8. 最终未签名 IPA 由用户证书签名后的安装（需包含 App Group）。

> 说明：截至本记录，真机已确认“雪层挂载 + 雪花可见”，但动态 PID 的 App 按钮路径、居中下落参数、停止/热更新仍需在上述干净重启后做最终回归；上述修复均已编译通过，并在模拟器以相同调用方式验证。
