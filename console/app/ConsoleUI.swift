import SwiftUI
import UIKit

// MARK: - Theme

enum ConsoleTheme {
    static let background = Color(red: 0.022, green: 0.028, blue: 0.047)
    static let surface = Color.white.opacity(0.055)
    static let surfaceStrong = Color.white.opacity(0.085)
    static let stroke = Color.white.opacity(0.09)
    static let text = Color.white
    static let secondary = Color.white.opacity(0.64)
    static let tertiary = Color.white.opacity(0.38)
    static let accent = Color(red: 0.33, green: 0.93, blue: 0.86)
    static let violet = Color(red: 0.62, green: 0.46, blue: 1.0)
    static let amber = Color(red: 1.0, green: 0.72, blue: 0.32)
    static let danger = Color(red: 1.0, green: 0.38, blue: 0.44)
    static let success = Color(red: 0.44, green: 0.95, blue: 0.66)
}

enum ConsoleTab: String, CaseIterable, Identifiable {
    case dashboard
    case springboard
    case containers
    case kernel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "控制台"
        case .springboard: return "桌面"
        case .containers: return "容器"
        case .kernel: return "内核"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .springboard: return "rectangle.3.group.fill"
        case .containers: return "folder.fill"
        case .kernel: return "memorychip"
        }
    }
}

struct ConsoleBackground: View {
    var body: some View {
        ZStack {
            ConsoleTheme.background
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.15, blue: 0.19).opacity(0.65),
                    .clear
                ],
                startPoint: .top,
                endPoint: .center
            )
            RadialGradient(
                colors: [ConsoleTheme.violet.opacity(0.16), .clear],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 430
            )
            Canvas { context, size in
                let step: CGFloat = 32
                for x in stride(from: CGFloat(0), through: size.width, by: step) {
                    for y in stride(from: CGFloat(0), through: size.height, by: step) {
                        context.fill(
                            Path(ellipseIn: CGRect(x: x, y: y, width: 1.4, height: 1.4)),
                            with: .color(.white.opacity(0.055))
                        )
                    }
                }
            }
        }
        .ignoresSafeArea()
    }
}

extension View {
    func consoleCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ConsoleTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(ConsoleTheme.stroke, lineWidth: 1)
            )
    }
}

// MARK: - Small components

struct ConsoleLogoMark: View {
    var size: CGFloat = 48

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [ConsoleTheme.accent, ConsoleTheme.violet],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Text(">_")
                .font(.system(size: size * 0.34, weight: .black, design: .monospaced))
                .foregroundStyle(Color(red: 0.02, green: 0.04, blue: 0.07))
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
        )
        .shadow(color: ConsoleTheme.accent.opacity(0.25), radius: 18, y: 6)
    }
}

struct ConsoleIconTile: View {
    let icon: String
    var colors: [Color] = [ConsoleTheme.accent, ConsoleTheme.violet]
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: icon)
                .font(.system(size: size * 0.41, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}

struct ConsoleStatusPill: View {
    let text: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule(style: .continuous).fill(color.opacity(0.14)))
        .overlay(Capsule(style: .continuous).stroke(color.opacity(0.24), lineWidth: 1))
        .foregroundStyle(color)
    }
}

struct ConsoleSectionTitle: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(ConsoleTheme.accent)
                .frame(width: 3, height: 12)
                .clipShape(Capsule())
            Text(text)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(2.2)
                .foregroundStyle(ConsoleTheme.secondary)
        }
    }
}

struct ConsoleInfoRow: View {
    let label: String
    let value: String
    var mono: Bool = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .frame(width: 100, alignment: .leading)
            Text(value)
                .font(mono ? .system(.caption, design: .monospaced) : .caption)
                .foregroundStyle(ConsoleTheme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
    }
}

enum ConsoleButtonStyle: Equatable {
    case primary
    case secondary
    case danger

    var foreground: Color {
        switch self {
        case .primary:
            return Color(red: 0.02, green: 0.04, blue: 0.07)
        case .secondary:
            return ConsoleTheme.text
        case .danger:
            return ConsoleTheme.danger
        }
    }
}

