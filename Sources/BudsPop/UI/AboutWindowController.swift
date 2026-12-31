import AppKit
import SwiftUI

/// 原生 macOS「关于 BudsPop」窗口（含版本信息、官网、GitHub 仓库与检查更新直达入口）
@MainActor
public final class AboutWindowController {
    private var window: NSWindow?
    private let updateManager: UpdateManager
    private let onCheckForUpdates: () -> Void

    public init(updateManager: UpdateManager, onCheckForUpdates: @escaping () -> Void) {
        self.updateManager = updateManager
        self.onCheckForUpdates = onCheckForUpdates
    }

    public func show() {
        if let existing = window {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let contentView = AboutBudsPopView(
            version: updateManager.currentVersionString,
            build: updateManager.currentBuildString,
            onCheckForUpdates: { [weak self] in
                self?.close()
                self?.onCheckForUpdates()
            }
        )

        let hosting = NSHostingController(rootView: contentView)
        let win = NSWindow(contentViewController: hosting)
        win.title = "关于 BudsPop"
        win.styleMask = [.titled, .closable, .fullSizeContentView]
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.level = .floating
        win.setContentSize(NSSize(width: 344, height: 346))
        win.center()

        self.window = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    public func close() {
        window?.orderOut(nil)
    }
}

private struct AboutBudsPopView: View {
    let version: String
    let build: String
    let onCheckForUpdates: () -> Void

    private var appIconImage: NSImage? {
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: icnsURL)
        {
            return img
        }
        return NSApp.applicationIconImage
    }

    var body: some View {
        VStack(spacing: 14) {
            if let icon = appIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.28), radius: 10, y: 5)
                    .padding(.top, 12)
            }

            VStack(spacing: 4) {
                Text("BudsPop")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Text("版本 \(version) (\(build))")
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Text("专为 OPPO、OnePlus、realme 与 Sony（MDR v2）耳机打造的原生 macOS 电量弹窗与控制中心。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 14)

            // 官网 / GitHub / 检查更新 / 问题反馈
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    linkButton(title: "官方网站", url: AppLinks.websiteURL)
                    linkButton(title: "GitHub 仓库", url: AppLinks.githubURL)
                }

                HStack(spacing: 8) {
                    Button(action: onCheckForUpdates) {
                        Text("检查更新…")
                            .font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(Color.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)

                    linkButton(title: "反馈问题", url: AppLinks.issuesURL)
                }
            }
            .padding(.top, 2)

            Spacer(minLength: 2)

            VStack(spacing: 3) {
                Text("MIT 开源协议 · 100% 离线原生 Swift")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                Text("独立开源项目，与 OPPO / OnePlus / realme / Apple 无隶属关系")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(width: 344, height: 346)
    }

    private func linkButton(title: String, url: URL) -> some View {
        Button {
            NSWorkspace.shared.open(url)
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary.opacity(0.88))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6.5)
                .background(Color.primary.opacity(0.075), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
