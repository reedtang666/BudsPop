import AppKit
import SwiftUI

/// 无边框、不抢焦点、支持底部毛玻璃卡片 & 顶部刘海胶囊双样式的悬浮面板控制器
@MainActor
public final class PopupWindowController {
    private let store: EarbudStore
    private let onToggleConnect: () -> Void
    private let onSelectNoiseMode: (NoiseControlMode) -> Void

    private var panel: NSPanel?
    private var currentStyle: PopupStyle?
    private var dismissWorkItem: DispatchWorkItem?
    private var isHovering: Bool = false

    private let cardSize = NSSize(width: 348, height: 416)
    private let notchSize = NSSize(width: 380, height: 68)

    public init(
        store: EarbudStore,
        onToggleConnect: @escaping () -> Void,
        onSelectNoiseMode: @escaping (NoiseControlMode) -> Void
    ) {
        self.store = store
        self.onToggleConnect = onToggleConnect
        self.onSelectNoiseMode = onSelectNoiseMode
    }

    public func showPopup(autoDismiss: Bool = true, isPreview: Bool = false) {
        // 全屏防打扰：非手动预览且当前活跃屏幕处于全屏隐藏菜单栏状态时跳过弹窗
        if !isPreview && store.disableInFullscreen && isActiveScreenFullscreen() {
            return
        }

        dismissWorkItem?.cancel()

        let style = store.popupStyle
        let panel = ensurePanel(for: style)
        let targetFrame = computeTargetFrame(for: style)

        if !panel.isVisible {
            var startFrame = targetFrame
            startFrame.origin.y += (style == .notch ? 18 : -26)
            panel.setFrame(startFrame, display: false)
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()

            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.26
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
                panel.animator().setFrame(targetFrame, display: true)
                panel.animator().alphaValue = 1.0
            }
        } else {
            panel.setFrame(targetFrame, display: true)
            panel.orderFrontRegardless()
        }

        store.isPopupVisible = true
        if autoDismiss {
            scheduleAutoDismiss()
        }
    }

    public func hidePopup() {
        dismissWorkItem?.cancel()
        guard let panel, panel.isVisible else {
            store.isPopupVisible = false
            return
        }

        let style = currentStyle ?? store.popupStyle
        var endFrame = panel.frame
        endFrame.origin.y += (style == .notch ? 14 : -22)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(endFrame, display: true)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                panel.orderOut(nil)
                self?.store.isPopupVisible = false
            }
        })
    }

    private func scheduleAutoDismiss() {
        dismissWorkItem?.cancel()
        guard !isHovering else { return }
        let delay = max(store.autoDismissSeconds, 2.0)
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                self?.hidePopup()
            }
        }
        dismissWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func ensurePanel(for style: PopupStyle) -> NSPanel {
        if let existing = panel, currentStyle == style {
            return existing
        }

        // 若用户切换了弹窗样式，重建内容与窗口尺寸
        panel?.orderOut(nil)
        let size = (style == .notch) ? notchSize : cardSize

        let newPanel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isFloatingPanel = true
        newPanel.level = .statusBar
        newPanel.backgroundColor = .clear
        newPanel.isOpaque = false
        newPanel.hasShadow = true
        newPanel.hidesOnDeactivate = false
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        newPanel.isMovableByWindowBackground = (style == .card)

        let hoverHandler: (Bool) -> Void = { [weak self] hovering in
            guard let self else { return }
            self.isHovering = hovering
            if hovering {
                self.dismissWorkItem?.cancel()
            } else if self.store.isPopupVisible {
                self.scheduleAutoDismiss()
            }
        }

        let rootView: AnyView
        switch style {
        case .card:
            rootView = AnyView(
                AirPodsCardView(
                    store: store,
                    onClose: { [weak self] in self?.hidePopup() },
                    onToggleConnect: onToggleConnect,
                    onSelectNoiseMode: onSelectNoiseMode,
                    onHoverChanged: hoverHandler
                )
            )
        case .notch:
            rootView = AnyView(
                NotchCapsuleView(
                    store: store,
                    onClose: { [weak self] in self?.hidePopup() },
                    onHoverChanged: hoverHandler
                )
            )
        }

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: size)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        newPanel.contentView = hostingView

        self.panel = newPanel
        self.currentStyle = style
        return newPanel
    }

    private func activeScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
    }

    /// 零权限检测全屏空间：macOS 原生全屏应用会隐藏顶部菜单栏（visibleFrame.maxY 贴近 frame.maxY）
    private func isActiveScreenFullscreen() -> Bool {
        guard let screen = activeScreen() else { return false }
        let topBarHeight = screen.frame.maxY - screen.visibleFrame.maxY
        return topBarHeight < 2.0
    }

    private func computeTargetFrame(for style: PopupStyle) -> NSRect {
        let size = (style == .notch) ? notchSize : cardSize
        guard let screen = activeScreen() else {
            return NSRect(x: 400, y: 120, width: size.width, height: size.height)
        }

        switch style {
        case .card:
            let visible = screen.visibleFrame
            let x = visible.midX - size.width / 2
            let y = visible.minY + 26
            return NSRect(x: x, y: y, width: size.width, height: size.height)

        case .notch:
            // 始终弹出在当前活跃屏幕（鼠标所在屏/主屏）正上方菜单栏下沿，外接显示器也能直接看到
            let topY: CGFloat = screen.safeAreaInsets.top > 0
                ? (screen.frame.maxY - screen.safeAreaInsets.top - 8)
                : (screen.visibleFrame.maxY - 10)
            let x = screen.frame.midX - size.width / 2
            let y = topY - size.height
            return NSRect(x: x, y: y, width: size.width, height: size.height)
        }
    }
}
