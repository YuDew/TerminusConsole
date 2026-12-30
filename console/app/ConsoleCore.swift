import SwiftUI
import UIKit
import Combine
import Darwin

// MARK: - Device / boot helpers

enum ConsoleDeviceInfo {
    static let machine: String = sysctlString("hw.machine") ?? "?"
    static let osVersion: String = UIDevice.current.systemVersion
    static let osBuild: String = sysctlString("kern.osversion") ?? "?"
    /// `kern.bootsessionuuid` is withheld from third-party apps on this build,
    /// so use the exact `kern.boottime` tuple the Terminus engine uses as its
    /// boot-scoped cache key.
    static let bootUUID: String = bootTimeKey()

    static var summary: String {
        "\(machine) · iOS \(osVersion) (\(osBuild))"
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else {
            return nil
        }
        return String(cString: buffer)
    }

    private static func bootTimeKey() -> String {
        var bootTime = timeval()
        var size = MemoryLayout<timeval>.size
        if sysctlbyname("kern.boottime", &bootTime, &size, nil, 0) == 0,
           bootTime.tv_sec > 0 {
            return String(format: "bt-%lld-%06d",
                          Int64(bootTime.tv_sec), Int32(bootTime.tv_usec))
        }
        return sysctlString("kern.bootsessionuuid") ?? "unknown-boot"
    }
}

// MARK: - Kernel

struct ConsoleKernelInfo {
    let slide: UInt64
    let base: UInt64
    let readableBase: UInt64
    let readableSize: UInt64
    let capabilities: UInt64
    let readSize: UInt64
    let sourceGuardSize: UInt64
    let bulkWindowSize: UInt64
    let scratchBase: UInt64
    let scratchSize: UInt64
    let log: String

    init?(_ dict: [String: Any]) {
        guard (dict["base"] as? NSNumber)?.uint64Value != nil else {
            return nil
        }
        func u(_ key: String) -> UInt64 {
            (dict[key] as? NSNumber)?.uint64Value ?? 0
        }
        slide = u("slide")
        base = u("base")
        readableBase = u("readableBase")
        readableSize = u("readableSize")
        capabilities = u("capabilities")
        readSize = u("readSize")
        sourceGuardSize = u("sourceGuardSize")
        bulkWindowSize = u("bulkWindowSize")
        scratchBase = u("scratchBase")
        scratchSize = u("scratchSize")
        log = dict["log"] as? String ?? ""
    }
}

enum ConsoleKernelState {
    case idle
    case running
    case ready(ConsoleKernelInfo)
    case failed(String)
}

// MARK: - RemoteCall features

enum ConsoleFeatureOptions: Equatable {
    case glyph
    case quickBall
    case clock
    case decoration
    case fontCard
}

struct ConsoleSpringFeature: Identifiable {
    let module: Int
    let title: String
    let subtitle: String
    let detail: String
    let limitation: String
    let icon: String
    let colors: [Color]
    let options: ConsoleFeatureOptions

    var id: Int { module }

    static let all: [ConsoleSpringFeature] = [
        ConsoleSpringFeature(
            module: 0,
            title: "悬浮图标",
            subtitle: "在桌面上自动移动的图标",
            detail: "在 SpringBoard 上放置一个悬浮图标，图标会持续播放自动移动动画。可以选择内置图标。",
            limitation: "悬浮窗不拦截触摸；每个启动周期只能部署一次。",
            icon: "sparkles",
            colors: [.pink, .purple],
            options: .glyph
        ),
        ConsoleSpringFeature(
            module: 1,
            title: "快捷球",
            subtitle: "锁屏与重启桌面按钮",
            detail: "在桌面右侧放置两个可点击按钮：锁屏、重启桌面。按钮 target-action 在 SpringBoard 进程内执行。",
            limitation: "按钮位于 SpringBoard 层；是否覆盖其他 App 取决于系统窗口层级。",
            icon: "circle.circle.fill",
            colors: [.orange, .red],
            options: .quickBall
        ),
        ConsoleSpringFeature(
            module: 2,
            title: "动态日期",
            subtitle: "复用原生锁屏日期控制器",
            detail: "在桌面显示 SpringBoard 自带的日期时间控制器，随系统分钟刷新机制自动更新。",
            limitation: "复用私有 SpringBoardFoundation 控制器；系统界面大改后可能需要重新适配。",
            icon: "clock.badge",
            colors: [.blue, .cyan],
            options: .clock
        ),
        ConsoleSpringFeature(
            module: 4,
            title: "屏幕装饰",
            subtitle: "极光 / 樱花透明边框",
            detail: "在桌面叠加透明渐变边框与星点装饰，中央保持透明。支持极光、樱花两套预设。",
            limitation: "只是叠加层，不修改系统壁纸，也不拦截触摸。",
            icon: "sparkles.rectangle.stack",
            colors: [.purple, .indigo],
            options: .decoration
        ),
        ConsoleSpringFeature(
            module: 6,
            title: "字体卡片",
            subtitle: "自定义文字与强调色",
            detail: "在桌面上放置自定义字体卡片，并可给 SpringBoard 窗口设置强调色。",
            limitation: "字体只作用于悬浮卡片；当前能力并不做系统级字体文件替换。",
            icon: "textformat",
            colors: [.yellow, .orange],
            options: .fontCard
        )
    ]
}

