import SwiftUI
import UIKit
import Combine

struct NativeKernelView: View {
    @EnvironmentObject private var session: ConsoleSession

    var body: some View {
        List {
            switch session.kernel {
            case .idle:
                startSections(error: session.kernelError)
            case .failed(let message):
                startSections(error: message)
            case .running:
                runningSections
            case .ready(let info):
                readySections(info)
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("内核")
    }

    @ViewBuilder
    private func startSections(error: String) -> some View {
        Section {
            if session.remoteUsedThisBoot {
                Text("本次启动周期已使用 RemoteCall，需要重启后才能初始化内核。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !error.isEmpty {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Button("初始化内核") {
                session.startKernel()
            }
            .disabled(session.remoteUsedThisBoot || session.kernelRunning)
        } header: {
            Text("内核读写")
        } footer: {
            Text("首次初始化会从 Apple 固件 CDN 下载当前系统的精确 kernelcache，需要联网。")
        }
    }

    @ViewBuilder
    private var runningSections: some View {
        Section {
            HStack(spacing: 12) {
                ProgressView()
                Text("正在初始化内核读写")
            }
        } footer: {
            Text("解析 kernelcache、KASLR 与 ANE 传输；请保持 App 在前台。")
        }
    }

    @ViewBuilder
    private func readySections(_ info: ConsoleKernelInfo) -> some View {
        Section {
            LabeledContent("状态", value: "已就绪")
            valueRow("内核基址", hex(info.base))
            valueRow("KASLR 偏移", hex(info.slide))
        } footer: {
            Text("只读内存查看；不提供内核写入界面。")
        }

        Section("能力") {
            valueRow("可读范围",
                     "\(hex(info.readableBase)) .. +\(hex(info.readableSize))")
            valueRow("能力位", hex(info.capabilities))
            valueRow("读取粒度",
                     "\(info.readSize) B · guard \(info.sourceGuardSize) B")
            valueRow("Bulk 窗口", "\(info.bulkWindowSize) B")
            if info.scratchBase != 0 {
                valueRow("Scratch", "\(hex(info.scratchBase)) (\(info.scratchSize) B)")
            }
        }

        Section("工具") {
            NavigationLink {
                NativeMemoryInspectorView(info: info)
            } label: {
                Text("只读内存查看")
            }
            NavigationLink {
                NativeKernelLogView(log: info.log)
            } label: {
                Text("初始化日志")
            }
        }

        Section("实时") {
            NativeKernelMetricsView()
        }
    }

    private func valueRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
        }
        .padding(.vertical, 1)
    }
}

struct NativeMemoryInspectorView: View {
    let info: ConsoleKernelInfo

    @State private var address: String
    @State private var readSize = 64
    @State private var hexDump = ""
    @State private var readError = ""
    @State private var isReading = false

    private let sizes = [8, 16, 32, 64, 128, 256]

    init(info: ConsoleKernelInfo) {
        self.info = info
        _address = State(initialValue: String(format: "0x%016llx", info.base))
    }

    var body: some View {
        Form {
            Section("地址") {
                TextField("0x0000000000000000", text: $address)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Section("长度") {
                Picker("字节数", selection: $readSize) {
                    ForEach(sizes, id: \.self) { size in
                        Text("\(size) B").tag(size)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Section {
                Button(isReading ? "读取中…" : "读取") {
                    readMemory()
                }
                .disabled(isReading)
                if !readError.isEmpty {
                    Text(readError)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            if !hexDump.isEmpty {
                Section("结果") {
                    ScrollView(.horizontal) {
                        Text(hexDump)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(.vertical, 4)
                    }
                }
            }
        }
        .nativeListBackground()
        .navigationTitle("只读内存查看")
        .navigationBarTitleDisplayMode(.inline)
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

struct NativeKernelMetricsView: View {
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

    var body: some View {
        Group {
            metricRow("CPU",
                      String(format: "%.1f%% · %llu 核", cpu, cpuCount))
            metricRow("内存",
                      "\(memoryText(memoryUsed)) / \(memoryText(memoryTotal))")
            metricRow("电池", "\(batteryText) · \(batteryStateText)")
            metricRow("热状态", thermalText)
            metricRow("负载",
                      String(format: "%.2f / %.2f / %.2f",
                             load1, load5, load15))
        }
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            sample()
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            sample()
        }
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

    private func memoryText(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .memory)
    }

    private func metricRow(_ title: String, _ value: String) -> some View {
        LabeledContent(title) {
            Text(value)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(.primary)
                .monospacedDigit()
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
}

struct NativeKernelLogView: View {
    let log: String

    var body: some View {
        ScrollView {
            Text(log.isEmpty ? "（无日志）" : log)
                .font(.system(.caption2, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
        .nativeListBackground()
        .navigationTitle("初始化日志")
        .navigationBarTitleDisplayMode(.inline)
    }
}
