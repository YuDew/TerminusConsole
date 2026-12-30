import SwiftUI
import UIKit
import Foundation
import Darwin

// MARK: - worse_query access

enum WorseQueryError: LocalizedError {
    case notReady
    case query(Int)
    case message(String)

    var errorDescription: String? {
        switch self {
        case .notReady:
            return "没有可用的 App Group 容器，无法使用 worse_query。"
        case .query(let code):
            switch code {
            case -1: return "无法取得 App Group 容器（-1）"
            case -2: return "无法解析 containermanagerd 的函数（-2）"
            case -3: return "无法创建容器查询（-3）"
            case -4: return "无法在 App Group 中创建临时符号链接（-4）"
            case -5: return "查询被 containermanagerd 拒绝（-5）"
            case -6: return "内核拒绝签发 sandbox extension（-6）"
            case -255: return "目标路径不存在或不在 worse_query 可访问范围内（-255）"
            default: return "worse_query 失败（\(code)）"
            }
        case .message(let message):
            return message
        }
    }
}

enum WorseQueryProbeState {
    case untested
    case testing
    case working(Int)
    case failed(String)
}

struct WorseQueryRoot: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let path: String
    let icon: String
    let colors: [Color]
}

struct WQEntry: Identifiable {
    let name: String
    let path: String
    let isDirectory: Bool
    let size: Int64?
    let modified: Date?
    let identifier: String?

    var id: String { path }
    var displayName: String { identifier ?? name }
}

struct WQPathTarget: Identifiable {
    let path: String
    let title: String
    var id: String { path }
}

enum ContainerSheet: Identifiable {
    case browser(WQPathTarget)
    case mobileGestalt

    var id: String {
        switch self {
        case .browser(let target): return "browser:\(target.path)"
        case .mobileGestalt: return "mobilegestalt"
        }
    }
}

final class WorseQueryStore: ObservableObject {
    static let mobileGestaltPath =
        "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.mobilegestaltcache/Library/Caches/com.apple.MobileGestalt.plist"

    @Published private(set) var ready = false
    @Published private(set) var group: String?
    @Published private(set) var groups: [String] = []
    @Published private(set) var statusDetail = "正在检测 App Group…"
    @Published private(set) var isProbing = false
    @Published var probes: [String: WorseQueryProbeState] = [:]

    let appGroupCandidates = ["group.com.cheng.terminus.console"]

    let roots: [WorseQueryRoot] = [
        WorseQueryRoot(
            id: "apps",
            title: "应用数据",
            subtitle: "App 容器",
            path: "/private/var/mobile/Containers/Data/Application",
            icon: "square.stack.3d.up.fill",
            colors: [.blue, .cyan]
        ),
        WorseQueryRoot(
            id: "groups",
            title: "App Groups",
            subtitle: "共享容器",
            path: "/private/var/mobile/Containers/Shared/AppGroup",
            icon: "person.2.fill",
            colors: [.purple, .pink]
        ),
        WorseQueryRoot(
            id: "systemgroups",
            title: "系统组",
            subtitle: "Shared/SystemGroup",
            path: "/private/var/containers/Shared/SystemGroup",
            icon: "gearshape.2.fill",
            colors: [.orange, .yellow]
        ),
        WorseQueryRoot(
            id: "systemdata",
            title: "系统数据",
            subtitle: "Data/System",
            path: "/private/var/containers/Data/System",
            icon: "externaldrive.fill",
            colors: [.teal, .mint]
        ),
        WorseQueryRoot(
            id: "plugins",
            title: "插件数据",
            subtitle: "PluginKitPlugin",
            path: "/private/var/mobile/Containers/Data/PluginKitPlugin",
            icon: "puzzlepiece.extension.fill",
            colors: [.indigo, .purple]
        ),
        WorseQueryRoot(
            id: "daemons",
            title: "后台守护进程",
            subtitle: "InternalDaemon",
            path: "/private/var/mobile/Containers/Data/InternalDaemon",
            icon: "bolt.circle.fill",
            colors: [.gray, .blue]
        )
    ]

    init() {
        refresh()
    }

    func refresh() {
        var usable: [String] = []
        for candidate in appGroupCandidates {
            if let url = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: candidate
            ) {
                usable.append(candidate)
                _ = url
            }
        }
        groups = usable
        if let first = usable.first {
            group = first
            ready = true
            statusDetail = "App Group \(first) 可用"
        } else {
            group = nil
            ready = false
            statusDetail = "当前签名没有可用的 App Group。请用带 com.apple.security.application-groups 的签名描述文件重新安装。"
        }
    }

    func withAccess<T>(to path: String, create: Bool = false,
                       _ body: (URL) throws -> T) throws -> T {
        guard ready, let group else {
            throw WorseQueryError.notReady
        }
        let altFlags =
            ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26 &&
            path.contains("/var/mobile/Containers/Shared/AppGroup")
        let handle = worse_query(path, group, altFlags, create)
        guard handle >= 0 else {
            throw WorseQueryError.query(Int(handle))
        }
        defer { worse_query_release(handle) }
        return try body(URL(fileURLWithPath: path))
    }

    func list(path: String) throws -> [WQEntry] {
        try withAccess(to: path) { url in
            let keys: [URLResourceKey] = [
                .isDirectoryKey,
                .fileSizeKey,
                .contentModificationDateKey
            ]
            let urls = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: keys,
                options: []
            )
            var entries: [WQEntry] = []
            for child in urls {
                let name = child.lastPathComponent
                if name == ".DS_Store" { continue }
                let values = try? child.resourceValues(forKeys: Set(keys))
                let isDir = values?.isDirectory ?? false
                entries.append(
                    WQEntry(
                        name: name,
                        path: child.path,
                        isDirectory: isDir,
                        size: values?.fileSize.map { Int64($0) },
                        modified: values?.contentModificationDate,
                        identifier: isDir ? Self.containerIdentifier(for: child.path) : nil
                    )
                )
            }
            return entries.sorted { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory {
                    return lhs.isDirectory
                }
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
        }
    }

    func readData(path: String) throws -> Data {
        try withAccess(to: path) { url in
            try Data(contentsOf: url)
        }
    }

    func writeData(path: String, data: Data) throws {
        try withAccess(to: path) { url in
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                try data.write(to: url)
            }
        }
    }

    func delete(path: String) throws {
        try withAccess(to: path) { url in
            try FileManager.default.removeItem(at: url)
        }
    }

    func clearDirectory(path: String) throws {
        try withAccess(to: path) { url in
            let children = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: nil,
                options: []
            )
            for child in children {
                try FileManager.default.removeItem(at: child)
            }
        }
    }

    func readMobileGestaltData() throws -> Data {
        try readData(path: Self.mobileGestaltPath)
    }

    func writeMobileGestaltData(_ data: Data) throws {
        try writeData(path: Self.mobileGestaltPath, data: data)
    }

    func probeAllRoots() {
        guard ready, !isProbing else { return }
        isProbing = true
        var testing: [String: WorseQueryProbeState] = [:]
        for root in roots {
            testing[root.id] = .testing
        }
        probes = testing
        DispatchQueue.global(qos: .userInitiated).async {
            var results: [String: WorseQueryProbeState] = [:]
            for root in self.roots {
                do {
                    let entries = try self.list(path: root.path)
                    results[root.id] = .working(entries.count)
                } catch {
                    results[root.id] = .failed(error.localizedDescription)
                }
            }
            DispatchQueue.main.async {
                self.probes = results
                self.isProbing = false
            }
        }
    }

    func probeState(for root: WorseQueryRoot) -> WorseQueryProbeState {
        probes[root.id] ?? .untested
    }

    static func containerIdentifier(for path: String) -> String? {
        let attribute = "com.apple.containermanager.identifier"
        var buffer = [CChar](repeating: 0, count: 512)
        let length = path.withCString { pathPointer in
            attribute.withCString { namePointer in
                buffer.withUnsafeMutableBytes { rawBuffer in
                    getxattr(pathPointer, namePointer, rawBuffer.baseAddress,
                             rawBuffer.count - 1, 0, 0)
                }
            }
        }
        guard length > 0 else { return nil }
        return String(cString: buffer)
    }
}