// MARK: - Catalogs

struct ConsoleImageOption: Identifiable {
    let id: Int
    let title: String
    let image: UIImage?
}

enum ConsoleAssets {
    static func root(_ name: String) -> UIImage? {
        guard let path = Bundle.main.path(forResource: name, ofType: "png") else {
            return nil
        }
        return UIImage(contentsOfFile: path)
    }

    static func plugin(_ name: String) -> UIImage? {
        guard let path = Bundle.main.path(forResource: name, ofType: "png",
                                          inDirectory: "plugins") else {
            return nil
        }
        return UIImage(contentsOfFile: path)
    }

    static let overlayOptions: [ConsoleImageOption] = [
        ConsoleImageOption(id: 0, title: "默认", image: root("revealer_squircle")),
        ConsoleImageOption(id: 1, title: "爱心", image: plugin("icon_heart")),
        ConsoleImageOption(id: 2, title: "星星", image: plugin("icon_star")),
        ConsoleImageOption(id: 3, title: "闪光", image: plugin("icon_sparkle")),
        ConsoleImageOption(id: 4, title: "月亮", image: plugin("icon_moon"))
    ]

    static let decorationOptions: [ConsoleImageOption] = [
        ConsoleImageOption(id: 0, title: "极光", image: plugin("deco_aurora")),
        ConsoleImageOption(id: 1, title: "樱花", image: plugin("deco_sakura"))
    ]
}

struct ConsoleAccent: Identifiable {
    let id: Int
    let title: String
    let color: Color
}

extension ConsoleAccent {
    static let all: [ConsoleAccent] = [
        ConsoleAccent(id: 0, title: "白", color: .white),
        ConsoleAccent(id: 1, title: "粉", color: .pink),
        ConsoleAccent(id: 2, title: "紫", color: .purple),
        ConsoleAccent(id: 3, title: "蓝", color: .blue),
        ConsoleAccent(id: 4, title: "青", color: .teal),
        ConsoleAccent(id: 5, title: "橙", color: .orange),
        ConsoleAccent(id: 6, title: "黄", color: .yellow)
    ]
}

struct ConsoleFontOption: Identifiable {
    let id: String
    let title: String
}

enum ConsoleFontCatalog {
    static let all: [ConsoleFontOption] = [
        ConsoleFontOption(id: "PingFangSC-Semibold", title: "苹方 · 粗"),
        ConsoleFontOption(id: "PingFangSC-Regular", title: "苹方"),
        ConsoleFontOption(id: "STSongti-SC-Regular", title: "宋体"),
        ConsoleFontOption(id: "STKaitiSC-Regular", title: "楷体"),
        ConsoleFontOption(id: "SnellRoundhand-Bold", title: "手写英文"),
        ConsoleFontOption(id: "MarkerFelt-Wide", title: "童趣"),
        ConsoleFontOption(id: "AmericanTypewriter-Bold", title: "复古打字机"),
        ConsoleFontOption(id: "Didot-Bold", title: "时尚衬线"),
        ConsoleFontOption(id: "Menlo-Bold", title: "等宽")
    ]

    static let available: [ConsoleFontOption] = all.filter {
        UIFont(name: $0.id, size: 16) != nil
    }
}

// MARK: - Session

