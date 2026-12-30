import SwiftUI
import UIKit

// MARK: - Native surface helpers

extension View {
    /// Keeps list/form rows readable while making the page itself follow the
    /// system background: pure black in dark mode, pure white in light mode.
    func nativeListBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }
}

// MARK: - Root

struct NativeConsoleRoot: View {
    @StateObject private var session = ConsoleSession()
    @StateObject private var worseQuery = WorseQueryStore()
    @StateObject private var keepAlive = BackgroundKeepAlive()
    @State private var selectedTab: ConsoleTab = .dashboard
    @State private var showSettings = false
    @State private var containerPath = NavigationPath()
    @State private var springboardPath = NavigationPath()

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "--console-tab"),
           index + 1 < arguments.count {
            switch arguments[index + 1] {
            case "1": _selectedTab = State(initialValue: .springboard)
            case "2": _selectedTab = State(initialValue: .containers)
            case "3": _selectedTab = State(initialValue: .kernel)
            default: break
            }
        }
        if arguments.contains("--console-settings") {
            _showSettings = State(initialValue: true)
        }
        if arguments.contains("--console-open-mg") {
            var path = NavigationPath()
            path.append(NativeContainerRoute.mobileGestalt)
            _containerPath = State(initialValue: path)
            _selectedTab = State(initialValue: .containers)
        }
        if let index = arguments.firstIndex(of: "--console-open-root"),
           index + 1 < arguments.count {
            var path = NavigationPath()
            path.append(NativeContainerRoute.browser(arguments[index + 1],
                                                     "自定义路径"))
            _containerPath = State(initialValue: path)
            _selectedTab = State(initialValue: .containers)
        }
        if arguments.contains("--console-open-suite") {
            var path = NavigationPath()
            path.append(NativeSpringRoute.desktopSuite)
            _springboardPath = State(initialValue: path)
            _selectedTab = State(initialValue: .springboard)
        }
        if arguments.contains("--console-open-snow") {
            var path = NavigationPath()
            path.append(NativeSpringRoute.snow)
            _springboardPath = State(initialValue: path)
            _selectedTab = State(initialValue: .springboard)
        }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("控制台", systemImage: "square.grid.2x2",
                value: ConsoleTab.dashboard) {
                NavigationStack {
                    NativeDashboardView(selectedTab: $selectedTab,
                                        openSettings: { showSettings = true })
                }
            }
            Tab("桌面", systemImage: "rectangle.3.group",
                value: ConsoleTab.springboard) {
                NavigationStack(path: $springboardPath) {
                    DesktopEffectsView()
                        .navigationDestination(for: NativeSpringRoute.self) { route in
                            switch route {
                            case .desktopSuite:
                                DesktopSuiteView()
                            case .snow:
                                NativeSnowView()
                            }
                        }
                }
            }
            Tab("容器", systemImage: "folder",
                value: ConsoleTab.containers) {
                NavigationStack(path: $containerPath) {
                    NativeContainersView()
                        .navigationDestination(for: NativeContainerRoute.self) { route in
                            switch route {
                            case .mobileGestalt:
                                NativeMobileGestaltView()
                            case .browser(let path, let title):
                                NativeFileBrowserView(path: path, title: title)
                            }
                        }
                }
            }
            Tab("内核", systemImage: "memorychip",
                value: ConsoleTab.kernel) {
                NavigationStack {
                    NativeKernelView()
                }
            }
        }
        .environmentObject(session)
        .environmentObject(worseQuery)
        .environmentObject(keepAlive)
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                NativeSettingsView()
            }
            .environmentObject(session)
            .environmentObject(worseQuery)
            .environmentObject(keepAlive)
        }
        .task {
            if ProcessInfo.processInfo.arguments.contains("--console-keepalive") {
                _ = keepAlive.setActive(true)
                let message =
                    "[ConsoleKeepAlive] active=\(keepAlive.isActive) error=\(keepAlive.errorMessage)"
                NSLog("%@", message)
                print(message)
                fflush(stdout)
            } else {
                keepAlive.startIfNeeded()
            }
            ConsoleSelfTest.runIfRequested(session: session,
                                           worseQuery: worseQuery)
        }
        .onAppear {
            worseQuery.refresh()
            if ProcessInfo.processInfo.arguments.contains("--console-kernel-start") {
                session.startKernel()
            }
        }
    }
}

// MARK: - Dashboard

struct NativeDashboardView: View {
    @EnvironmentObject private var session: ConsoleSession
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @EnvironmentObject private var keepAlive: BackgroundKeepAlive
    @Binding var selectedTab: ConsoleTab
    let openSettings: () -> Void