struct ConsoleActionButton: View {
    let title: String
    let icon: String
    var style: ConsoleButtonStyle = .secondary
    var enabled: Bool = true
    var busy: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy {
                    ProgressView()
                        .tint(style.foreground)
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .foregroundStyle(style.foreground)
            .background(
                Capsule(style: .continuous)
                    .fill(backgroundFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(style == .secondary ? ConsoleTheme.stroke : Color.clear,
                            lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled || busy)
        .opacity(enabled ? 1 : 0.42)
    }

    private var backgroundFill: AnyShapeStyle {
        switch style {
        case .primary:
            return AnyShapeStyle(
                LinearGradient(
                    colors: [ConsoleTheme.accent, ConsoleTheme.violet],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        case .secondary:
            return AnyShapeStyle(ConsoleTheme.surfaceStrong)
        case .danger:
            return AnyShapeStyle(ConsoleTheme.danger.opacity(0.16))
        }
    }
}

struct ConsolePageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let trailing: Trailing

    init(eyebrow: String, title: String, subtitle: String,
         @ViewBuilder trailing: () -> Trailing) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2.4)
                    .foregroundStyle(ConsoleTheme.accent)
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(ConsoleTheme.text)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(ConsoleTheme.secondary)
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.top, 6)
    }
}

extension ConsolePageHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String, subtitle: String) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle) {
            EmptyView()
        }
    }
}

struct ConsoleSheetHeader: View {
    let eyebrow: String
    let title: String
    var subtitle: String? = nil
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2.4)
                    .foregroundStyle(ConsoleTheme.accent)
                Text(title)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(ConsoleTheme.text)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(ConsoleTheme.text)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(ConsoleTheme.surfaceStrong))
                    .overlay(Circle().stroke(ConsoleTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }
}

struct ConsoleTabBar: View {
    @Binding var selection: ConsoleTab

    var body: some View {
        HStack(spacing: 3) {
            ForEach(ConsoleTab.allCases) { item in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selection = item
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(
                        selection == item ? Color.white : ConsoleTheme.secondary
                    )
                    .background {
                        if selection == item {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            ConsoleTheme.accent.opacity(0.95),
                                            ConsoleTheme.violet.opacity(0.92)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .shadow(color: ConsoleTheme.accent.opacity(0.28),
                                        radius: 12, y: 4)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 27, style: .continuous)
                .fill(Color(red: 0.04, green: 0.055, blue: 0.085).opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 27, style: .continuous)
                .stroke(ConsoleTheme.stroke, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 20, y: 8)
    }
}

// MARK: - Root

struct ConsoleRootView: View {
    @StateObject private var session = ConsoleSession()
    @StateObject private var worseQuery = WorseQueryStore()
    @State private var selectedTab: ConsoleTab = .dashboard
    @State private var showSettings = false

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
    }

    var body: some View {
        ZStack {
            ConsoleBackground()
            Group {
                switch selectedTab {
                case .dashboard:
                    DashboardView(selectedTab: $selectedTab,
                                  openSettings: { showSettings = true })
                case .springboard:
                    SpringBoardView()
                case .containers:
                    ContainersView()
                case .kernel:
                    KernelView()
                }
            }
            .environmentObject(session)
            .environmentObject(worseQuery)
        }
        .environmentObject(session)
        .environmentObject(worseQuery)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ConsoleTabBar(selection: $selectedTab)
                .padding(.horizontal, 18)
                .padding(.top, 6)
                .padding(.bottom, 2)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet()
                .environmentObject(session)
                .environmentObject(worseQuery)
        }
        .onAppear {
            worseQuery.refresh()
            if ProcessInfo.processInfo.arguments.contains("--console-kernel-start") {
                session.startKernel()
            }
        }
        .task {
            ConsoleSelfTest.runIfRequested(session: session,
                                           worseQuery: worseQuery)
        }
    }
}

// MARK: - Dashboard

struct DashboardView: View {
    @Binding var selectedTab: ConsoleTab
    let openSettings: () -> Void

