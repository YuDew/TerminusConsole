import SwiftUI
import UIKit

struct SpringBoardView: View {
    @EnvironmentObject private var session: ConsoleSession
    @State private var selectedFeature: ConsoleSpringFeature?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ConsolePageHeader(
                    eyebrow: "SPRINGBOARD / REMOTECALL",
                    title: "桌面效果",
                    subtitle: "通过 Terminus Duo RemoteCall 在 SpringBoard 内创建一次性效果。"
                )
                usageCard
                ForEach(ConsoleSpringFeature.all) { feature in
                    Button {
                        selectedFeature = feature
                    } label: {
                        featureRow(feature)
                    }
                    .buttonStyle(.plain)
                }
                noteCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
        .sheet(item: $selectedFeature) { feature in
            SpringFeatureSheet(feature: feature)
                .environmentObject(session)
        }
    }

    private var usageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: session.remoteUsedThisBoot ? "exclamationmark.triangle.fill" : "bolt.badge.clock.fill")
                    .foregroundStyle(session.remoteUsedThisBoot ? ConsoleTheme.amber : ConsoleTheme.accent)
                Text(session.remoteUsedThisBoot ? "本次启动周期已使用" : "每个启动周期一次")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ConsoleTheme.text)
                Spacer()
                ConsoleStatusPill(
                    text: session.remoteUsedThisBoot ? "USED" : "READY",
                    color: session.remoteUsedThisBoot ? ConsoleTheme.amber : ConsoleTheme.accent
                )
            }
            Text(session.remoteUsedThisBoot
                 ? "RemoteCall 已经在本启动周期运行过。重启 iPhone 后才能再次部署 SpringBoard 效果。内核读写同样需要重启后重新初始化。"
                 : "RemoteCall 会建立启动周期级的 SpringBoard 会话。部署成功后 App 会退出到桌面查看效果；下一次部署前需要重启 iPhone。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }

    private func featureRow(_ feature: ConsoleSpringFeature) -> some View {
        HStack(alignment: .top, spacing: 13) {
            ConsoleIconTile(icon: feature.icon, colors: feature.colors, size: 46)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(feature.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(ConsoleTheme.text)
                    Text("0\(feature.module)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(ConsoleTheme.tertiary)
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ConsoleTheme.tertiary)
                }
                Text(feature.subtitle)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.secondary)
                Text(feature.detail)
                    .font(.caption2)
                    .foregroundStyle(ConsoleTheme.tertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .consoleCard(padding: 14)
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("为什么只有一次？", systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ConsoleTheme.text)
            Text("Terminus 的 Duo RemoteCall 以目标线程异常与 PAC 上下文为基础，每次运行都会留下需要重启才能清除的 boot-scoped 状态。这个 App 只调度已经存在的 RemoteCall 功能，不试图跨启动周期复用。")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
    }
}

struct SpringFeatureSheet: View {
    let feature: ConsoleSpringFeature

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: ConsoleSession
    @State private var option = 0
    @State private var accent = 0
    @State private var text = "保持热爱"
    @State private var fontName: String = ConsoleFontCatalog.available.first?.id
        ?? "PingFangSC-Semibold"

    private var chosenAccent: ConsoleAccent {
        let index = min(max(accent, 0), ConsoleAccent.all.count - 1)
        return ConsoleAccent.all[index]
    }

    private var trimmedText: String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "保持热爱" : value
    }

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    optionsCard
                    runCard
                    noteCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(session.remoteRunning)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 13) {
            ConsoleIconTile(icon: feature.icon, colors: feature.colors, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text("DEPLOY / SPRINGBOARD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2.2)
                    .foregroundStyle(ConsoleTheme.accent)
                Text(feature.title)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(ConsoleTheme.text)
                Text(feature.subtitle)
                    .font(.footnote)
                    .foregroundStyle(ConsoleTheme.secondary)
            }
            Spacer(minLength: 8)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(ConsoleTheme.text)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(ConsoleTheme.surfaceStrong))
                    .overlay(Circle().stroke(ConsoleTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(session.remoteRunning)
        }
    }

    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            ConsoleSectionTitle(text: "OPTIONS")
            optionsContent
            Text(feature.detail)
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .consoleCard()
        .disabled(session.remoteRunning)
    }

    @ViewBuilder
    private var optionsContent: some View {
        switch feature.options {
        case .glyph:
            Text("选择悬浮图标")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.tertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(ConsoleAssets.overlayOptions) { item in
                        ConsoleImageOptionTile(option: item,
                                               width: 64,
                                               height: 64,
                                               selected: option == item.id) {
                            option = item.id
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        case .quickBall:
            HStack(spacing: 24) {
                VStack(spacing: 6) {
                    if let image = ConsoleAssets.plugin("ball_lock") {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 58, height: 58)
                    }
                    Text("锁屏")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                }
                VStack(spacing: 6) {
                    if let image = ConsoleAssets.plugin("ball_respring") {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 58, height: 58)
                    }
                    Text("重启桌面")
                        .font(.caption)
                        .foregroundStyle(ConsoleTheme.secondary)
                }
                Spacer()
            }
        case .clock:
            ZStack {
                if let card = ConsoleAssets.plugin("hud_card") {
                    Image(uiImage: card)
                        .resizable()
                        .scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.black.opacity(0.5))
                }
                VStack(spacing: 4) {
                    Text("09:41")
                        .font(.system(size: 38, weight: .semibold, design: .rounded))
                    Text("星期一 · 1月1日")
                        .font(.caption)
                }
                .foregroundStyle(.white)
            }
            .frame(maxWidth: 320)
            .frame(maxWidth: .infinity, alignment: .center)
        case .decoration:
            Text("选择装饰风格")
                .font(.caption)
                .foregroundStyle(ConsoleTheme.tertiary)
            HStack(spacing: 18) {
                ForEach(ConsoleAssets.decorationOptions) { item in
                    ConsoleImageOptionTile(option: item,
                                           width: 74,
                                           height: 132,
                                           selected: option == item.id) {
                        option = item.id
                    }
                }
                Spacer()
            }
        case .fontCard:
            Picker("字体", selection: $fontName) {
                ForEach(ConsoleFontCatalog.available) { font in
                    Text(font.title).tag(font.id)
                }
            }
            .pickerStyle(.menu)
            .tint(ConsoleTheme.accent)

            TextField("输入文字", text: $text)
                .font(.system(size: 15, weight: .medium, design: .rounded))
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
                .autocorrectionDisabled()
                .onChange(of: text) { _, newValue in
                    if newValue.count > 20 {
                        text = String(newValue.prefix(20))
                    }
                }

            VStack(alignment: .leading, spacing: 8) {
                Text("文字颜色 / SpringBoard 强调色")
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.tertiary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        ForEach(ConsoleAccent.all) { item in
                            Button {
                                accent = item.id
                            } label: {
                                VStack(spacing: 4) {
                                    Circle()
                                        .fill(item.color)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white.opacity(0.9),
                                                        lineWidth: accent == item.id ? 2 : 0)
                                        )
                                    Text(item.title)
                                        .font(.caption2)
                                        .foregroundStyle(accent == item.id ? ConsoleTheme.text : ConsoleTheme.tertiary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            fontPreview
        }
    }

    private var fontPreview: some View {
        ZStack {
            if let card = ConsoleAssets.plugin("hud_card") {
                Image(uiImage: card)
                    .resizable()
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.black.opacity(0.65))
            }
            Text(trimmedText)
                .font(.custom(fontName, size: 30))
                .foregroundStyle(chosenAccent.color)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 34)
                .padding(.vertical, 24)
        }
        .frame(maxWidth: 330)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: runIcon)
                    .foregroundStyle(runColor)
                Text(runStatusText)
                    .font(.subheadline)
                    .foregroundStyle(runColor)
                Spacer()
                if session.remoteRunning {
                    ProgressView()
                        .tint(ConsoleTheme.accent)
                }
            }
            if session.remoteUsedThisBoot && !session.remoteRunning && session.remoteError.isEmpty {
                Text("本次启动周期已经使用过 RemoteCall。重启设备后可再次部署。")
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !session.remoteError.isEmpty {
                Text(session.remoteError)
                    .font(.caption)
                    .foregroundStyle(ConsoleTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ConsoleActionButton(
                title: session.remoteRunning ? "部署中…" : "部署到 SpringBoard",
                icon: "bolt.fill",
                style: .primary,
                enabled: !session.remoteUsedThisBoot && !session.remoteRunning,
                busy: session.remoteRunning
            ) {
                session.runRemote(feature,
                                  option: option,
                                  accent: accent,
                                  text: trimmedText,
                                  fontName: fontName)
            }
            Text("部署成功后 App 会挂起并退出，请回到桌面查看效果。")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
        }
        .consoleCard()
    }

    private var runIcon: String {
        if session.remoteRunning { return "gearshape.2.fill" }
        if session.remoteUsedThisBoot { return "exclamationmark.triangle.fill" }
        return "bolt.circle.fill"
    }

    private var runColor: Color {
        if session.remoteRunning { return ConsoleTheme.amber }
        if session.remoteUsedThisBoot { return ConsoleTheme.amber }
        return ConsoleTheme.accent
    }

    private var runStatusText: String {
        if session.remoteRunning {
            return ConsoleSession.remotePhaseText(session.remotePhaseRaw)
        }
        if session.remoteUsedThisBoot {
            return session.remoteError.isEmpty ? "本次启动周期已使用" : "部署失败"
        }
        return "准备就绪"
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("限制", systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ConsoleTheme.text)
            Text(feature.limitation)
                .font(.caption)
                .foregroundStyle(ConsoleTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("目标：\(ConsoleDeviceInfo.summary) · 启动周期 \(ConsoleDeviceInfo.bootUUID.prefix(8))…")
                .font(.caption2)
                .foregroundStyle(ConsoleTheme.tertiary)
                .monospaced()
        }
        .consoleCard()
    }
}

struct ConsoleImageOptionTile: View {
    let option: ConsoleImageOption
    let width: CGFloat
    let height: CGFloat
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Group {
                    if let image = option.image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    } else {
                        Image(systemName: "questionmark")
                            .font(.title3)
                            .foregroundStyle(ConsoleTheme.secondary)
                    }
                }
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(selected ? ConsoleTheme.accent : Color.clear,
                                lineWidth: 2.5)
                )
                Text(option.title)
                    .font(.caption2)
                    .foregroundStyle(selected ? ConsoleTheme.text : ConsoleTheme.tertiary)
            }
            .padding(7)
            .background(
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(selected ? ConsoleTheme.accent.opacity(0.12) : ConsoleTheme.surface)
            )
        }
        .buttonStyle(.plain)
    }
}
