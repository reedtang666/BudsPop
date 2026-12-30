import AppKit
import SwiftUI

/// 原生 macOS 检查更新与版本升级窗口（对齐系统 Sparkle 体验，含「以后自动下载并安装更新」勾选）
@MainActor
public final class UpdateWindowController {
    private var window: NSWindow?
    private let updateManager: UpdateManager

    public init(updateManager: UpdateManager) {
        self.updateManager = updateManager
    }

    public func show() {
        if let existing = window {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let contentView = UpdateSheetView(
            manager: updateManager,
            onClose: { [weak self] in
                self?.close()
            }
        )

        let hosting = NSHostingController(rootView: contentView)
        let win = NSWindow(contentViewController: hosting)
        win.title = "软件更新"
        win.styleMask = [.titled, .closable, .fullSizeContentView]
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.level = .floating
        win.setContentSize(NSSize(width: 520, height: 390))
        win.center()

        self.window = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    public func close() {
        window?.orderOut(nil)
    }
}

private struct UpdateSheetView: View {
    @ObservedObject var manager: UpdateManager
    var onClose: () -> Void

    private var appIconImage: NSImage? {
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: icnsURL)
        {
            return img
        }
        return NSApp.applicationIconImage
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 顶部：应用图标 + 状态标题
            HStack(alignment: .top, spacing: 14) {
                if let icon = appIconImage {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(headerTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(headerSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()
            }
            .padding(.top, 8)

            // 中部：根据状态显示检查中 / 已是最新 / 更新日志 / 错误信息
            centerContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 勾选框：以后自动下载并安装更新
            if showsAutoUpdateCheckbox {
                Toggle("以后自动下载并安装更新", isOn: $manager.autoDownloadAndInstall)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))
                    .foregroundStyle(.primary.opacity(0.88))
            }

            // 底部按钮行
            footerButtons
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, 18)
        .frame(width: 520, height: 390)
    }

    private var showsAutoUpdateCheckbox: Bool {
        switch manager.phase {
        case .available, .downloading, .readyToInstall, .upToDate:
            return true
        default:
            return false
        }
    }

    private var headerTitle: String {
        switch manager.phase {
        case .checking:
            return "正在检查 BudsPop 更新…"
        case .upToDate:
            return "BudsPop 已是最新版本"
        case .available:
            return "发现新版本的 BudsPop"
        case .downloading:
            return "正在下载新版本…"
        case .readyToInstall:
            return "新版本的 BudsPop 可以安装了"
        case .installing:
            return "正在安装更新并重启…"
        case .failed:
            return "检查或下载更新时遇到问题"
        case .idle:
            return "软件更新"
        }
    }

    private var headerSubtitle: String {
        switch manager.phase {
        case .checking:
            return "正在从 GitHub Releases 获取最新版本信息（当前版本 \(manager.currentVersionString)）。"
        case .upToDate(let current):
            return "当前运行的 BudsPop \(current) 已是最新正式版本。"
        case .available(let r):
            return "BudsPop \(r.version.description) 现已发布（您当前为 \(manager.currentVersionString)）。"
        case .downloading(let r, _, let recv, let total):
            let recvMB = Double(recv) / 1_048_576.0
            let totalMB = Double(total) / 1_048_576.0
            if total > 0 {
                return String(format: "正在下载 BudsPop %@（%.2f MB / %.2f MB）…", r.version.description, recvMB, totalMB)
            }
            return "正在下载 BudsPop \(r.version.description)…"
        case .readyToInstall(let r, _):
            return "BudsPop \(r.version.description) 已下载完毕并可以使用。要立刻安装并重启 BudsPop 吗？"
        case .installing:
            return "正在替换应用并移除隔离属性，片刻后将自动重启。"
        case .failed(let msg):
            return msg
        case .idle:
            return "当前版本 \(manager.currentVersionString)"
        }
    }

    @ViewBuilder
    private var centerContent: some View {
        switch manager.phase {
        case .checking, .installing:
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.regular)
                Text(manager.phase == .installing ? "请稍候…" : "正在连接 GitHub Releases…")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        case .upToDate:
            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.green)
                Text("无需更新，尽情享用耳机吧")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        case .available(let release):
            releaseNotesBox(release: release, progress: nil)

        case .downloading(let release, let progress, _, _):
            releaseNotesBox(release: release, progress: progress)

        case .readyToInstall(let release, _):
            releaseNotesBox(release: release, progress: nil)

        case .failed:
            VStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.orange)
                Text("你也可以直接前往 GitHub Releases 或官网手动下载最新 DMG。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        case .idle:
            EmptyView()
        }
    }

    private func releaseNotesBox(release: ReleaseInfo, progress: Double?) -> some View {
        let notesText = ReleaseParser.localizedNotes(from: release.notes)
        return VStack(alignment: .leading, spacing: 10) {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if notesText.isEmpty {
                        Text("本次更新包含稳定性改进与细节优化。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(notesText.components(separatedBy: .newlines).enumerated()), id: \.offset) { _, line in
                            renderNoteLine(line)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.6)
            )

            if let progress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
            }
        }
    }

    @ViewBuilder
    private func renderNoteLine(_ raw: String) -> some View {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed == "---" || trimmed.hasPrefix("```") {
            EmptyView()
        } else if trimmed.hasPrefix("#### ") {
            Text(trimmed.dropFirst(5))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.top, 4)
        } else if trimmed.hasPrefix("### ") {
            Text(trimmed.dropFirst(4))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.primary)
                .padding(.top, 4)
        } else if trimmed.hasPrefix("## ") {
            Text(trimmed.dropFirst(3))
                .font(.system(size: 14.5, weight: .bold))
                .foregroundStyle(.primary)
        } else if trimmed.hasPrefix("- ") {
            HStack(alignment: .top, spacing: 6) {
                Text("•")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                Text(cleanInlineMarkdown(String(trimmed.dropFirst(2))))
                    .font(.system(size: 12))
                    .foregroundStyle(.primary.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Text(cleanInlineMarkdown(trimmed))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func cleanInlineMarkdown(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
    }

    @ViewBuilder
    private var footerButtons: some View {
        switch manager.phase {
        case .available(let release):
            HStack(spacing: 10) {
                Button("跳过这个版本") {
                    manager.skipCurrentAvailableVersion()
                    onClose()
                }
                .controlSize(.regular)

                Spacer()

                Button("稍后提醒") {
                    onClose()
                }
                .controlSize(.regular)

                Button("下载并安装") {
                    manager.startDownload(release: release)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }

        case .downloading:
            HStack {
                Spacer()
                Button("隐藏窗口") {
                    onClose()
                }
                .controlSize(.regular)
            }

        case .readyToInstall(_, let dmgPath):
            HStack(spacing: 10) {
                Button("跳过这个版本") {
                    manager.skipCurrentAvailableVersion()
                    onClose()
                }
                .controlSize(.regular)

                Spacer()

                Button("退出应用时安装") {
                    manager.scheduleInstallOnQuit(dmgPath: dmgPath)
                    onClose()
                }
                .controlSize(.regular)

                Button("安装并重启应用") {
                    manager.installAndRelaunch(dmgPath: dmgPath)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }

        case .failed:
            HStack(spacing: 10) {
                Button("前往 Releases 页面") {
                    NSWorkspace.shared.open(AppLinks.releasesURL)
                    onClose()
                }
                Spacer()
                Button("重试") {
                    Task { await manager.checkForUpdates(interactive: true) }
                }
                Button("关闭") {
                    onClose()
                }
                .buttonStyle(.borderedProminent)
            }

        case .checking, .upToDate, .installing, .idle:
            HStack {
                Spacer()
                Button("好") {
                    onClose()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
        }
    }
}