    @EnvironmentObject private var session: ConsoleSession
    @EnvironmentObject private var worseQuery: WorseQueryStore

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroCard
                ConsoleSectionTitle(text: "ACCESS")
                    .padding(.top, 2)
                kernelAccessCard
                remoteAccessCard
                worseQueryAccessCard
                boundaryCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleLogoMark(size: 50)
                VStack(alignment: .leading, spacing: 3) {
                    Text("TERMINUS / CONSOLE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(2.2)
                        .foregroundStyle(ConsoleTheme.accent)
                    Text("Terminus 控制台")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(ConsoleTheme.text)
                    Text(ConsoleDeviceInfo.summary)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(ConsoleTheme.secondary)
                }
                Spacer(minLength: 6)
                Button(action: openSettings) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(ConsoleTheme.text)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(ConsoleTheme.surfaceStrong))
                        .overlay(Circle().stroke(ConsoleTheme.stroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Text("只用 Terminus 内核读写、Duo RemoteCall 与 worse_query 构建的容器/桌面控制台。")
                .font(.footnote)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            heroStats
        }
        .consoleCard(padding: 18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            ConsoleTheme.accent.opacity(0.10),
                            ConsoleTheme.violet.opacity(0.08),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private var heroStats: some View {
        HStack(spacing: 0) {
            heroStat(label: "KERNEL",
                     value: heroKernelValue,
                     color: heroKernelColor)
            Divider().overlay(ConsoleTheme.stroke).frame(height: 24)
            heroStat(label: "REMOTE",
                     value: heroRemoteValue,
                     color: heroRemoteColor)
            Divider().overlay(ConsoleTheme.stroke).frame(height: 24)
            heroStat(label: "QUERY",
                     value: worseQuery.ready ? "READY" : "OFF",
                     color: worseQuery.ready ? ConsoleTheme.accent : ConsoleTheme.amber)
        }
        .padding(.top, 2)
    }

    private var heroKernelValue: String {
        switch session.kernel {
        case .idle: return "OFF"
        case .running: return "RUN"
        case .ready: return "READY"
        case .failed: return "FAIL"
        }
    }

    private var heroKernelColor: Color {
        switch session.kernel {
        case .idle: return ConsoleTheme.tertiary
        case .running: return ConsoleTheme.amber
        case .ready: return ConsoleTheme.accent
        case .failed: return ConsoleTheme.danger
        }
    }

    private var heroRemoteValue: String {
        if session.remoteRunning { return "RUN" }
        return session.remoteUsedThisBoot ? "USED" : "READY"
    }

    private var heroRemoteColor: Color {
        if session.remoteRunning { return ConsoleTheme.amber }
        return session.remoteUsedThisBoot ? ConsoleTheme.amber : ConsoleTheme.violet
    }

    private func heroStat(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(ConsoleTheme.tertiary)
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    private var kernelAccessCard: some View {
        let running = session.kernelRunning
        let ready = session.kernelReady
        let blocked = session.remoteUsedThisBoot && !ready && !running
        let errorText: String? = {
            if case .failed(let message) = session.kernel { return message }
            return nil
        }()
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "memorychip",
                                colors: [ConsoleTheme.accent, Color(red: 0.10, green: 0.46, blue: 0.55)],
                                size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Terminus 内核")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Spacer(minLength: 6)
                        ConsoleStatusPill(
                            text: session.kernelSummary,
                            color: kernelStatusColor(running: running, ready: ready, blocked: blocked, failed: errorText != nil)
                        )
                    }
                    Text("初始化内核读写，获取 KASLR 偏移并打开只读内核内存查看器。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if ready, case .ready(let info) = session.kernel {
                Text("BASE \(hex(info.base))  ·  SLIDE \(hex(info.slide))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.accent.opacity(0.9))
            }
            if let errorText {
                Text(errorText)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if blocked {
                Text("本次启动周期已经部署过 RemoteCall；重新启动设备后才能初始化内核。")
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(
                title: ready ? "查看内核" : (running ? "正在初始化…" : (blocked ? "需要重启" : (errorText != nil ? "重试内核" : "启动内核"))),
                icon: ready ? "arrow.right" : "bolt.fill",
                style: .primary,
                enabled: !blocked && !running,
                busy: running
            ) {
                if ready {
                    selectedTab = .kernel
                } else if !blocked {
                    session.startKernel()
                }
            }
        }
        .consoleCard()
    }

    private func kernelStatusColor(running: Bool, ready: Bool, blocked: Bool, failed: Bool) -> Color {
        if running { return ConsoleTheme.amber }
        if ready { return ConsoleTheme.accent }
        if failed { return ConsoleTheme.danger }
        if blocked { return ConsoleTheme.amber }
        return ConsoleTheme.tertiary
    }

    private var remoteAccessCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "rectangle.3.group.fill",
                                colors: [ConsoleTheme.violet, Color(red: 0.95, green: 0.42, blue: 0.72)],
                                size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("SpringBoard RemoteCall")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Spacer(minLength: 6)
                        ConsoleStatusPill(
                            text: session.remoteSummary,
                            color: session.remoteUsedThisBoot ? ConsoleTheme.amber : ConsoleTheme.violet
                        )
                    }
                    Text("在 SpringBoard 进程内执行悬浮图标、快捷球、日期组件、屏幕装饰与字体卡片。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if session.remoteUsedThisBoot {
                Text("RemoteCall 是启动周期级的：本次已经使用，重新启动设备后可再次部署。")
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(
                title: session.remoteUsedThisBoot ? "查看说明" : "打开桌面效果",
                icon: "sparkles",
                style: .secondary
            ) {
                selectedTab = .springboard
            }
        }
        .consoleCard()
    }

    private var worseQueryAccessCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "folder.fill",
                                colors: [ConsoleTheme.amber, Color(red: 0.95, green: 0.40, blue: 0.33)],
                                size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("worse_query 容器")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Spacer(minLength: 6)
                        ConsoleStatusPill(
                            text: worseQuery.ready ? "就绪" : "不可用",
                            color: worseQuery.ready ? ConsoleTheme.accent : ConsoleTheme.amber
                        )
                    }
                    Text("通过 App Group 容器查询取得 sandbox extension，浏览 App 数据与其他容器。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(worseQuery.ready ? "APP GROUP  \(worseQuery.group ?? "?")" : worseQuery.statusDetail)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(worseQuery.ready ? ConsoleTheme.accent.opacity(0.9) : ConsoleTheme.amber)
                .fixedSize(horizontal: false, vertical: true)
            ConsoleActionButton(
                title: worseQuery.ready ? "打开容器浏览器" : "查看原因",
                icon: "folder.badge.gearshape",
                style: .secondary
            ) {
                selectedTab = .containers
            }
        }
        .consoleCard()
    }

