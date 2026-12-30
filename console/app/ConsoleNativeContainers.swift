import SwiftUI
import UIKit

enum NativeContainerRoute: Hashable {
    case mobileGestalt
    case browser(String, String)
}

// MARK: - Containers

struct NativeContainersView: View {
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @State private var customPath = ""
    @State private var didProbe = false

    private var trimmedPath: String {
        customPath.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        List {
            Section {
                LabeledContent("状态", value: worseQuery.ready ? "就绪" : "不可用")
                VStack(alignment: .leading, spacing: 3) {
                    Text("App Group")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(worseQuery.group ?? "无")
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                }
                Button(worseQuery.isProbing ? "正在探活…" : "重新检测并探活") {
                    worseQuery.refresh()
                    if worseQuery.ready {
                        worseQuery.probeAllRoots()
                    }
                }
                .disabled(worseQuery.isProbing)
            } header: {
                Text("worse_query")
            } footer: {
                Text(worseQuery.ready
                     ? "本机实测：App Group 与 Data/System 可用；Applications/SystemGroup 返回 -6。"
                     : "当前签名没有可用的 App Group。")
            }

            Section {
                ForEach(worseQuery.roots) { root in
                    rootRow(root)
                }
            } header: {
                Text("根目录")
            } footer: {
                Text("只列出当前系统实际能打开的容器；失败原因显示在行内。")
            }

            Section {
                NavigationLink(value: NativeContainerRoute.mobileGestalt) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("MobileGestalt")
                        Text("CacheExtra 键值")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!worseQuery.ready)
            } footer: {
                Text("位于 SystemGroup 的 MobileGestalt 缓存仍可通过 worse_query 读写。")
            }

            Section {
                TextField("目录路径", text: $customPath)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                NavigationLink(value: NativeContainerRoute.browser(trimmedPath, "自定义路径")) {
                    Label("打开目录", systemImage: "folder")
                }
                .disabled(trimmedPath.isEmpty || !worseQuery.ready)
            } header: {
                Text("自定义路径")
            } footer: {
                Text("可访问范围仍受 worse_query 限制。")
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("容器")
        .task {
            if !worseQuery.ready { worseQuery.refresh() }
            if !didProbe && worseQuery.ready {
                didProbe = true
                worseQuery.probeAllRoots()
            }
        }
    }

    @ViewBuilder
    private func rootRow(_ root: WorseQueryRoot) -> some View {
        switch worseQuery.probeState(for: root) {
        case .working(let count):
            NavigationLink(value: NativeContainerRoute.browser(root.path, root.title)) {
                rootLabel(root, trailing: "\(count) 项", error: nil)
            }
        case .testing:
            HStack(spacing: 12) {
                rootLabel(root, trailing: nil, error: nil)
                ProgressView()
            }
        case .failed(let message):
            rootLabel(root, trailing: "不可用", error: message)
                .foregroundStyle(.secondary)
        case .untested:
            rootLabel(root, trailing: "未检测", error: nil)
        }
    }

    private func rootLabel(_ root: WorseQueryRoot, trailing: String?,
                           error: String?) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(root.title)
                Text(root.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(root.path)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let error {
                    Text(error)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 1)
    }
}

// MARK: - File browser

struct NativeFileBrowserView: View {
    let path: String
    let title: String

    @EnvironmentObject private var worseQuery: WorseQueryStore
    @State private var entries: [WQEntry] = []
    @State private var loading = true
    @State private var errorMessage = ""
    @State private var showClearConfirm = false

    private var isCachePath: Bool {
        path.hasSuffix("/Library/Caches")
    }