// MARK: - Containers tab

struct ContainersView: View {
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @State private var activeSheet: ContainerSheet?
    @State private var customPath = "/private/var/mobile/Containers/Data/Application"
    @State private var didProbe = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ConsolePageHeader(
                    eyebrow: "CONTAINERS / WORSE_QUERY",
                    title: "容器",
                    subtitle: "只使用 App Group 获得的 sandbox extension 访问容器数据。"
                )
                statusCard
                mobileGestaltCard
                ConsoleSectionTitle(text: "ROOTS")
                ForEach(worseQuery.roots) { root in
                    rootCard(root)
                }
                directPathCard
                footnote
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
        .task {
            if !didProbe && worseQuery.ready {
                didProbe = true
                worseQuery.probeAllRoots()
            }
        }
        .task {
            guard ProcessInfo.processInfo.arguments.contains("--console-open-mg") else {
                return
            }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if worseQuery.ready {
                activeSheet = .mobileGestalt
            }
        }
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
                case .browser(let target):
                    BrowserSheet(target: target)
                case .mobileGestalt:
                    MobileGestaltView()
                }
            }
            .environmentObject(worseQuery)
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "folder.badge.gearshape",
                                colors: [ConsoleTheme.amber, Color(red: 0.95, green: 0.40, blue: 0.33)],
                                size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("worse_query")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Spacer(minLength: 6)
                        ConsoleStatusPill(
                            text: worseQuery.ready ? "READY" : "UNAVAILABLE",
                            color: worseQuery.ready ? ConsoleTheme.accent : ConsoleTheme.amber
                        )
                    }
                    Text(worseQuery.ready
                         ? "通过 App Group 容器查询为指定路径申请 sandbox extension。可访问范围由 worse_query 决定，不是 root 文件系统。"
                         : "缺少 App Group。用户签名后，App 的 entitlements 需要包含 com.apple.security.application-groups。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let group = worseQuery.group {
                Text("GROUP  \(group)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.accent.opacity(0.9))
                    .textSelection(.enabled)
            } else {
                Text(worseQuery.statusDetail)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(
                title: worseQuery.ready ? (worseQuery.isProbing ? "正在探活…" : "重新检测并探活") : "重新检测 App Group",
                icon: "arrow.clockwise",
                style: .secondary,
                busy: worseQuery.isProbing
            ) {
                worseQuery.refresh()
                if worseQuery.ready {
                    worseQuery.probeAllRoots()
                }
            }
        }
        .consoleCard()
    }

    private var mobileGestaltCard: some View {
        Button {
            activeSheet = .mobileGestalt
        } label: {
            HStack(alignment: .top, spacing: 13) {
                ConsoleIconTile(icon: "gearshape.2.fill",
                                colors: [ConsoleTheme.violet, ConsoleTheme.accent],
                                size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("MobileGestalt")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(ConsoleTheme.tertiary)
                    }
                    Text("打开系统功能缓存；查看 CacheExtra 键并尝试写入预设。属于实验性操作。")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .consoleCard(padding: 14)
        }
        .buttonStyle(.plain)
        .disabled(!worseQuery.ready)
        .opacity(worseQuery.ready ? 1 : 0.55)
    }

    private func rootCard(_ root: WorseQueryRoot) -> some View {
        Button {
            activeSheet = .browser(WQPathTarget(path: root.path, title: root.title))
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 12) {
                    ConsoleIconTile(icon: root.icon, colors: root.colors, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(root.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Text(root.subtitle)
                            .font(.caption2)
                            .foregroundStyle(ConsoleTheme.secondary)
                    }
                    Spacer(minLength: 8)
                    probePill(for: root)
                }
                Text(root.path)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .consoleCard(padding: 14)
        }
        .buttonStyle(.plain)
        .disabled(!worseQuery.ready)
        .opacity(worseQuery.ready ? 1 : 0.55)
    }

    @ViewBuilder
    private func probePill(for root: WorseQueryRoot) -> some View {
        switch worseQuery.probeState(for: root) {
        case .untested:
            ConsoleStatusPill(text: "—", color: ConsoleTheme.tertiary)
        case .testing:
            ProgressView()
                .tint(ConsoleTheme.accent)
                .scaleEffect(0.7)
                .frame(width: 24, height: 20)
        case .working(let count):
            ConsoleStatusPill(text: "\(count) 项", color: ConsoleTheme.accent)
        case .failed:
            ConsoleStatusPill(text: "不可用", color: ConsoleTheme.amber)
        }
    }

    private var directPathCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleSectionTitle(text: "DIRECT PATH")
            TextField("/private/var/...", text: $customPath)
                .font(.system(size: 12, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(ConsoleTheme.surfaceStrong)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            ConsoleActionButton(
                title: "打开路径",
                icon: "arrow.right.circle",
                style: .secondary,
                enabled: worseQuery.ready
            ) {
                let trimmed = customPath.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                activeSheet = .browser(WQPathTarget(path: trimmed, title: "自定义路径"))
            }
        }
        .consoleCard()
    }

    private var footnote: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("边界", systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ConsoleTheme.text)
            Text("worse_query 只对容器查询能解析的路径签发 sandbox extension；不提供系统根目录或 Launchd 权限。某些根目录可能因为系统限制而探活失败，失败原因会显示在探活结果中。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("本机 iPhone14,2 / iOS 27.0.1 实测：App Groups 与 Data/System 可列举；Application、SystemGroup、PluginKitPlugin、InternalDaemon 会被拒绝（-6）。MobileGestalt 位于 SystemGroup 下，但其 plist 文件本身仍可读写。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }
}

