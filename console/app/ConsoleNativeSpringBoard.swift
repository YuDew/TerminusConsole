import SwiftUI
import UIKit

enum NativeSpringRoute: Hashable {
    case desktopSuite
    case snow
}

extension ConsoleSession {
    /// Generic entry point used by the native desktop-suite page.
    func runRemote(module: Int,
                   option: Int,
                   accent: Int,
                   text: String?,
                   fontName: String?,
                   reusable: Bool = false,
                   suspendOnSuccess: Bool = true) {
        if !reusable {
            guard !remoteUsedThisBoot else {
                remoteError = "本次启动周期已使用过 RemoteCall。请重启设备后再试。"
                return
            }
        }
        guard !remoteRunning else { return }

        markRemoteUsed()
        remoteRunning = true
        remotePhaseRaw = 1
        remoteError = ""
        remoteSucceeded = false
        UIApplication.shared.isIdleTimerDisabled = true

        RemoteCallRunModule(module, option, accent, text, fontName) { phase in
            let raw = Int(phase.rawValue)
            DispatchQueue.main.async {
                self.remotePhaseRaw = raw
                switch raw {
                case 5:
                    self.remoteRunning = false
                    self.remoteSucceeded = true
                    if suspendOnSuccess {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            UIApplication.shared.perform(
                                NSSelectorFromString("suspend"))
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                exit(0)
                            }
                        }
                    } else {
                        UIApplication.shared.isIdleTimerDisabled = false
                    }
                case 6:
                    self.remoteRunning = false
                    self.remoteSucceeded = false
                    UIApplication.shared.isIdleTimerDisabled = false
                    if suspendOnSuccess {
                        self.remoteError = "RemoteCall 未能完成，请重启设备后再试。"
                    } else {
                        let detail = DemoLastError() ?? ""
                        self.remoteError = detail.isEmpty
                            ? "降雪未能应用。若 SpringBoard 无响应，请强制重启后再试。"
                            : "降雪未能应用：\(detail)。若 SpringBoard 无响应，请强制重启后再试。"
                    }
                default:
                    break
                }
            }
        }
    }
}

struct DesktopEffectsView: View {
    @EnvironmentObject private var session: ConsoleSession

    private var legacyFeatures: [ConsoleSpringFeature] {
        ConsoleSpringFeature.all.filter { feature in
            switch feature.options {
            case .glyph, .quickBall, .clock:
                return true
            case .decoration, .fontCard:
                return false
            }
        }
    }

