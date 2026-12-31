import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@main
@MainActor
final class BudsPopApp: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var store: EarbudStore!
    private var monitor: BluetoothMonitor!
    private var popupController: PopupWindowController!
    private var updateManager: UpdateManager!
    private var updateWindowController: UpdateWindowController!
    private var aboutWindowController: AboutWindowController!
    private var hotKeyManager: GlobalHotKeyManager!
    private var cancellables = Set<AnyCancellable>()
    private var appearanceObservation: NSKeyValueObservation?

    static func main() {
        let app = NSApplication.shared
        let delegate = BudsPopApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        store = EarbudStore()
        updateManager = UpdateManager()
        updateWindowController = UpdateWindowController(updateManager: updateManager)
        aboutWindowController = AboutWindowController(
            updateManager: updateManager,
            onCheckForUpdates: { [weak self] in
                self?.triggerCheckForUpdates()
            }
        )
        updateManager.onShouldPresentUpdateWindow = { [weak self] in
            self?.updateWindowController.show()
        }
        monitor = BluetoothMonitor(store: store)
        popupController = PopupWindowController(
            store: store,
            onToggleConnect: { [weak self] in
                self?.monitor.toggleClassicConnection()
            },
            onSelectNoiseMode: { [weak self] mode in
                self?.monitor.setNoiseControl(mode: mode)
            }
        )

        monitor.onLidOpened = { [weak self] in
            self?.popupController.showPopup(autoDismiss: true)
        }
        monitor.onLidClosed = { [weak self] in
            self?.popupController.hidePopup()
        }
        monitor.onLowBatteryAlert = { [weak self] in
            self?.popupController.showPopup(autoDismiss: true)
        }

        hotKeyManager = GlobalHotKeyManager(
            onTrigger: { [weak self] in
                self?.handleGlobalHotKey()
            },
            onToggleANC: { [weak self] in
                self?.handleToggleANCHotKey()
            }
        )
        hotKeyManager.setEnabled(store.enableGlobalHotKey)
        store.$enableGlobalHotKey
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                self?.hotKeyManager.setEnabled(enabled)
            }
            .store(in: &cancellables)

        setupMenuBar()
        observeStatusBarDisplay()
        updateManager.startBackgroundChecks()
    }

    func applicationWillTerminate(_ notification: Notification) {
        updateManager?.stopBackgroundChecks()
        updateManager?.performPendingInstallOnQuitIfNeeded()
        hotKeyManager?.unregister()
        monitor?.shutdown()
    }

    private func triggerCheckForUpdates() {
        popover.performClose(nil)
        updateWindowController.show()
        Task { [weak self] in
            await self?.updateManager.checkForUpdates(interactive: true)
        }
    }

    private func openAboutWindow() {
        popover.performClose(nil)
        aboutWindowController.show()
    }

    private func handleGlobalHotKey() {
        if store.isPopupVisible {
            popupController.hidePopup()
            return
        }
        if store.isConnectedClassic {
            monitor.manualRefreshBattery()
        } else if !store.hasAnyBattery {
            store.loadDemoData()
        }
        popupController.showPopup(autoDismiss: true, isPreview: true)
    }

    private func handleToggleANCHotKey() {
        guard store.isConnectedClassic, store.capabilities.supportsANC else {
            return
        }
        let nextMode: NoiseControlMode = (store.noiseMode == .transparency) ? .noiseCancellation : .transparency
        monitor.setNoiseControl(mode: nextMode)
        let label = (nextMode == .transparency && store.protocolKind == .sonyMDRv2) ? "环境声" : nextMode.title
        store.showNotice("已切换至\(label)", duration: 2.0)
        popupController.showPopup(autoDismiss: true, isPreview: true)
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.imagePosition = .imageOnly
            button.action = #selector(toggleMenuPopover(_:))
            button.target = self
            appearanceObservation = button.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.updateStatusBarIcon()
                }
            }
        }

        popover = NSPopover()
        popover.behavior = .transient
        let hosting = NSHostingController(
            rootView: MenuBarPopoverView(
                store: store,
                updateManager: updateManager,
                onPreviewPopup: { [weak self] in
                    guard let self else { return }
                    if !self.store.hasAnyBattery {
                        self.store.loadDemoData()
                    }
                    self.popover.performClose(nil)
                    self.popupController.showPopup(autoDismiss: true, isPreview: true)
                },
                onPreviewPopupKeepOpen: { [weak self] in
                    guard let self else { return }
                    if !self.store.hasAnyBattery {
                        self.store.loadDemoData()
                    }
                    self.popupController.showPopup(autoDismiss: true, isPreview: true)
                },
                onToggleConnect: { [weak self] in
                    self?.monitor.toggleClassicConnection()
                },
                onRefreshBattery: { [weak self] in
                    self?.monitor.manualRefreshBattery()
                },
                onSelectDevice: { [weak self] addr in
                    self?.monitor.selectDevice(address: addr)
                },
                onSelectNoiseMode: { [weak self] mode in
                    self?.monitor.setNoiseControl(mode: mode)
                },
                onSelectNoiseDepth: { [weak self] depth in
                    self?.monitor.setNoiseControl(mode: .noiseCancellation, depth: depth)
                },
                onSelectAmbientLevel: { [weak self] level in
                    self?.monitor.setAmbientLevel(level)
                },
                onToggleFocusOnVoice: { [weak self] enabled in
                    self?.monitor.setFocusOnVoice(enabled)
                },
                onSelectSonyEQ: { [weak self] preset in
                    self?.monitor.setSonyEQPreset(preset)
                },
                onToggleSonyDSEE: { [weak self] enabled in
                    self?.monitor.setSonyDSEE(enabled)
                },
                onSelectSonyQuality: { [weak self] quality in
                    self?.monitor.setSonyConnectionQuality(quality)
                },
                onPowerOffHeadphone: { [weak self] in
                    self?.monitor.powerOffSonyHeadphone()
                },
                onSelectSpatialAudio: { [weak self] mode in
                    self?.monitor.setSpatialAudio(mode)
                },
                onToggleGameMode: { [weak self] enabled in
                    self?.monitor.setGameMode(enabled)
                },
                onToggleWearDetection: { [weak self] enabled in
                    self?.monitor.setWearDetection(enabled)
                },
                onToggleDualConnection: { [weak self] enabled in
                    self?.monitor.setDualConnection(enabled)
                },
                onPickCustomImage: { [weak self] in
                    self?.pickCustomThemeImage()
                },
                onCheckForUpdates: { [weak self] in
                    self?.triggerCheckForUpdates()
                },
                onOpenAbout: { [weak self] in
                    self?.openAboutWindow()
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
        hosting.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hosting
    }

    private func observeStatusBarDisplay() {
        let twsBatteryPub = Publishers.CombineLatest4(
            store.$leftBattery,
            store.$caseBattery,
            store.$isCaseBatteryStale,
            store.$rightBattery
        )
        let overEarPub = Publishers.CombineLatest(store.$formFactor, store.$singleBattery)
        Publishers.CombineLatest4(store.$isConnectedClassic, store.$menuBarStyle, twsBatteryPub, overEarPub)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _, _, _ in
                self?.updateStatusBarIcon()
            }
            .store(in: &cancellables)

        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateStatusBarIcon()
            }
        }

        updateStatusBarIcon()
    }

    private func updateStatusBarIcon() {
        guard let button = statusItem.button else { return }
        let isDarkBar = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let image = MenuBarIconRenderer.render(
            style: store.menuBarStyle,
            formFactor: store.formFactor,
            connected: store.isConnectedClassic,
            left: store.leftBattery,
            caseBattery: store.caseBattery,
            caseStale: store.isCaseBatteryStale,
            right: store.rightBattery,
            singleBattery: store.singleBattery,
            isDarkBar: isDarkBar
        )
        button.title = ""
        button.image = image
    }

    @objc private func toggleMenuPopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func pickCustomThemeImage() {
        popover.performClose(nil)
        let panel = NSOpenPanel()
        panel.title = "选择弹窗主题图片或 GIF 动图"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.png, .jpeg, .gif, .heic, .webP]
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            if store.formFactor == .overEar {
                store.overEarCustomThemeImagePath = url.path
                store.overEarTheme = .custom
            } else {
                store.customThemeImagePath = url.path
                store.popupTheme = .custom
            }
            if !store.hasAnyBattery {
                store.loadDemoData()
            }
            popupController.showPopup(autoDismiss: true, isPreview: true)
        }
    }
}