final class ConsoleSession: ObservableObject {
    @Published var kernel: ConsoleKernelState = .idle
    @Published var kernelError: String = ""
    @Published var kernelLog: String = ""
    @Published var remoteUsedThisBoot: Bool
    @Published var remoteRunning: Bool = false
    @Published var remotePhaseRaw: Int = 0
    @Published var remoteError: String = ""
    @Published var remoteSucceeded: Bool = false
    @Published var kernelWasStartedThisProcess: Bool = false

    private let remoteBootKey = "TerminusDemoRemoteBootUUID"

    init() {
        let current = ConsoleDeviceInfo.bootUUID
        if let stored = UserDefaults.standard.string(forKey: remoteBootKey),
           stored == current {
            remoteUsedThisBoot = true
        } else {
            UserDefaults.standard.removeObject(forKey: remoteBootKey)
            remoteUsedThisBoot = false
        }
    }

    var kernelReady: Bool {
        if case .ready = kernel { return true }
        return false
    }

    var kernelRunning: Bool {
        if case .running = kernel { return true }
        return false
    }

    var kernelSummary: String {
        switch kernel {
        case .idle:
            return remoteUsedThisBoot ? "需要重启后初始化" : "尚未初始化"
        case .running:
            return "正在初始化…"
        case .ready:
            return "已就绪"
        case .failed:
            return "初始化失败"
        }
    }

    var remoteSummary: String {
        if remoteRunning { return "正在部署…" }
        return remoteUsedThisBoot ? "本次启动已使用" : "可用"
    }

    func markRemoteUsed() {
        UserDefaults.standard.set(ConsoleDeviceInfo.bootUUID, forKey: remoteBootKey)
        remoteUsedThisBoot = true
    }

    func startKernel() {
        guard !remoteUsedThisBoot else {
            kernelError = "本次启动周期已使用过 RemoteCall。请重启设备后再初始化内核。"
            return
        }
        if case .running = kernel { return }
        if case .ready = kernel { return }

        kernelError = ""
        kernelLog = ""
        kernel = .running
        kernelWasStartedThisProcess = true
        UIApplication.shared.isIdleTimerDisabled = true

        DispatchQueue.global(qos: .userInitiated).async {
            let result = DemoKernelStart()
            let lastError = DemoLastError() ?? ""
            DispatchQueue.main.async {
                UIApplication.shared.isIdleTimerDisabled = false
                if let result, let info = ConsoleKernelInfo(result) {
                    self.kernel = .ready(info)
                    self.kernelLog = info.log
                } else {
                    let message = lastError.isEmpty ? "内核初始化失败" : lastError
                    self.kernel = .failed(message)
                    self.kernelError = message
                }
            }
        }
    }

    func runRemote(_ feature: ConsoleSpringFeature,
                   option: Int,
                   accent: Int,
                   text: String?,
                   fontName: String?) {
        guard !remoteUsedThisBoot else {
            remoteError = "本次启动周期已使用过 RemoteCall。请重启设备后再试。"
            return
        }
        guard !remoteRunning else { return }

        markRemoteUsed()
        remoteRunning = true
        remotePhaseRaw = 1
        remoteError = ""
        UIApplication.shared.isIdleTimerDisabled = true

        let moduleText = feature.options == .fontCard ? text : nil
        let moduleFont = feature.options == .fontCard ? fontName : nil
        RemoteCallRunModule(feature.module, option, accent, moduleText,
                            moduleFont) { phase in
            let raw = Int(phase.rawValue)
            DispatchQueue.main.async {
                self.remotePhaseRaw = raw
                switch raw {
                case 5:
                    self.remoteRunning = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        UIApplication.shared.perform(
                            NSSelectorFromString("suspend"))
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            exit(0)
                        }
                    }
                case 6:
                    self.remoteRunning = false
                    UIApplication.shared.isIdleTimerDisabled = false
                    self.remoteError = "RemoteCall 未能完成，请重启设备后再试。"
                default:
                    break
                }
            }
        }
    }

    static func remotePhaseText(_ raw: Int) -> String {
        switch raw {
        case 1: return "解析 KASLR 偏移"
        case 2: return "运行内核漏洞"
        case 3: return "定位 SpringBoard"
        case 4: return "建立 RemoteCall（1/3）"
        case 7: return "建立 RemoteCall（2/3）"
        case 8: return "建立 RemoteCall（3/3）"
        case 5: return "已应用，正在返回桌面"
        case 6: return "部署失败"
        default: return ""
        }
    }
}
