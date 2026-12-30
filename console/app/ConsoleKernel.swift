import SwiftUI
import UIKit
import Combine

struct KernelView: View {
    @EnvironmentObject private var session: ConsoleSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ConsolePageHeader(
                    eyebrow: "KERNEL / TERMINUS",
                    title: "内核",
                    subtitle: "Terminus ANE 完整内核读写与只读内存检查。"
                )
                switch session.kernel {
                case .idle:
                    startContent(error: session.kernelError)
                case .failed(let message):
                    startContent(error: message)
                case .running:
                    runningContent
                case .ready(let info):
                    KernelReadyContent(info: info)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private func startContent(error: String) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "memorychip",
                                colors: [ConsoleTheme.accent, Color(red: 0.10, green: 0.46, blue: 0.55)],
                                size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text("内核读写尚未启动")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(ConsoleTheme.text)
                    Text("KRW 仅用于只读内存检查与 Terminus 的 RemoteCall 前置初始化；本版本不提供 root 文件系统或内核写入 UI。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !error.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(ConsoleTheme.danger)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.danger)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if session.remoteUsedThisBoot {
                Text("本次启动周期已经运行过 RemoteCall。内核读写也依赖相同的 Terminus 会话状态，重启设备后可重新初始化。")
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(
                title: session.remoteUsedThisBoot ? "需要重启" : "初始化内核读写",
                icon: "bolt.fill",
                style: .primary,
                enabled: !session.remoteUsedThisBoot
            ) {
                session.startKernel()
            }
            Text("首次初始化会从 Apple 固件 CDN 下载当前设备的精确 kernelcache 并缓存到 App 的 Caches 目录，需要联网。KASLR 解析与 ANE 会话可能需要数十秒，请保持 App 在前台。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private var runningContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ProgressView()
                    .tint(ConsoleTheme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("正在初始化内核读写")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(ConsoleTheme.text)
                    Text("解析 kernelcache、建立 KASLR 与 ANE 传输…")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                }
            }
            HStack(spacing: 8) {
                KernelStep(label: "KERNELCACHE")
                KernelStep(label: "KASLR")
                KernelStep(label: "ANE/DUO")
            }
            Text("请保持 App 在前台。首次运行下载 kernelcache 时可能更久；若失败，重启设备后重试。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }
}

struct KernelStep: View {
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(ConsoleTheme.accent)
                .frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(ConsoleTheme.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Capsule().fill(ConsoleTheme.surface))
    }
}

// MARK: - Ready state

struct KernelReadyContent: View {
    let info: ConsoleKernelInfo

    @State private var address: String
    @State private var readSize: Int = 64
    @State private var hexDump: String = ""
    @State private var readError: String = ""
    @State private var isReading: Bool = false
    @State private var showLog: Bool = false

    @State private var cpu: Double = 0
    @State private var cpuCount: UInt64 = 0
    @State private var memoryUsed: UInt64 = 0
    @State private var memoryTotal: UInt64 = 0
    @State private var load1: Double = 0
    @State private var load5: Double = 0
    @State private var load15: Double = 0
    @State private var batteryLevel: Float = -1
    @State private var batteryState: UIDevice.BatteryState = .unknown
    @State private var thermalState: ProcessInfo.ThermalState = .nominal

    private let sizes = [8, 16, 32, 64, 128, 256]

    init(info: ConsoleKernelInfo) {
        self.info = info
        _address = State(initialValue: String(format: "0x%016llx", info.base))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            statusCard
            statsCard
            inspectorCard
            realtimeCard
            logCard
        }
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            sample()
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            sample()
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "checkmark.shield.fill",
                                colors: [ConsoleTheme.accent, Color(red: 0.10, green: 0.46, blue: 0.55)],
                                size: 48)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("内核读写已就绪")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Spacer(minLength: 6)
                        ConsoleStatusPill(text: "KRW", color: ConsoleTheme.accent)
                    }
                    Text("只读检查工具已打开；不提供任意写内核或系统文件写入。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 10) {
                KernelMetricTile(title: "KERNEL BASE",
                                 value: hex(info.base),
                                 icon: "scope")
                KernelMetricTile(title: "KASLR SLIDE",
                                 value: hex(info.slide),
                                 icon: "arrow.left.and.right")
            }
        }
        .consoleCard()
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleSectionTitle(text: "CAPABILITIES")
            ConsoleInfoRow(label: "可读范围",
                           value: "\(hex(info.readableBase)) .. +\(hex(info.readableSize))")
            ConsoleInfoRow(label: "能力位", value: hex(info.capabilities))
            ConsoleInfoRow(label: "读取粒度",
                           value: "\(info.readSize) B · guard \(info.sourceGuardSize) B")
            ConsoleInfoRow(label: "Bulk 窗口", value: "\(info.bulkWindowSize) B")
            if info.scratchBase != 0 {
                ConsoleInfoRow(label: "Scratch",
                               value: "\(hex(info.scratchBase)) (\(info.scratchSize) B)")
            }
        }
        .consoleCard()
    }

    private var inspectorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleSectionTitle(text: "MEMORY INSPECTOR")
            TextField("0xfffffff00700c000", text: $address)
                .font(.system(size: 14, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ConsoleTheme.surfaceStrong)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(sizes, id: \.self) { size in
                        Button {
                            readSize = size
                        } label: {
                            Text("\(size) B")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(readSize == size ? Color(red: 0.02, green: 0.04, blue: 0.07) : ConsoleTheme.secondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(readSize == size ? ConsoleTheme.accent : ConsoleTheme.surface)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            ConsoleActionButton(
                title: isReading ? "读取中…" : "只读查看内核内存",
                icon: "doc.text.magnifyingglass",
                style: .secondary,
                busy: isReading
            ) {
                readMemory()
            }

            if !readError.isEmpty {
                Text(readError)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !hexDump.isEmpty {
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(hexDump)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(ConsoleTheme.accent.opacity(0.92))
                        .textSelection(.enabled)
                        .padding(12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.32))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
            }
        }
        .consoleCard()
    }

    private var realtimeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleSectionTitle(text: "LIVE SYSTEM")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)],
                      spacing: 10) {
                KernelMetricTile(title: "CPU",
                                 value: String(format: "%.1f%%", cpu),
                                 subtitle: "\(cpuCount) 核",
                                 icon: "cpu")
                KernelMetricTile(title: "内存",
                                 value: ByteCountFormatter.string(fromByteCount: Int64(memoryUsed), countStyle: .memory),
                                 subtitle: "总 \(ByteCountFormatter.string(fromByteCount: Int64(memoryTotal), countStyle: .memory))",
                                 icon: "memorychip")
                KernelMetricTile(title: "电池",
                                 value: batteryText,
                                 subtitle: batteryStateText,
                                 icon: "battery.75")
                KernelMetricTile(title: "热状态",
                                 value: thermalText,
                                 subtitle: "Load \(String(format: "%.2f", load1))",
                                 icon: "thermometer.medium")
            }
        }
        .consoleCard()
    }

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showLog.toggle()
                }
            } label: {
                HStack {
                    ConsoleSectionTitle(text: "INIT LOG")
                    Spacer()
                    Image(systemName: showLog ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ConsoleTheme.tertiary)
                }
            }
            .buttonStyle(.plain)
            if showLog {
                ScrollView {
                    Text(info.log.isEmpty ? "（无日志）" : info.log)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(ConsoleTheme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 190)
            }
        }
        .consoleCard()
    }

    private var batteryText: String {
        guard batteryLevel >= 0 else { return "—" }
        return String(format: "%.0f%%", batteryLevel * 100)
    }

    private var batteryStateText: String {
        switch batteryState {
        case .charging: return "充电中"
        case .full: return "已充满"
        case .unplugged: return "使用电池"
        case .unknown: return "未知"
        @unknown default: return "未知"
        }
    }

    private var thermalText: String {
        switch thermalState {
        case .nominal: return "正常"
        case .fair: return "略热"
        case .serious: return "偏热"
        case .critical: return "过热"
        @unknown default: return "未知"
        }
    }

    private func sample() {
        if let info = DemoRealtimeSample() {
            cpu = (info["cpu"] as? NSNumber)?.doubleValue ?? 0
            cpuCount = (info["cpuCount"] as? NSNumber)?.uint64Value ?? 0
            memoryUsed = (info["memoryUsed"] as? NSNumber)?.uint64Value ?? 0
            memoryTotal = (info["memoryTotal"] as? NSNumber)?.uint64Value ?? 0
            load1 = (info["load1"] as? NSNumber)?.doubleValue ?? 0
            load5 = (info["load5"] as? NSNumber)?.doubleValue ?? 0
            load15 = (info["load15"] as? NSNumber)?.doubleValue ?? 0
        }
        batteryLevel = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
        thermalState = ProcessInfo.processInfo.thermalState
    }

    private func readMemory() {
        guard !isReading else { return }
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let hexString = trimmed.lowercased().hasPrefix("0x")
            ? String(trimmed.dropFirst(2))
            : trimmed
        guard let addressValue = UInt64(hexString, radix: 16) else {
            readError = "地址格式不正确，请输入十六进制内核地址。"
            hexDump = ""
            return
        }
        isReading = true
        readError = ""
        DispatchQueue.global(qos: .userInitiated).async {
            let result = DemoKernelReadBytes(addressValue, UInt(readSize))
            let lastError = DemoLastError() ?? ""
            DispatchQueue.main.async {
                isReading = false
                if let result {
                    hexDump = Self.format(data: result, base: addressValue)
                } else {
                    hexDump = ""
                    readError = lastError.isEmpty ? "内核内存读取失败" : lastError
                }
            }
        }
    }

    private static func format(data: Data, base: UInt64) -> String {
        let bytes = [UInt8](data)
        var lines: [String] = []
        for offset in stride(from: 0, to: bytes.count, by: 16) {
            let upper = min(offset + 16, bytes.count)
            let chunk = bytes[offset..<upper]
                .map { String(format: "%02x", $0) }
                .joined(separator: " ")
            lines.append(String(format: "%016llx  %@", base + UInt64(offset), chunk))
        }
        return lines.joined(separator: "\n")
    }
}

struct KernelMetricTile: View {
    let title: String
    let value: String
    var subtitle: String? = nil
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(ConsoleTheme.accent)
                Text(title)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(ConsoleTheme.tertiary)
            }
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(ConsoleTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(ConsoleTheme.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(ConsoleTheme.surfaceStrong)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(ConsoleTheme.stroke, lineWidth: 1)
        )
    }
}