    var body: some View {
        List {
            Section {
                Text(path)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            if loading {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("正在读取目录")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if !errorMessage.isEmpty {
                Section {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Button("重试") {
                        load()
                    }
                }
            } else if entries.isEmpty {
                Section {
                    Text("空目录")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(entries) { entry in
                        if entry.isDirectory {
                            NavigationLink {
                                NativeFileBrowserView(path: entry.path,
                                                      title: entry.displayName)
                            } label: {
                                entryRow(entry)
                            }
                        } else {
                            NavigationLink {
                                NativeFilePreviewView(entry: entry)
                            } label: {
                                entryRow(entry)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    load()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("刷新")
                if isCachePath {
                    Button("清空") {
                        showClearConfirm = true
                    }
                    .disabled(loading)
                }
            }
        }
        .alert("清空缓存目录？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                clearCaches()
            }
        } message: {
            Text("将删除该目录下的所有文件，此操作不可撤销。")
        }
        .task {
            if !worseQuery.ready { worseQuery.refresh() }
            load()
        }
    }

    private func entryRow(_ entry: WQEntry) -> some View {
        HStack(spacing: 12) {
            Image(systemName: entry.isDirectory ? "folder" : "doc")
                .frame(width: 22)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.displayName)
                if entry.isDirectory,
                   let identifier = entry.identifier,
                   identifier != entry.name {
                    Text(entry.name)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else if !entry.isDirectory {
                    Text(fileCaption(entry))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 1)
    }

    private func fileCaption(_ entry: WQEntry) -> String {
        let size = ByteCountFormatter.string(
            fromByteCount: entry.size ?? 0, countStyle: .file)
        guard let modified = entry.modified else { return size }
        return "\(size) · \(Self.dateFormatter.string(from: modified))"
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()

    private func load() {
        loading = true
        errorMessage = ""
        let target = path
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let items = try worseQuery.list(path: target)
                DispatchQueue.main.async {
                    entries = items
                    loading = false
                }
            } catch {
                DispatchQueue.main.async {
                    entries = []
                    errorMessage = error.localizedDescription
                    loading = false
                }
            }
        }
    }

    private func clearCaches() {
        let target = path
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try worseQuery.clearDirectory(path: target)
                DispatchQueue.main.async {
                    load()
                }
            } catch {
                DispatchQueue.main.async {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - File preview

struct NativeFilePreviewView: View {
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
        List {
            Section("文件") {
                LabeledContent("名称", value: entry.displayName)
                LabeledContent("大小", value: sizeText)
                LabeledContent("修改时间", value: dateText)
                if let identifier = entry.identifier {
                    LabeledContent("容器", value: identifier)
                }
            }

            if isLoading {
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("正在读取文件")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if !loadError.isEmpty {
                Section {
                    Text(loadError)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Button("重试") {
                        load()
                    }
                }
            } else {
                contentSection
                actionSection
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle(entry.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !worseQuery.ready { worseQuery.refresh() }
            load()
        }
        .alert("删除此文件？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                deleteFile()
            }
        } message: {
            Text("将从设备中删除 \(entry.name)，此操作不可撤销。")
        }
    }

    @ViewBuilder
    private var contentSection: some View {
        Section("内容") {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 360)
            } else if isText {
                if isEditing {
                    TextEditor(text: $text)
                        .font(.system(.caption, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 300)
                        .disabled(isSaving)
                } else {
                    ScrollView {
                        Text(text)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 360)
                }
            } else {
                ScrollView(.horizontal) {
                    Text(hexPreview)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(.vertical, 2)
                }
                Text("二进制文件只显示前 4 KB 的十六进制预览。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var actionSection: some View {
        Section {
            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if isText {
                if isEditing {
                    Button(isSaving ? "保存中…" : "保存") {
                        saveText()
                    }
                    .disabled(isSaving)
                    Button("取消") {
                        text = originalText
                        isEditing = false
                        statusMessage = ""
                    }
                    .disabled(isSaving)
                } else {
                    Button("编辑文本") {
                        isEditing = true
                        statusMessage = ""
                    }
                }
            }
            Button("删除文件", role: .destructive) {
                showDeleteConfirm = true
            }
            .disabled(isSaving)
        } footer: {
            Text("这些文件属于其他 App 或系统数据；修改前请确认内容。")
        }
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

struct NativeMobileGestaltView: View {
    @EnvironmentObject private var worseQuery: WorseQueryStore
    @StateObject private var model = MobileGestaltModel()
    @State private var keyField = ""
    @State private var valueField = ""
    @State private var advancedNote = ""
    @State private var showRestoreConfirm = false

    var body: some View {
        List {
            Section {
                if model.loading {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("正在读取 MobileGestalt")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    if !model.statusMessage.isEmpty {
                        Text(model.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !model.errorText.isEmpty {
                        Text(model.errorText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            } header: {
                Text("状态")
            } footer: {
                Text("修改后需要重启才能生效。原始缓存会自动备份到 Documents/MobileGestalt.original.plist。")
            }

            Section {
                ForEach(MGPresetCatalog.all) { preset in
                    Toggle(isOn: Binding(
                        get: { model.presetEnabled[preset.id] ?? false },
                        set: { model.setPreset(id: preset.id, enabled: $0) }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title)
                            Text(preset.keys.joined(separator: "  "))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(model.loading || model.keys.isEmpty)
                }
            } header: {
                Text("预设")
            } footer: {
                Text("预设只切换对应 CacheExtra 键；是否生效受硬件和系统限制。")
            }

            Section {
                Button("写入 MobileGestalt") {
                    model.save(using: worseQuery)
                }
                .disabled(!model.dirty || model.saving || model.loading ||
                          model.keys.isEmpty)
                Button("重新读取") {
                    model.load(using: worseQuery)
                }
                .disabled(model.saving || model.loading)
                Button("恢复原始缓存") {
                    showRestoreConfirm = true
                }
                .disabled(!model.backupAvailable || model.saving)
            } header: {
                Text("写入")
            } footer: {
                Text("写入完成后需要重启。")
            }

            Section {
                TextField("CacheExtra key", text: $keyField)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(model.loading || model.keys.isEmpty)
                TextField("值", text: $valueField)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(model.loading || model.keys.isEmpty)
                Button("设置") {
                    advancedNote = model.setValue(key: keyField,
                                                  valueText: valueField)
                        ?? "已修改内存，尚未写入。"
                }
                .disabled(model.keys.isEmpty || model.loading || model.saving)
                if !advancedNote.isEmpty {
                    Text(advancedNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("高级")
            } footer: {
                Text("值留空会删除该键。修改后仍需点击上面的“写入 MobileGestalt”。")
            }

            Section {
                NavigationLink {
                    NativeMGBrowserView(model: model)
                } label: {
                    Text("浏览全部键")
                }
                .disabled(model.loading || model.keys.isEmpty)
            }
        }
        .listStyle(.insetGrouped)
        .nativeListBackground()
        .navigationTitle("MobileGestalt")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !worseQuery.ready { worseQuery.refresh() }
            model.load(using: worseQuery)
        }
        .alert("恢复原始缓存？", isPresented: $showRestoreConfirm) {
            Button("取消", role: .cancel) {}
            Button("恢复", role: .destructive) {
                model.restoreBackup(using: worseQuery)
            }
        } message: {
            Text("将写回备份的 com.apple.MobileGestalt.plist 并重新读取。")
        }
    }
}

struct NativeMGBrowserView: View {
    @ObservedObject var model: MobileGestaltModel
    @State private var searchText = ""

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
        List {
            ForEach(filteredKeys, id: \.self) { key in
                VStack(alignment: .leading, spacing: 3) {
                    Text(key)
                        .font(.system(.caption, design: .monospaced))
                    Text(model.summaries[key] ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                .padding(.vertical, 1)
            }
        }
        .listStyle(.plain)
        .nativeListBackground()
        .navigationTitle("CacheExtra")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜索键或值")
    }
}
