# 签名说明 — Terminus 控制台

未签名 IPA 不能直接安装，必须用包含 App Group 的签名配置重新签名。

## 必需条件

- Bundle ID：`com.cheng.terminus.console`
- App Group：`group.com.cheng.terminus.console`
- Entitlements 文件（Xcode 构建使用）：`console/app/console.entitlements`
- 描述文件中必须包含：
  - 该 App ID（不能是通配符 App ID）；
  - 上面的 App Group；
  - 要安装的设备的 UDID（development 或 ad-hoc 描述文件）。
- 签名证书：与描述文件匹配的 Apple Development 或 Distribution 证书。

免费个人团队也可以配置 App Group（本项目在 iPhone14,2 / iOS 27.0.1 上验证过）。如果使用付费证书，请在该团队下为 `com.cheng.terminus.console` 开启 App Groups 并登记 `group.com.cheng.terminus.console`，再用该团队生成描述文件。

## 使用 Xcode（推荐）

1. 打开 `console/Demo.xcodeproj`，选择 target `Demo`。
2. Signing & Capabilities：
   - Team 选择你的团队；
   - Bundle Identifier 为 `com.cheng.terminus.console`；
   - 确认 App Groups 中包含 `group.com.cheng.terminus.console`。
3. 连接设备并运行。Xcode 会自动生成/合并 entitlements，并把描述文件嵌入 App。

项目文件仍沿用 Terminus Demo 的 `Demo.xcodeproj` / scheme `Demo`，但产品名是 `TerminusConsole`。

## 使用脚本

`console/sign_console.sh` 适用于已有 `.app` 和描述文件的场景：

```bash
./sign_console.sh <TerminusConsole.app> <profile.mobileprovision> \
  "Apple Development: 你的名字 (TEAMID)"
```

脚本行为：
- 校验描述文件包含 `group.com.cheng.terminus.console`；
- 从描述文件中提取完整 Entitlements（含 App Group、application-identifier、get-task-allow 等）；
- 嵌入描述文件、签名 `Frameworks/`（如果有）和 App；
- 运行 `codesign --verify --deep --strict` 并打印签名后的 Entitlements。

如果第四个参数传入 entitlements 路径，则使用该文件而不是描述文件中的 Entitlements；一般不需要传。

## 从 IPA 签名再打包

```bash
rm -rf /tmp/console_ipa
unzip TerminusConsole-1.0-unsigned.ipa -d /tmp/console_ipa
./sign_console.sh /tmp/console_ipa/Payload/TerminusConsole.app \
  /path/to/Console.mobileprovision \
  "Apple Development: 你的名字 (TEAMID)"
cd /tmp/console_ipa
zip -qry TerminusConsole-signed.ipa Payload
```

## 验证

```bash
codesign --verify --deep --strict --verbose=2 TerminusConsole.app
codesign -d --entitlements :- TerminusConsole.app
```

输出中必须包含：

```xml
<key>com.apple.security.application-groups</key>
<array>
    <string>group.com.cheng.terminus.console</string>
</array>
```

应用内「设置 → 访问」中 `worse_query` 应显示「就绪」；如果显示不可用，先检查 App Group 是否真的写入了签名。

## 常见问题

- **同一个证书签名的其他 App 有 App Group，这个没有？**
  - 证书只负责“签名”，**不携带 App Group**。App Group 属于 entitlements，来源是：
    1. 描述文件（Provisioning Profile）里对应 App ID 的 `Entitlements`；
    2. 签名时传给 `codesign` 的 `--entitlements`（Xcode 自动签名会合并）。
  - 同一个证书可以签很多 App，但每个 App 必须使用**匹配该 Bundle ID 的描述文件**。其他 App 有 App Group，是因为它们的描述文件/App ID 勾选了对应的 Group；这个 App 的描述文件如果没有包含 `group.com.cheng.terminus.console`，就不会有。
  - 常见原因：
    - 描述文件是通配符 App ID（通配符不能带 App Groups）；
    - `com.cheng.terminus.console` 这个 App ID 没有开启 App Groups，或没有勾选该 Group；
    - `group.com.cheng.terminus.console` 没有在**当前团队**下登记（换团队后需要重新登记自己的 Group，并同步修改 entitlements 与代码里的 Group ID）；
    - 签名工具没有使用描述文件里的 Entitlements（例如只做了 `codesign --force --sign` 而没传 `--entitlements`）；
    - 用了 Distribution/Ad-hoc 描述文件但该描述文件没有该 Group。
  - 验证方法（对签名后的 `.app` 或已安装的 IPA）：
    ```bash
    codesign -d --entitlements :- TerminusConsole.app
    security cms -D -i TerminusConsole.app/embedded.mobileprovision > /tmp/profile.plist
    /usr/libexec/PlistBuddy -c "Print :Entitlements" /tmp/profile.plist
    ```
    两处都必须出现 `com.apple.security.application-groups` 与 `group.com.cheng.terminus.console`。
  - 修复：在对应团队的开发者后台为明确的 App ID `com.cheng.terminus.console` 开启 App Groups、登记该 Group，生成包含该 Group 和设备 UDID 的描述文件，再用 Xcode 自动签名或 `sign_console.sh` 重签。若你的团队无法登记 `group.com.cheng.terminus.console`，需要把 `console/app/console.entitlements`、`ConsoleContainers.swift` 中使用的 Group ID 改成你团队可用的 Group，然后重新构建并签名。
- **描述文件里没有 App Group**：`worse_query` 无法取得容器；脚本会直接报错。
- **通配符 App ID**：不能使用 App Groups，必须用明确的 `com.cheng.terminus.console`。
- **签名工具剥掉了 entitlements**：使用 Xcode 自动签名或 `sign_console.sh`。
- **安装失败**：确认描述文件包含设备 UDID，且设备已信任开发者证书。
- **`resource fork, Finder information, or similar detritus not allowed`**：先执行 `xattr -cr TerminusConsole.app` 再签名。
- **App 启动后 worse_query 不可用**：用 `codesign -d --entitlements :-` 确认 App Group；再用 `--console-test group` 查看日志。
- **RemoteCall 一次后不可用**：这是启动周期级行为，重启设备后再部署。

## 不要做的事

- 不要把未签名 IPA 直接拖进安装工具并期待 worse_query 正常工作：没有 App Group 时容器查询会失败。
- 不要用不含 App Group 的描述文件或通配符 App ID 覆盖签名。
- 发布二进制时请同时附带 `TerminusConsole-1.0-source.zip`（GPLv3 源码）。