    var body: some View {
        List {
            Section {
                NavigationLink(value: NativeSpringRoute.snow) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("降雪")
                        Text("主屏、锁屏、Dock；颜色、密度、速度、风力")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("降雪")
            } footer: {
                Text("可重复应用或停止，参数自动保存。")
            }

            Section {
                NavigationLink(value: NativeSpringRoute.desktopSuite) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("桌面套装")
                        Text("隐藏标签、透明 Dock、隐藏页点、隐藏状态栏")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("经典桌面")
            } footer: {
                Text("一次部署可组合多个效果。RemoteCall 是启动周期级的，可能需要约一分钟。")
            }

            Section {
                ForEach(legacyFeatures) { feature in
                    NavigationLink {
                        NativeFeatureDeployView(feature: feature)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(feature.title)
                            Text(feature.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Terminus 自带")
            } footer: {
                Text(session.remoteUsedThisBoot
                     ? "本次启动周期已执行过 RemoteCall；降雪仍可继续应用，其他功能需重启设备。"
                     : "每个启动周期只能部署一次。")
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("桌面效果")
    }
}

struct DesktopSuiteView: View {
    @EnvironmentObject private var session: ConsoleSession

    @State private var hideLabels = false
    @State private var transparentDock = false
    @State private var hidePageDots = false
    @State private var hideStatusBar = false

    private var flags: Int {
        var value = 0
        if hideLabels { value |= 1 }
        if hidePageDots { value |= 2 }
        if transparentDock { value |= 4 }
        if hideStatusBar { value |= 8 }
        return value
    }

    private var hasEffects: Bool { flags != 0 }

    var body: some View {
        List {
            Section {
                Toggle("隐藏图标标签", isOn: $hideLabels)
                Toggle("透明 Dock", isOn: $transparentDock)
                Toggle("隐藏页面圆点", isOn: $hidePageDots)
                Toggle("隐藏状态栏", isOn: $hideStatusBar)
            } header: {
                Text("桌面")
            } footer: {
                Text("这些改动作用于当前 SpringBoard；重启或重新部署后恢复。")
            }

            NativeRemoteStatusSections(session: session)

            Section {
                Button {
                    session.runRemote(module: 8,
                                      option: flags,
                                      accent: 0,
                                      text: nil,
                                      fontName: nil)
                } label: {
                    Text("部署到 SpringBoard")
                }
                .disabled(!hasEffects ||
                          session.remoteUsedThisBoot ||
                          session.remoteRunning)
            } footer: {
                Text("部署期间请保持 App 在前台，完成后会自动退出到桌面。降雪请使用「降雪」页面。")
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("桌面套装")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct NativeFeatureDeployView: View {
    let feature: ConsoleSpringFeature
    @EnvironmentObject private var session: ConsoleSession
    @State private var option = 0

    var body: some View {
        List {
            Section {
                Text(feature.subtitle)
                    .foregroundStyle(.secondary)
            } footer: {
                Text(feature.limitation)
            }

            if feature.options == .glyph {
                Section("图标") {
                    Picker("图标", selection: $option) {
                        ForEach(ConsoleAssets.overlayOptions) { item in
                            Text(item.title).tag(item.id)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }

            NativeRemoteStatusSections(session: session)

            Section {
                Button {
                    session.runRemote(feature,
                                      option: option,
                                      accent: 0,
                                      text: nil,
                                      fontName: nil)
                } label: {
                    Text("部署到 SpringBoard")
                }
                .disabled(session.remoteUsedThisBoot || session.remoteRunning)
            } footer: {
                Text("每个启动周期只能部署一次；部署完成后会自动退出到桌面。")
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle(feature.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Status fragments shared by the suite and single-feature deployment pages.
struct NativeRemoteStatusSections: View {
    @ObservedObject var session: ConsoleSession

    @ViewBuilder
    var body: some View {
        if session.remoteRunning {
            Section {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("正在部署")
                        Text(ConsoleSession.remotePhaseText(session.remotePhaseRaw))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("请保持 App 在前台；首次运行可能需要更久。")
            }
        } else if session.remoteUsedThisBoot {
            Section {
                Text("本次启动周期已使用 RemoteCall")
                    .foregroundStyle(.secondary)
            } footer: {
                Text("重启设备后可再次部署；降雪可在「降雪」页面继续应用或停止。")
            }
        }

        if !session.remoteError.isEmpty {
            Section {
                Text(session.remoteError)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct NativeSnowView: View {
    @EnvironmentObject private var session: ConsoleSession
    @AppStorage("ConsoleSnowDensity") private var density: Double = 10
    @AppStorage("ConsoleSnowSpeed") private var speed: Double = 50
    @AppStorage("ConsoleSnowWind") private var wind: Double = 0
    @AppStorage("ConsoleSnowColor") private var color: Int = 0
    @AppStorage("ConsoleSnowBehind") private var behind: Bool = false
    @AppStorage("ConsoleSnowDock") private var dockSnow: Bool = true
    @AppStorage("ConsoleSnowLock") private var lockSnow: Bool = true

    @State private var lastAction: Action?

    private enum Action {
        case apply
        case stop
    }

    private var applyFlags: Int {
        var value = 16
        if behind { value |= 128 }
        if dockSnow { value |= 256 }
        if lockSnow { value |= 1024 }
        return value
    }

    private var parameters: String {
        "\(Int(density.rounded())),\(Int(speed.rounded())),\(Int(wind.rounded())),\(color)"
    }

    var body: some View {
        List {
            Section {
                Toggle("锁屏降雪", isOn: $lockSnow)
                Toggle("Dock 栏降雪", isOn: $dockSnow)
                Toggle("雪在图标后方", isOn: $behind)
            } header: {
                Text("范围")
            } footer: {
                Text("降雪挂在 SpringBoard 的主屏、锁屏与 Dock 图层上，进入 App 后不会显示。")
            }

            Section {
                Picker("颜色", selection: $color) {
                    Text("纯白").tag(0)
                    Text("冰蓝").tag(1)
                    Text("樱粉").tag(2)
                    Text("流金").tag(3)
                    Text("深色").tag(4)
                }
            } header: {
                Text("外观")
            } footer: {
                Text("深色适合浅色壁纸；颜色选项对应 SnowHelper 的配色。")
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("密度") {
                        Text("\(Int(density.rounded()))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $density, in: 1...80, step: 1)
                }
                VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("速度") {
                        Text("\(Int(speed.rounded()))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $speed, in: 5...100, step: 1)
                }
                VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("风力") {
                        Text("\(Int(wind.rounded()))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $wind, in: -80...80, step: 5)
                }
            } header: {
                Text("参数")
            } footer: {
                Text("密度为每秒生成数，速度映射为初始下落速度，风力为横向加速度。")
            }

            if session.remoteRunning {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lastAction == .stop ? "正在停止降雪" : "正在应用降雪")
                            Text(ConsoleSession.remotePhaseText(session.remotePhaseRaw))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } footer: {
                    Text("请保持 App 在前台；首次运行可能需要更久。")
                }
            } else if !session.remoteError.isEmpty {
                Section {
                    Text(session.remoteError)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if session.remoteSucceeded, let lastAction {
                Section {
                    Text(lastAction == .stop
                         ? "已停止，主屏、锁屏和 Dock 的雪层已移除。"
                         : "已应用。上滑返回主屏幕或锁屏查看。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button {
                    lastAction = .apply
                    session.runRemote(module: 8,
                                      option: applyFlags,
                                      accent: 0,
                                      text: parameters,
                                      fontName: nil,
                                      reusable: true,
                                      suspendOnSuccess: false)
                } label: {
                    Text("应用降雪")
                }
                .disabled(session.remoteRunning)

                Button(role: .destructive) {
                    lastAction = .stop
                    session.runRemote(module: 8,
                                      option: 16 | 512,
                                      accent: 0,
                                      text: parameters,
                                      fontName: nil,
                                      reusable: true,
                                      suspendOnSuccess: false)
                } label: {
                    Text("停止降雪")
                }
                .disabled(session.remoteRunning)
            } footer: {
                Text("每次应用或停止都会执行一次 RemoteCall。连续多次可能使 SpringBoard/ANE 卡住；若屏幕无响应，请强制重启后再试。")
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("降雪")
        .navigationBarTitleDisplayMode(.inline)
    }
}