    private var boundaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "scope")
                    .foregroundStyle(ConsoleTheme.accent)
                Text("这个版本的范围")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ConsoleTheme.text)
            }
            Text("内核读写 + SpringBoard RemoteCall + worse_query 容器访问。没有引入系统级字体/Liquid Glass 写入、launchd 级修改、全盘 root 文件系统，也没有新增 RemoteCall 粒子脚本。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("在“设置 → 能力边界”中可以看到逐项说明。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
        }
        .consoleCard()
    }
}

func hex(_ value: UInt64) -> String {
    String(format: "0x%016llx", value)
}

// MARK: - Settings / capability matrix

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: ConsoleSession
    @EnvironmentObject private var worseQuery: WorseQueryStore

    private let available: [(String, String)] = [
        ("内核读写", "Terminus ANE 后端；可做 kASLR 解析、内核只读内存查看，也是终端内 RemoteCall 的基础。"),
        ("SpringBoard RemoteCall", "悬浮图标、快捷球、动态日期、屏幕装饰、字体卡片。每次启动周期只能部署一次。"),
        ("worse_query 容器访问", "在 App Group 签名条件下访问容器。本机 iOS 27.0.1 实测：App Group 与 Data/System 可用；App 容器、SystemGroup、PluginKit、InternalDaemon 会返回 -6。"),
        ("MobileGestalt", "在 worse_query 可访问的前提下读取/尝试修改 MobileGestalt 缓存。属于实验性操作。")
    ]

    private let unavailable: [(String, String)] = [
        ("全局字体替换 / Liquid Glass", "需要写系统字体文件或 GlobalPreferences；超出 worse_query 与当前 RemoteCall 脚本范围。"),
        ("OTA / 屏幕使用时间", "需要写 launchd / 偏好文件并影响 daemon，当前能力做不到。"),
        ("3 App 限制解除", "需要修改 App Bundle 的 xattr 或 installd 状态。"),
        ("全盘文件系统 / root", "worse_query 只覆盖特定容器与系统数据，不等于 root 文件系统。"),
        ("应用解密 / JIT", "需要额外的任务内存、调试接口或新的 RemoteCall 脚本，当前版本未包含。"),
        ("3D 降雪等更多粒子效果", "需要继续扩展 Terminus Duo RemoteCall 的 SpringBoard 脚本；当前内置的是 Terminus Demo 已有的 5 个效果。")
    ]

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ConsoleSheetHeader(
                        eyebrow: "TERMINUS CONSOLE",
                        title: "能力与设置",
                        subtitle: "本 App 只组装 Terminus 与 worse_query 已经提供的能力。",
                        close: { dismiss() }
                    )
                    deviceCard
                    signatureCard
                    scopeCard
                    aboutCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleSectionTitle(text: "DEVICE")
            ConsoleInfoRow(label: "机型", value: ConsoleDeviceInfo.machine)
            ConsoleInfoRow(label: "系统", value: "iOS \(ConsoleDeviceInfo.osVersion) (\(ConsoleDeviceInfo.osBuild))")
            ConsoleInfoRow(label: "启动周期", value: ConsoleDeviceInfo.bootUUID)
            ConsoleInfoRow(label: "应用", value: appVersion)
        }
        .consoleCard()
    }

    private var signatureCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleSectionTitle(text: "SIGNING / ACCESS")
            HStack {
                Text("worse_query")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ConsoleTheme.text)
                Spacer()
                ConsoleStatusPill(text: worseQuery.ready ? "可用" : "不可用",
                                  color: worseQuery.ready ? ConsoleTheme.accent : ConsoleTheme.amber)
            }
            Text(worseQuery.statusDetail.isEmpty ? "未检测到 App Group。" : worseQuery.statusDetail)
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !worseQuery.groups.isEmpty {
                Text(worseQuery.groups.joined(separator: "\n"))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.accent.opacity(0.9))
                    .textSelection(.enabled)
            }
            Text("worse_query 必须使用带 com.apple.security.application-groups 的签名。构建时使用的 group 标识和最终 App 的签名描述文件必须一致。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private var scopeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleSectionTitle(text: "CAPABILITY MATRIX")
            Text("这个 App 已经包含")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ConsoleTheme.accent)
            ForEach(available.indices, id: \.self) { index in
                let item = available[index]
                capabilityRow(title: item.0, detail: item.1,
                              color: ConsoleTheme.accent,
                              icon: "checkmark.circle.fill")
            }
            Divider().overlay(ConsoleTheme.stroke).padding(.vertical, 2)
            Text("当前版本未包含 / 需要其他原语")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ConsoleTheme.amber)
            ForEach(unavailable.indices, id: \.self) { index in
                let item = unavailable[index]
                capabilityRow(title: item.0, detail: item.1,
                              color: ConsoleTheme.amber,
                              icon: "minus.circle")
            }
        }
        .consoleCard()
    }

    private func capabilityRow(title: String, detail: String,
                               color: Color, icon: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ConsoleTheme.text)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(ConsoleTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            ConsoleSectionTitle(text: "ABOUT")
            ConsoleInfoRow(label: "版本", value: appVersion)
            Text("Terminus Console 基于 Terminus Demo 的 Terminus 内核与 Duo RemoteCall 代码，并整合 worse_query（Copyright Taj C，GPLv3）。本 App 与其对应源码按 GPLv3 发布。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("没有使用 Lara 的代码或界面。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
        }
        .consoleCard()
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