// MARK: - File browser

struct BrowserSheet: View {
    let target: WQPathTarget
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var worseQuery: WorseQueryStore

    var body: some View {
        NavigationStack {
            FileBrowserView(path: target.path, title: target.title)
                .environmentObject(worseQuery)
                .navigationTitle(target.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") {
                            dismiss()
                        }
                    }
                }
                .toolbarBackground(ConsoleTheme.background.opacity(0.96), for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .tint(ConsoleTheme.accent)
    }
}

struct FileBrowserView: View {
    let path: String
    let title: String

    @EnvironmentObject private var worseQuery: WorseQueryStore
    @State private var entries: [WQEntry] = []
    @State private var isLoading = true
    @State private var errorMessage = ""
    @State private var selectedFile: WQEntry?
    @State private var showClearConfirm = false
    @State private var clearMessage = ""

    private var isCachesDirectory: Bool {
        path.hasSuffix("/Library/Caches")
    }

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    pathHeader
                    if !clearMessage.isEmpty {
                        Text(clearMessage)
                            .font(.caption)
                            .foregroundStyle(ConsoleTheme.amber)
                            .fixedSize(horizontal: false, vertical: true)
                            .consoleCard(padding: 12)
                    }
                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView().tint(ConsoleTheme.accent)
                            Text("正在读取目录…")
                                .font(.subheadline)
                                .foregroundStyle(ConsoleTheme.secondary)
                        }
                        .consoleCard()
                    } else if !errorMessage.isEmpty {
                        errorCard
                    } else if entries.isEmpty {
                        Text("目录为空")
                            .font(.subheadline)
                            .foregroundStyle(ConsoleTheme.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 40)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(entries) { entry in
                                if entry.isDirectory {
                                    NavigationLink {
                                        FileBrowserView(path: entry.path,
                                                        title: entry.displayName)
                                            .environmentObject(worseQuery)
                                    } label: {
                                        entryRow(entry)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    Button {
                                        selectedFile = entry
                                    } label: {
                                        entryRow(entry)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(ConsoleTheme.background.opacity(0.96), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear { load() }
        .sheet(item: $selectedFile, onDismiss: { load() }) { entry in
            FilePreviewSheet(entry: entry)
                .environmentObject(worseQuery)
        }
        .alert("清空缓存目录？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                clearCurrentCaches()
            }
        } message: {
            Text("将删除此 Library/Caches 目录下的所有项目。此操作不可撤销。")
        }
    }

    private var pathHeader: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text(path)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.tertiary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                if isCachesDirectory {
                    Button {
                        showClearConfirm = true
                    } label: {
                        Label("清空此缓存目录", systemImage: "trash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.amber)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 8)
            Button {
                load()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ConsoleTheme.accent)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(ConsoleTheme.surfaceStrong))
                    .overlay(Circle().stroke(ConsoleTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .consoleCard(padding: 12)
    }

    private var errorCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(ConsoleTheme.amber)
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            ConsoleActionButton(title: "重试", icon: "arrow.clockwise",
                                style: .secondary) {
                load()
            }
        }
        .consoleCard()
    }

    private func entryRow(_ entry: WQEntry) -> some View {
        HStack(alignment: .center, spacing: 11) {
            ConsoleIconTile(icon: entryIcon(entry),
                            colors: entryColors(entry),
                            size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.displayName)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(ConsoleTheme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(entrySubtitle(entry))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 6)
            if entry.isDirectory {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(ConsoleTheme.tertiary)
            }
        }
        .consoleCard(padding: 11)
    }

    private func entryIcon(_ entry: WQEntry) -> String {
        if entry.isDirectory { return "folder.fill" }
        let ext = (entry.name as NSString).pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "gif", "webp", "heic", "bmp"].contains(ext) {
            return "photo.fill"
        }
        if ["plist", "json", "xml", "strings", "txt", "md", "log"].contains(ext) {
            return "doc.text.fill"
        }
        return "doc.fill"
    }

    private func entryColors(_ entry: WQEntry) -> [Color] {
        if entry.isDirectory { return [ConsoleTheme.amber, Color(red: 0.95, green: 0.40, blue: 0.33)] }
        return [ConsoleTheme.accent, ConsoleTheme.violet]
    }

    private func entrySubtitle(_ entry: WQEntry) -> String {
        if entry.isDirectory {
            if entry.identifier != nil {
                return "\(entry.name) · 容器"
            }
            return "文件夹"
        }
        var parts: [String] = []
        if let size = entry.size {
            parts.append(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
        }
        if let modified = entry.modified {
            let formatter = DateFormatter()
            formatter.dateFormat = "MM-dd HH:mm"
            parts.append(formatter.string(from: modified))
        }
        return parts.isEmpty ? "文件" : parts.joined(separator: " · ")
    }

    private func load() {
        isLoading = true
        errorMessage = ""
        let targetPath = path
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try worseQuery.list(path: targetPath) }
            DispatchQueue.main.async {
                isLoading = false
                switch result {
                case .success(let list):
                    entries = list
                    errorMessage = ""
                case .failure(let error):
                    entries = []
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func clearCurrentCaches() {
        let targetPath = path
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try worseQuery.clearDirectory(path: targetPath) }
            DispatchQueue.main.async {
                switch result {
                case .success:
                    clearMessage = "缓存目录已清空。"
                    load()
                case .failure(let error):
                    clearMessage = "清空失败：\(error.localizedDescription)"
                }
            }
        }
    }
}

// MARK: - File preview / editor

struct FilePreviewSheet: View {
    let entry: WQEntry

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @State private var isLoading = true
    @State private var loadError = ""
    @State private var image: UIImage?
    @State private var isText = false
    @State private var text = ""
    @State private var originalText = ""
    @State private var isEditing = false
    @State private var isSaving = false
    @State private var statusMessage = ""
    @State private var showDeleteConfirm = false
    @State private var hexPreview = ""
    @State private var loadedSize: Int?

    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "heic", "bmp"
    ]

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ConsoleSheetHeader(
                        eyebrow: "FILE / PREVIEW",
                        title: entry.displayName,
                        subtitle: entry.path,
                        close: { close() }
                    )
                    infoCard
                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView().tint(ConsoleTheme.accent)
                            Text("正在读取文件…")
                                .font(.subheadline)
                                .foregroundStyle(ConsoleTheme.secondary)
                        }
                        .consoleCard()
                    } else if !loadError.isEmpty {
                        errorCard
                    } else {
                        contentCard
                        actionCard
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(isEditing || isSaving)
        .task { load() }
        .alert("删除此文件？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                deleteFile()
            }
        } message: {
            Text("将从设备中删除 \(entry.name)。此操作不可撤销。")
        }
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ConsoleSectionTitle(text: "FILE")
            ConsoleInfoRow(label: "名称", value: entry.displayName, mono: false)
            ConsoleInfoRow(label: "大小", value: sizeText)
            ConsoleInfoRow(label: "修改时间", value: dateText)
            if let identifier = entry.identifier {
                ConsoleInfoRow(label: "容器", value: identifier)
            }
        }
        .consoleCard()
    }

    private var errorCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(ConsoleTheme.amber)
                Text(loadError)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(title: "重试", icon: "arrow.clockwise",
                                style: .secondary) {
                load()
            }
        }
        .consoleCard()
    }

    @ViewBuilder
    private var contentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleSectionTitle(text: "CONTENT")
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 360)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else if isText {
                if isEditing {
                    TextEditor(text: $text)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(ConsoleTheme.text)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(minHeight: 260, maxHeight: 380)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.black.opacity(0.30))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(ConsoleTheme.stroke, lineWidth: 1)
                        )
                        .disabled(isSaving)
                } else {
                    ScrollView {
                        Text(text)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(ConsoleTheme.text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 380)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.30))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(ConsoleTheme.stroke, lineWidth: 1)
                    )
                }
            } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    Text(hexPreview)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(ConsoleTheme.accent.opacity(0.9))
                        .textSelection(.enabled)
                        .padding(12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.30))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
                Text("二进制文件只显示前 4 KB 的十六进制预览；文本编辑仅对可识别的 UTF-8 文件开放。")
                    .font(.caption2)
                    .foregroundStyle(ConsoleTheme.tertiary)
            }
        }
        .consoleCard()
    }

    private var actionCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(statusMessage.contains("失败") ? ConsoleTheme.danger : ConsoleTheme.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if isText {
                if isEditing {
                    HStack(spacing: 10) {
                        ConsoleActionButton(
                            title: isSaving ? "保存中…" : "保存",
                            icon: "checkmark",
                            style: .primary,
                            busy: isSaving
                        ) {
                            saveText()
                        }
                        ConsoleActionButton(
                            title: "取消",
                            icon: "xmark",
                            style: .secondary,
                            enabled: !isSaving
                        ) {
                            text = originalText
                            isEditing = false
                            statusMessage = ""
                        }
                    }
                } else {
                    ConsoleActionButton(title: "编辑文本", icon: "pencil",
                                        style: .secondary) {
                        isEditing = true
                        statusMessage = ""
                    }
                }
            }
            ConsoleActionButton(title: "删除文件", icon: "trash",
                                style: .danger,
                                enabled: !isSaving) {
                showDeleteConfirm = true
            }
            Text("这里的文件属于其他 App 或系统数据。修改前请确认内容；本 App 不负责恢复误改的数据。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private var sizeText: String {
        let value: Int64
        if let loadedSize {
            value = Int64(loadedSize)
        } else {
            value = entry.size ?? 0
        }
        return ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }

    private var dateText: String {
        guard let modified = entry.modified else { return "—" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: modified)
    }

    private func close() {
        if isEditing {
            text = originalText
            isEditing = false
        } else {
            dismiss()
        }
    }

    private func load() {
        isLoading = true
        loadError = ""
        let target = entry
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let data = try worseQuery.readData(path: target.path)
                guard data.count <= 8 * 1024 * 1024 else {
                    throw WorseQueryError.message("文件大小为 \(data.count) 字节，超过预览上限（8 MB）。")
                }
                var loadedImage: UIImage?
                let ext = (target.name as NSString).pathExtension.lowercased()
                if Self.imageExtensions.contains(ext) {
                    loadedImage = UIImage(data: data)
                }
                var loadedText: String?
                var hex = ""
                if loadedImage == nil {
                    if !data.starts(with: Data("bplist".utf8)),
                       !data.contains(0),
                       data.count <= 2 * 1024 * 1024,
                       let string = String(data: data, encoding: .utf8) {
                        loadedText = string
                    } else {
                        let limit = min(data.count, 4096)
                        hex = Self.hexDump(data.prefix(limit))
                    }
                }
                DispatchQueue.main.async {
                    isLoading = false
                    image = loadedImage
                    isText = loadedText != nil
                    text = loadedText ?? ""
                    originalText = text
                    hexPreview = hex
                    loadedSize = data.count
                }
            } catch {
                DispatchQueue.main.async {
                    isLoading = false
                    loadError = error.localizedDescription
                }
            }
        }
    }

    private func saveText() {
        guard !isSaving else { return }
        isSaving = true
        statusMessage = ""
        let newData = Data(text.utf8)
        let targetPath = entry.path
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try worseQuery.writeData(path: targetPath, data: newData)
                DispatchQueue.main.async {
                    isSaving = false
                    isEditing = false
                    originalText = text
                    statusMessage = "已保存。"
                }
            } catch {
                DispatchQueue.main.async {
                    isSaving = false
                    statusMessage = "保存失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func deleteFile() {
        let targetPath = entry.path
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try worseQuery.delete(path: targetPath)
                DispatchQueue.main.async {
                    dismiss()
                }
            } catch {
                DispatchQueue.main.async {
                    statusMessage = "删除失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private static func hexDump(_ data: Data) -> String {
        let bytes = [UInt8](data)
        var lines: [String] = []
        for offset in stride(from: 0, to: bytes.count, by: 16) {
            let upper = min(offset + 16, bytes.count)
            let chunk = bytes[offset..<upper]
                .map { String(format: "%02x", $0) }
                .joined(separator: " ")
            lines.append(String(format: "%04x  %@", offset, chunk))
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - MobileGestalt

struct MGPreset: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let keys: [String]
}

enum MGPresetCatalog {
    static let all: [MGPreset] = [
        MGPreset(
            id: "dynamic-island",
            title: "灵动岛",
            detail: "写入 Dynamic Island 相关 MobileGestalt 键；硬件门控可能限制效果。",
            icon: "platter.filled.top.iphone",
            keys: ["YlEtTtHlNesRBMal1CqRaA"]
        ),
        MGPreset(
            id: "always-on-display",
            title: "全天候显示",
            detail: "写入 Always On Display 的两个相关键；是否生效受机型与系统限制。",
            icon: "sun.max",
            keys: ["j8/Omm6s1lsmTDFsXjsBfA", "2OOJf1VhaM7NxfRok3HbWQ"]
        ),
        MGPreset(
            id: "aod-vibrancy",
            title: "AOD 渐隐效果",
            detail: "写入 AOD Vibrancy 键。",
            icon: "sparkles",
            keys: ["ykpu7qyhqFweVMKtxNylWA"]
        )
    ]
}

final class MobileGestaltModel: ObservableObject {
    @Published var loading = true
    @Published var errorText = ""
    @Published var keys: [String] = []
    @Published var summaries: [String: String] = [:]
    @Published var presetEnabled: [String: Bool] = [:]
    @Published var dirty = false
    @Published var saving = false
    @Published var statusMessage = ""
    @Published var backupAvailable = false

    private var root: [String: Any] = [:]
    private var extraKey = "CacheExtra"
    private var cacheExtra: [String: Any] = [:]
    private var format: PropertyListSerialization.PropertyListFormat = .binary

    private let backupURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory,
                                            in: .userDomainMask).first
        return (docs ?? URL(fileURLWithPath: NSTemporaryDirectory()))
            .appendingPathComponent("MobileGestalt.original.plist")
    }()

    func load(using worseQuery: WorseQueryStore) {
        loading = true
        errorText = ""
        statusMessage = ""
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let data = try worseQuery.readMobileGestaltData()
                var propertyFormat = PropertyListSerialization.PropertyListFormat.binary
                let plist = try PropertyListSerialization.propertyList(
                    from: data, options: [], format: &propertyFormat
                )
                guard let root = plist as? [String: Any] else {
                    throw WorseQueryError.message("MobileGestalt 根节点不是字典。")
                }
                let key = root["CacheExtra"] != nil ? "CacheExtra" :
                    (root["cacheExtra"] != nil ? "cacheExtra" : nil)
                guard let key, let extra = root[key] as? [String: Any] else {
                    throw WorseQueryError.message("MobileGestalt plist 中找不到 CacheExtra 字典。")
                }
                if !FileManager.default.fileExists(atPath: self.backupURL.path) {
                    try? data.write(to: self.backupURL, options: .atomic)
                }
                let backupExists = FileManager.default.fileExists(atPath: self.backupURL.path)
                DispatchQueue.main.async {
                    self.root = root
                    self.extraKey = key
                    self.cacheExtra = extra
                    self.format = propertyFormat
                    self.loading = false
                    self.dirty = false
                    self.backupAvailable = backupExists
                    self.rebuildState()
                    self.statusMessage = "已读取 \(extra.count) 个 CacheExtra 键。"
                }
            } catch {
                DispatchQueue.main.async {
                    self.loading = false
                    self.errorText = error.localizedDescription
                }
            }
        }
    }

    func setPreset(id: String, enabled: Bool) {
        guard !keys.isEmpty else { return }
        guard let preset = MGPresetCatalog.all.first(where: { $0.id == id }) else {
            return
        }
        for key in preset.keys {
            if enabled {
                cacheExtra[key] = NSNumber(value: 1)
            } else {
                cacheExtra.removeValue(forKey: key)
            }
        }
        dirty = true
        rebuildState()
        statusMessage = "有未写入的修改。"
    }

    @discardableResult
    func setValue(key: String, valueText: String) -> String? {
        guard !keys.isEmpty else {
            return "尚未成功读取 MobileGestalt，拒绝修改。"
        }
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { return "Key 不能为空。" }
        let trimmed = valueText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            cacheExtra.removeValue(forKey: trimmedKey)
        } else {
            cacheExtra[trimmedKey] = Self.parseValue(trimmed)
        }
        dirty = true
        rebuildState()
        statusMessage = "已修改内存里的 \(trimmedKey)，尚未写入。"
        return nil
    }

    func save(using worseQuery: WorseQueryStore) {
        guard !saving else { return }
        guard !keys.isEmpty else {
            errorText = "尚未成功读取 MobileGestalt，拒绝写入。"
            return
        }
        saving = true
        errorText = ""
        statusMessage = ""
        var rootCopy = root
        rootCopy[extraKey] = cacheExtra
        let formatCopy = format
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let data: Data
                do {
                    data = try PropertyListSerialization.data(
                        fromPropertyList: rootCopy, format: formatCopy, options: 0
                    )
                } catch {
                    data = try PropertyListSerialization.data(
                        fromPropertyList: rootCopy, format: .binary, options: 0
                    )
                }
                try worseQuery.writeMobileGestaltData(data)
                DispatchQueue.main.async {
                    self.root = rootCopy
                    self.format = .binary
                    self.saving = false
                    self.dirty = false
                    self.statusMessage = "已写入 MobileGestalt 缓存，重启设备后才会生效。"
                }
            } catch {
                DispatchQueue.main.async {
                    self.saving = false
                    self.errorText = "写入失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func restoreBackup(using worseQuery: WorseQueryStore) {
        guard backupAvailable, !saving else { return }
        saving = true
        errorText = ""
        statusMessage = ""
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let data = try Data(contentsOf: self.backupURL)
                try worseQuery.writeMobileGestaltData(data)
                DispatchQueue.main.async {
                    self.saving = false
                    self.statusMessage = "已恢复原始缓存。"
                    self.load(using: worseQuery)
                }
            } catch {
                DispatchQueue.main.async {
                    self.saving = false
                    self.errorText = "恢复失败：\(error.localizedDescription)"
                }
            }
        }
    }

    var filteredKeyCountText: String {
        "\(keys.count) 个 CacheExtra 键"
    }

    private func rebuildState() {
        keys = cacheExtra.keys.sorted()
        var nextSummaries: [String: String] = [:]
        for key in keys {
            nextSummaries[key] = Self.describe(cacheExtra[key])
        }
        summaries = nextSummaries
        var states: [String: Bool] = [:]
        for preset in MGPresetCatalog.all {
            states[preset.id] = preset.keys.allSatisfy { isOn($0) }
        }
        presetEnabled = states
    }

    private func isOn(_ key: String) -> Bool {
        if let number = cacheExtra[key] as? NSNumber {
            return number.boolValue
        }
        if let boolean = cacheExtra[key] as? Bool {
            return boolean
        }
        return false
    }

    private static func parseValue(_ text: String) -> Any {
        if text.count >= 2 && text.hasPrefix("\"") && text.hasSuffix("\"") {
            return String(text.dropFirst().dropLast())
        }
        let lower = text.lowercased()
        if lower == "true" { return NSNumber(value: true) }
        if lower == "false" { return NSNumber(value: false) }
        if let integer = Int64(text) { return NSNumber(value: integer) }
        if let double = Double(text) { return NSNumber(value: double) }
        return text
    }

    private static func describe(_ value: Any?) -> String {
        guard let value else { return "nil" }
        if let string = value as? String {
            return "\"\(string)\""
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        if let array = value as? [Any] {
            return "Array(\(array.count))"
        }
        if let dictionary = value as? [String: Any] {
            return "Dictionary(\(dictionary.count))"
        }
        return String(describing: type(of: value))
    }
}