    var body: some View {
        List {
            Section("状态") {
                statusRow(icon: "cpu",
                          title: "内核读写",
                          value: session.kernelSummary) {
                    selectedTab = .kernel
                }
                statusRow(icon: "rectangle.3.group",
                          title: "桌面效果",
                          value: session.remoteSummary) {
                    selectedTab = .springboard
                }
                statusRow(icon: "folder",
                          title: "worse_query",
                          value: worseQuery.ready ? "就绪" : "不可用") {
                    selectedTab = .containers
                }
            }

            Section {
                Toggle(isOn: Binding(
                    get: { keepAlive.isActive },
                    set: { _ = keepAlive.setActive($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("后台保活", systemImage: "waveform")
                        Text("静音音频 · 会增加耗电")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if !keepAlive.errorMessage.isEmpty {
                    Text(keepAlive.errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("后台")
            } footer: {
                Text("启用后通过静音音频让 App 在后台继续运行；会占用音频会话并增加耗电。")
            }

            Section("设备") {
                LabeledContent("机型", value: ConsoleDeviceInfo.machine)
                LabeledContent("系统",
                               value: "\(ConsoleDeviceInfo.osVersion) (\(ConsoleDeviceInfo.osBuild))")
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("控制台")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("设置")
            }
        }
    }

    private func statusRow(icon: String, title: String, value: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 24)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(value)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Settings

struct NativeSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: ConsoleSession
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @EnvironmentObject private var keepAlive: BackgroundKeepAlive

    var body: some View {
        Form {
            Section("设备") {
                LabeledContent("机型", value: ConsoleDeviceInfo.machine)
                LabeledContent("系统",
                               value: "\(ConsoleDeviceInfo.osVersion) (\(ConsoleDeviceInfo.osBuild))")
                LabeledContent("启动周期") {
                    Text(ConsoleDeviceInfo.bootUUID)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                LabeledContent("应用", value: appVersion)
            }

            Section {
                LabeledContent("worse_query",
                               value: worseQuery.ready ? "就绪" : "不可用")
                LabeledContent("App Group", value: worseQuery.group ?? "无")
                LabeledContent("RemoteCall", value: session.remoteSummary)
            } header: {
                Text("访问")
            } footer: {
                Text(worseQuery.ready
                     ? "worse_query 通过 App Group 获取 sandbox extension。"
                     : "当前签名没有可用的 App Group；需要带 com.apple.security.application-groups 的签名。")
            }

            Section {
                Toggle(isOn: Binding(
                    get: { keepAlive.isActive },
                    set: { _ = keepAlive.setActive($0) }
                )) {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform")
                            .foregroundStyle(.secondary)
                        Text("后台保活")
                    }
                }
                if !keepAlive.errorMessage.isEmpty {
                    Text(keepAlive.errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("后台")
            } footer: {
                Text("静音音频保活；占用音频会话并增加耗电。")
            }

            Section("能力") {
                NavigationLink("能力与边界") {
                    NativeCapabilitiesView()
                }
            }

            Section("关于") {
                LabeledContent("版本", value: appVersion)
                NavigationLink("开源许可") {
                    NativeLicenseView()
                }
            }
        }
        .nativeListBackground()
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成") { dismiss() }
            }
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

struct NativeCapabilitiesView: View {
    private let included: [(String, String)] = [
        ("内核读写", "Terminus ANE 后端；提供只读内核内存查看，也是 RemoteCall 的前置。"),
        ("SpringBoard RemoteCall", "悬浮图标、快捷球、动态日期；每个启动周期一次（降雪页面可重复应用）。"),
        ("降雪", "CAEmitterLayer 雪花，挂载主屏、锁屏和 Dock；支持颜色、密度、速度、风力与应用/停止。"),
        ("经典桌面特效", "隐藏图标标签、透明 Dock、隐藏页面圆点、隐藏状态栏；做法参考 NoLabels、TruthfulDock 等旧越狱插件。"),
        ("worse_query", "App Group 与 Data/System 文件浏览；App 容器与 SystemGroup 在本机返回 -6。"),
        ("MobileGestalt", "读取和修改 CacheExtra；修改后需要重启。"),
        ("后台保活", "静音音频保持 App 在后台运行；增加耗电。")
    ]

    private let excluded: [(String, String)] = [
        ("全盘 root 文件系统", "worse_query 和当前 RemoteCall 都不提供。"),
        ("应用解密 / JIT", "需要额外的内核或调试接口，当前版本未实现。"),
        ("系统字体 / Liquid Glass 全局替换", "需要写系统文件或额外注入。"),
        ("launchd / 越狱插件持久化", "当前是启动周期级的 RemoteCall，不是常驻越狱插件。"),
        ("未适配的其他越狱插件", "只适配了上面列出的桌面效果。")
    ]

    var body: some View {
        List {
            Section("当前版本") {
                ForEach(included.indices, id: \.self) { index in
                    infoRow(title: included[index].0, detail: included[index].1)
                }
            }
            Section("不包含") {
                ForEach(excluded.indices, id: \.self) { index in
                    infoRow(title: excluded[index].0, detail: excluded[index].1)
                }
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("能力与边界")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func infoRow(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct NativeLicenseView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("本应用包含 Terminus（GPLv3）与 worse_query（GPLv3）的代码，并按其许可发布。")
                Text("完整许可文本在 App 包内：")
                Text("LICENSE_Terminus.txt\nLICENSE_worse_query.txt")
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                Text("对应源码随 IPA 一起提供。")
            }
            .font(.body)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .navigationTitle("开源许可")
        .navigationBarTitleDisplayMode(.inline)
    }
}