struct MobileGestaltView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @StateObject private var model = MobileGestaltModel()

    @State private var searchText = ""
    @State private var keyField = ""
    @State private var valueField = ""
    @State private var advancedNote = ""

    private var filteredKeys: [String] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return model.keys }
        let lower = query.lowercased()
        return model.keys.filter {
            $0.lowercased().contains(lower) ||
            (model.summaries[$0] ?? "").lowercased().contains(lower)
        }
    }

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ConsoleSheetHeader(
                        eyebrow: "SYSTEM / MOBILEGESTALT",
                        title: "MobileGestalt",
                        subtitle: "通过 worse_query 访问系统功能缓存。实验性。",
                        close: { dismiss() }
                    )
                    if model.loading {
                        HStack(spacing: 10) {
                            ProgressView().tint(ConsoleTheme.accent)
                            Text("正在读取 MobileGestalt 缓存…")
                                .font(.subheadline)
                                .foregroundStyle(ConsoleTheme.secondary)
                        }
                        .consoleCard()
                    } else if !model.errorText.isEmpty && model.keys.isEmpty {
                        errorCard
                    } else {
                        warningCard
                        presetsCard
                        saveCard
                        advancedCard
                        browserCard
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .preferredColorScheme(.dark)
        .task {
            model.load(using: worseQuery)
        }
    }

    private var errorCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(ConsoleTheme.amber)
                Text(model.errorText)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(title: "重试读取", icon: "arrow.clockwise",
                                style: .secondary) {
                model.load(using: worseQuery)
            }
        }
        .consoleCard()
    }

    private var warningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(ConsoleTheme.amber)
                Text("写入前请先确认风险")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ConsoleTheme.text)
            }
            Text("MobileGestalt 受系统签名/硬件门控约束。修改后需要重启设备才能生效；错误的值可能导致功能异常或无法启动。原始缓存已经备份到 App 沙盒的 Documents/MobileGestalt.original.plist。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private var presetsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleSectionTitle(text: "PRESETS")
            ForEach(MGPresetCatalog.all) { preset in
                Toggle(isOn: Binding(
                    get: { model.presetEnabled[preset.id] ?? false },
                    set: { enabled in
                        model.setPreset(id: preset.id, enabled: enabled)
                    }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(preset.title, systemImage: preset.icon)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ConsoleTheme.text)
                        Text(preset.detail)
                            .font(.caption2)
                            .foregroundStyle(ConsoleTheme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(preset.keys.joined(separator: "  ·  "))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(ConsoleTheme.tertiary)
                            .lineLimit(2)
                    }
                }
                .tint(ConsoleTheme.accent)
                .disabled(model.loading || model.saving)
                Divider().overlay(ConsoleTheme.stroke)
            }
        }
        .consoleCard()
    }

    private var saveCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            ConsoleSectionTitle(text: "WRITE")
            if !model.statusMessage.isEmpty {
                Text(model.statusMessage)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !model.errorText.isEmpty {
                Text(model.errorText)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.dirty {
                Text("有未写入的修改。")
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.amber)
            }
            ConsoleActionButton(
                title: model.saving ? "写入中…" : "写入 MobileGestalt",
                icon: "square.and.arrow.down",
                style: .primary,
                enabled: model.dirty && !model.saving,
                busy: model.saving
            ) {
                model.save(using: worseQuery)
            }
            HStack(spacing: 10) {
                ConsoleActionButton(
                    title: "重新读取",
                    icon: "arrow.clockwise",
                    style: .secondary,
                    enabled: !model.saving
                ) {
                    model.load(using: worseQuery)
                }
                ConsoleActionButton(
                    title: "恢复原始缓存",
                    icon: "arrow.uturn.backward",
                    style: .danger,
                    enabled: model.backupAvailable && !model.saving
                ) {
                    model.restoreBackup(using: worseQuery)
                }
            }
            Text("写入后请重启设备；不完整或错误的数据可能导致无法启动。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private var advancedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleSectionTitle(text: "ADVANCED KEY")
            TextField("CacheExtra key", text: $keyField)
                .font(.system(size: 12, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(ConsoleTheme.surfaceStrong)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("value（空值 = 删除）", text: $valueField)
                .font(.system(size: 12, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(ConsoleTheme.surfaceStrong)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !advancedNote.isEmpty {
                Text(advancedNote)
                    .font(.caption)
                    .foregroundStyle(advancedNote.contains("失败") ? ConsoleTheme.danger : ConsoleTheme.accent)
            }
            ConsoleActionButton(title: "应用到内存", icon: "plus.circle",
                                style: .secondary,
                                enabled: !model.saving) {
                if let message = model.setValue(key: keyField, valueText: valueField) {
                    advancedNote = "失败：\(message)"
                } else {
                    advancedNote = "已应用到内存，尚未写入。"
                    keyField = ""
                    valueField = ""
                }
            }
            Text("空值会删除该 key；true/false 解析为布尔值；整数/小数解析为数字；用双引号包裹的值保存为字符串。嵌套数组/字典请在下方浏览，不支持在这里编辑。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private var browserCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                ConsoleSectionTitle(text: "CACHEEXTRA")
                Spacer()
                Text("\(filteredKeys.count)/\(model.keys.count)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(ConsoleTheme.tertiary)
            }
            TextField("搜索 key 或 value", text: $searchText)
                .font(.system(size: 12, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(ConsoleTheme.surfaceStrong)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(ConsoleTheme.stroke, lineWidth: 1)
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            LazyVStack(alignment: .leading, spacing: 9) {
                ForEach(filteredKeys, id: \.self) { key in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(key)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(ConsoleTheme.accent.opacity(0.9))
                            .textSelection(.enabled)
                        Text(model.summaries[key] ?? "")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(ConsoleTheme.secondary)
                            .lineLimit(2)
                    }
                }
            }
            .padding(.top, 2)
        }
        .consoleCard()
    }
}

// MARK: - Device self tests (developer launch arguments)

enum ConsoleSelfTest {
    private static var didRun = false

    static func runIfRequested(session: ConsoleSession,
                               worseQuery: WorseQueryStore) {
        guard !didRun else { return }
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--console-test"),
              index + 1 < arguments.count else { return }
        didRun = true
        let mode = arguments[index + 1]
        log("start mode=\(mode) device=\(ConsoleDeviceInfo.summary)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            switch mode {
            case "group":
                groupTest(worseQuery)
            case "wq":
                worseQueryTest(worseQuery)
            case "mg":
                mobileGestaltTest(worseQuery)
            case "mgwrite":
                mobileGestaltWriteTest(worseQuery)
            case "kernel":
                kernelTest()
            case "remote":
                remoteTest(session)
            case "suite":
                suiteTest(session)
            case "shot":
                screenshotTest(worseQuery)
            case "fileops":
                fileOperationTest(worseQuery)
            case "state":
                log("state boot=\(ConsoleDeviceInfo.bootUUID) remoteUsed=\(session.remoteUsedThisBoot) kernel=\(session.kernelSummary) group=\(worseQuery.ready) springboard=\(RCDuoCurrentSpringBoardPID())")
                finish()
            case "pidprobe":
                RCDuoProbePIDAPIs()
                finish()
            case "pid":
                DispatchQueue.global(qos: .userInitiated).async {
                    let kernelStarted = DemoKernelStart() != nil
                    let pid = RCDuoCurrentSpringBoardPID()
                    log("pid kernel=\(kernelStarted) springboard=\(pid)")
                    DispatchQueue.main.async { finish() }
                }
            default:
                log("unknown mode \(mode)")
                finish()
            }
        }
    }

    private static func log(_ message: String) {
        let line = "[ConsoleTest] \(message)"
        NSLog("%@", line)
        print(line)
        fflush(stdout)
    }

    private static func finish() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            exit(0)
        }
    }

    private static func groupTest(_ worseQuery: WorseQueryStore) {
        worseQuery.refresh()
        log("group ready=\(worseQuery.ready) group=\(worseQuery.group ?? "nil") groups=\(worseQuery.groups)")
        log("group status=\(worseQuery.statusDetail)")
        finish()
    }

    private static func worseQueryTest(_ worseQuery: WorseQueryStore) {
        worseQuery.refresh()
        log("wq ready=\(worseQuery.ready) group=\(worseQuery.group ?? "nil")")
        guard worseQuery.ready else {
            log("wq FAIL no app group")
            finish()
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            for root in worseQuery.roots {
                do {
                    let entries = try worseQuery.list(path: root.path)
                    log("wq root=\(root.id) OK count=\(entries.count)")
                    for entry in entries.prefix(5) {
                        log("wq entry root=\(root.id) name=\(entry.name) id=\(entry.identifier ?? "-") dir=\(entry.isDirectory)")
                    }
                } catch {
                    log("wq root=\(root.id) FAIL \(error.localizedDescription)")
                }
            }
            do {
                let data = try worseQuery.readMobileGestaltData()
                log("wq MG READ OK bytes=\(data.count)")
                var format = PropertyListSerialization.PropertyListFormat.binary
                if let plist = try PropertyListSerialization.propertyList(
                    from: data, options: [], format: &format
                ) as? [String: Any] {
                    log("wq MG topKeys=\(plist.keys.sorted())")
                    if let extra = plist["cacheExtra"] as? [String: Any] {
                        log("wq MG cacheExtra count=\(extra.count) first=\(extra.keys.sorted().prefix(8))")
                    }
                } else {
                    log("wq MG parse: root is not a dict")
                }
            } catch {
                log("wq MG READ FAIL \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                finish()
            }
        }
    }

    private static func mobileGestaltTest(_ worseQuery: WorseQueryStore) {
        worseQuery.refresh()
        guard worseQuery.ready else {
            log("mg FAIL no app group")
            finish()
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let data = try worseQuery.readMobileGestaltData()
                log("mg READ OK bytes=\(data.count)")
                var format = PropertyListSerialization.PropertyListFormat.binary
                if let plist = try PropertyListSerialization.propertyList(
                    from: data, options: [], format: &format
                ) as? [String: Any] {
                    log("mg topKeys=\(plist.keys.sorted())")
                    for key in plist.keys.sorted() {
                        let value = plist[key]
                        if let dict = value as? [String: Any] {
                            log("mg top \(key) = dict[\(dict.count)]")
                        } else if let array = value as? [Any] {
                            log("mg top \(key) = array[\(array.count)]")
                        } else if let data = value as? Data {
                            log("mg top \(key) = data[\(data.count)]")
                        } else {
                            log("mg top \(key) = \(String(describing: value))")
                        }
                    }
                    let extra = (plist["CacheExtra"] ?? plist["cacheExtra"]) as? [String: Any]
                    if let extra {
                        log("mg CacheExtra count=\(extra.count)")
                        let keys = ["YlEtTtHlNesRBMal1CqRaA",
                                    "j8/Omm6s1lsmTDFsXjsBfA",
                                    "2OOJf1VhaM7NxfRok3HbWQ",
                                    "ykpu7qyhqFweVMKtxNylWA"]
                        for key in keys {
                            log("mg key=\(key) value=\(String(describing: extra[key]))")
                        }
                        log("mg sampleKeys=\(extra.keys.sorted().prefix(10))")
                    }
                } else {
                    log("mg parse: root is not a dict")
                }
            } catch {
                log("mg FAIL \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                finish()
            }
        }
    }

    private static func kernelTest() {
        UIApplication.shared.isIdleTimerDisabled = true
        DispatchQueue.global(qos: .userInitiated).async {
            log("kernel start")
            let result = DemoKernelStart()
            let lastError = DemoLastError() ?? ""
            if let result, let info = ConsoleKernelInfo(result) {
                log("kernel OK base=\(hex(info.base)) slide=\(hex(info.slide)) read=\(info.readableSize) caps=\(hex(info.capabilities))")
            } else {
                log("kernel FAIL error=\(lastError)")
            }
            DispatchQueue.main.async {
                UIApplication.shared.isIdleTimerDisabled = false
                finish()
            }
        }
    }

    /// Writes the exact original bytes back to the MobileGestalt plist and
    /// verifies they read back unchanged.  This exercises the real write path
    /// (sandbox extension + atomic-write fallback) without changing content.
    private static func mobileGestaltWriteTest(_ worseQuery: WorseQueryStore) {
        worseQuery.refresh()
        guard worseQuery.ready else {
            log("mgwrite FAIL no app group")
            finish()
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let original = try worseQuery.readMobileGestaltData()
                log("mgwrite read original bytes=\(original.count)")
                let docs = FileManager.default.urls(for: .documentDirectory,
                                                   in: .userDomainMask).first
                let backup = (docs ?? URL(fileURLWithPath: NSTemporaryDirectory()))
                    .appendingPathComponent("MobileGestalt.original.plist")
                if !FileManager.default.fileExists(atPath: backup.path) {
                    try original.write(to: backup, options: .atomic)
                }
                log("mgwrite backup=\(FileManager.default.fileExists(atPath: backup.path)) path=\(backup.path)")
                do {
                    try worseQuery.writeMobileGestaltData(original)
                    log("mgwrite write returned OK")
                } catch {
                    log("mgwrite write FAIL \(error.localizedDescription)")
                }
                let verify = try worseQuery.readMobileGestaltData()
                if verify == original {
                    log("mgwrite VERIFY OK identical bytes=\(verify.count)")
                } else {
                    log("mgwrite VERIFY MISMATCH before=\(original.count) after=\(verify.count)")
                    do {
                        try worseQuery.writeMobileGestaltData(original)
                        log("mgwrite restore attempted")
                    } catch {
                        log("mgwrite restore FAIL \(error.localizedDescription)")
                    }
                }
            } catch {
                log("mgwrite FAIL \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                finish()
            }
        }
    }

    private static func argumentValue(_ name: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: name),
              index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    private static func remoteTest(_ session: ConsoleSession) {
        let module = Int(argumentValue("--module") ?? "0") ?? 0
        let option = Int(argumentValue("--option") ?? "0") ?? 0
        let accent = Int(argumentValue("--accent") ?? "0") ?? 0
        let text = argumentValue("--text")
        let font = argumentValue("--font")
        let afterKernel = argumentValue("--after-kernel") == "1"
        log("remote start module=\(module) option=\(option) accent=\(accent) text=\(text ?? "nil") font=\(font ?? "nil")")
        if afterKernel {
            let started = Date()
            let result = DemoKernelStart()
            let elapsed = Date().timeIntervalSince(started)
            if let result, let info = ConsoleKernelInfo(result) {
                log("remote pre-kernel OK elapsed=\(String(format: "%.2f", elapsed))s base=\(hex(info.base))")
            } else {
                log("remote pre-kernel FAIL error=\(DemoLastError() ?? "")")
                finish()
                return
            }
        }
        session.markRemoteUsed()
        UIApplication.shared.isIdleTimerDisabled = true
        RemoteCallRunModule(module, option, accent, text, font) { phase in
            log("remote phase=\(phase.rawValue) (\(ConsoleSession.remotePhaseText(Int(phase.rawValue))))")
            switch phase {
            case .done:
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    log("remote DONE, suspending")
                    UIApplication.shared.perform(NSSelectorFromString("suspend"))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        exit(0)
                    }
                }
            case .failed:
                DispatchQueue.main.async {
                    UIApplication.shared.isIdleTimerDisabled = false
                    log("remote FAILED lastError=\(DemoLastError() ?? "")")
                    finish()
                }
            default:
                break
            }
        }
    }

    private static func suiteTest(_ session: ConsoleSession) {
        let flags = Int(argumentValue("--flags") ?? "16") ?? 16
        let density = Int(argumentValue("--density") ?? "1") ?? 1
        let snowParameters = argumentValue("--snow")
        log("suite start flags=\(flags) density=\(density) snow=\(snowParameters ?? "-")")
        session.markRemoteUsed()
        UIApplication.shared.isIdleTimerDisabled = true
        RemoteCallRunModule(8, flags, density, snowParameters, nil) { phase in
            log("suite phase=\(phase.rawValue) (\(ConsoleSession.remotePhaseText(Int(phase.rawValue))))")
            switch phase {
            case .done:
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    log("suite DONE, suspending")
                    UIApplication.shared.perform(NSSelectorFromString("suspend"))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        exit(0)
                    }
                }
            case .failed:
                DispatchQueue.main.async {
                    UIApplication.shared.isIdleTimerDisabled = false
                    log("suite FAILED lastError=\(DemoLastError() ?? "")")
                    finish()
                }
            default:
                break
            }
        }
    }

    /// Renders the current key window into the App Group container so the UI
    /// can be inspected without a simulator (devicectl has no screenshot).
    private static func screenshotTest(_ worseQuery: WorseQueryStore) {
        let name = argumentValue("--name") ?? "screen"
        let delay = Double(argumentValue("--delay") ?? "3.0") ?? 3.0
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            let scenes = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
            let windows = scenes.flatMap { $0.windows }
            guard let window = windows.first(where: { $0.isKeyWindow })
                ?? windows.first else {
                log("shot FAIL no window")
                finish()
                return
            }
            let bounds = window.bounds
            let renderer = UIGraphicsImageRenderer(bounds: bounds)
            let image = renderer.image { _ in
                window.drawHierarchy(in: bounds, afterScreenUpdates: true)
            }
            guard let data = image.pngData() else {
                log("shot FAIL png")
                finish()
                return
            }
            let docs = FileManager.default.urls(for: .documentDirectory,
                                                in: .userDomainMask).first
            let groupDir = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: "group.com.cheng.terminus.console")
            let dir = groupDir ?? docs ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let url = dir.appendingPathComponent("console-\(name).png")
            do {
                try data.write(to: url, options: .atomic)
                log("shot OK name=\(name) size=\(Int(bounds.width))x\(Int(bounds.height)) bytes=\(data.count) path=\(url.path)")
            } catch {
                log("shot FAIL write \(error.localizedDescription)")
            }
            finish()
        }
    }

    private static func fileOperationTest(_ worseQuery: WorseQueryStore) {
        worseQuery.refresh()
        guard worseQuery.ready, let group = worseQuery.group,
              let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: group) else {
            log("fileops FAIL no app group")
            finish()
            return
        }
        let path = container.appendingPathComponent("console-selftest.txt").path
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let payload = Data("console fileops rewritten \(Date())\n".utf8)
                try Data("seed\n".utf8).write(to: URL(fileURLWithPath: path))
                try worseQuery.writeData(path: path, data: payload)
                let readBack = try worseQuery.readData(path: path)
                log("fileops write/read \(readBack == payload ? "OK" : "MISMATCH") bytes=\(readBack.count) path=\(path)")
                try worseQuery.delete(path: path)
                let stillExists = FileManager.default.fileExists(atPath: path)
                log("fileops delete \(stillExists ? "FAIL" : "OK")")
                let entries = try worseQuery.list(path: "/private/var/containers/Data/System")
                log("fileops Data/System list count=\(entries.count)")
            } catch {
                log("fileops FAIL \(error.localizedDescription)")
            }
            DispatchQueue.main.async {
                finish()
            }
        }
    }
}
