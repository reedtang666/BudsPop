import AppKit
import SwiftUI

private enum MenuPage {
    case main
    case moreControls
    case settings
}

public struct MenuBarPopoverView: View {
    @ObservedObject public var store: EarbudStore
    @ObservedObject public var updateManager: UpdateManager
    public var onPreviewPopup: () -> Void
    public var onToggleConnect: () -> Void
    public var onRefreshBattery: () -> Void
    public var onSelectDevice: (String) -> Void
    public var onSelectNoiseMode: (NoiseControlMode) -> Void
    public var onSelectNoiseDepth: (NoiseDepth) -> Void
    public var onSelectSpatialAudio: (SpatialAudioMode) -> Void
    public var onToggleGameMode: (Bool) -> Void
    public var onToggleWearDetection: (Bool) -> Void
    public var onToggleDualConnection: (Bool) -> Void
    public var onPickCustomImage: () -> Void
    public var onCheckForUpdates: () -> Void
    public var onOpenAbout: () -> Void
    public var onQuit: () -> Void

    @State private var page: MenuPage = .main
    @State private var showDebugLogs: Bool = false

    public var body: some View {
        Group {
            switch page {
            case .main:
                mainPage
            case .moreControls:
                moreControlsPage
            case .settings:
                settingsPage
            }
        }
        .padding(16)
        .frame(width: 312)
        .animation(.easeInOut(duration: 0.18), value: page)
        .animation(.easeInOut(duration: 0.18), value: store.transientNotice)
    }

    private var hasAnyAdvancedControl: Bool {
        let c = store.capabilities
        return c.supportsSpatialAudio || c.supportsGameMode || c.supportsWearDetection || c.supportsMultiConnect
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.09))
            .frame(height: 0.5)
    }

    // =========================================================================
    // MARK: - 页面 1：极简主控页（高频操作，去 AI 味、原生克制）
    // =========================================================================
    private var mainPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 1. 极简顶部头（无发光大圆球）
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    if store.availableDevices.count > 1 {
                        Menu {
                            ForEach(store.availableDevices) { dev in
                                Button(action: { onSelectDevice(dev.address) }) {
                                    HStack {
                                        Text(dev.name + (dev.isConnected ? "（已连接）" : ""))
                                        if dev.address == store.deviceAddress {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(store.deviceName)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(store.deviceName)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 5) {
                        Circle()
                            .fill(statusDotColor)
                            .frame(width: 5.5, height: 5.5)
                        Text(statusSubtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(isErrorState ? .orange : .secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Button(action: onRefreshBattery) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 26, height: 24)
                            .background(Color.primary.opacity(0.07), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("刷新电量与耳机状态")

                    Button(action: onToggleConnect) {
                        Text(store.isConnectedClassic ? "断开" : "连接")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(store.isConnectedClassic ? Color.primary.opacity(0.85) : Color.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(store.isConnectedClassic ? Color.primary.opacity(0.10) : Color.accentColor)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // 2. 三电指标区（左耳 · 充电盒 · 右耳）
            HStack(spacing: 8) {
                batteryCell(title: "左耳", reading: store.leftBattery, isStale: false)
                batteryCell(
                    title: store.isCaseBatteryStale ? "充电盒·上次" : "充电盒",
                    reading: store.caseBattery,
                    isStale: store.isCaseBatteryStale
                )
                batteryCell(title: "右耳", reading: store.rightBattery, isStale: false)
            }

            // 3. 噪声控制（一体分段槽 + 极简文字深度槽）
            if store.capabilities.supportsANC {
                hairline
                noiseControlSection
            }

            // 轻提示胶囊（如未佩戴耳机切换降噪）
            if let notice = store.transientNotice {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(notice)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(2)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.orange.opacity(0.90), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // 4. 更多控制入口（零装饰前缀图标，点击滑入二级页）
            if hasAnyAdvancedControl {
                hairline
                Button(action: { page = .moreControls }) {
                    HStack {
                        Text("更多控制")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(advancedSummary.isEmpty ? "空间音频 · 双连" : advancedSummary)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            hairline

            // 5. 极简底栏（预览弹窗 · 设置… · 更多菜单 ⋯）
            HStack {
                Button(action: onPreviewPopup) {
                    HStack(spacing: 5) {
                        Image(systemName: "macwindow")
                            .font(.system(size: 11))
                        Text("预览弹窗")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                HStack(spacing: 12) {
                    Button(action: { page = .settings }) {
                        HStack(spacing: 4) {
                            Image(systemName: "gearshape")
                                .font(.system(size: 11.5))
                            Text("设置…")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Menu {
                        Button(updateManager.hasUpdateBadge ? "发现新版本，立即查看…" : "检查更新…") {
                            onCheckForUpdates()
                        }
                        Button("关于 BudsPop") {
                            onOpenAbout()
                        }
                        Divider()
                        Button("访问官网 (budspop.vercel.app)") {
                            NSWorkspace.shared.open(AppLinks.websiteURL)
                        }
                        Button("GitHub 开源仓库") {
                            NSWorkspace.shared.open(AppLinks.githubURL)
                        }
                        Divider()
                        Button("退出 BudsPop") {
                            onQuit()
                        }
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            if updateManager.hasUpdateBadge {
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 5.5, height: 5.5)
                                    .offset(x: 2, y: -1)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("检查更新、关于 BudsPop 与退出")
                }
            }
        }
    }

    private func batteryCell(title: String, reading: BatteryReading?, isStale: Bool) -> some View {
        let barColor = isStale ? Color.secondary.opacity(0.55) : batteryColor(for: reading)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if reading?.isCharging == true && !isStale {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.green)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 1) {
                if let r = reading {
                    Text("\(r.level)")
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .monospacedDigit()
                    Text("%")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text("--")
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            .opacity(isStale ? 0.55 : 1.0)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.10))
                    if let r = reading {
                        Capsule()
                            .fill(barColor)
                            .frame(width: max(3, geo.size.width * CGFloat(r.level) / 100.0))
                            .animation(.easeOut(duration: 0.35), value: r.level)
                    }
                }
            }
            .frame(height: 3)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private var visibleNoiseModes: [NoiseControlMode] {
        NoiseControlMode.allCases.filter { mode in
            mode != .adaptive || store.capabilities.supportsAdaptiveANC
        }
    }

    private var noiseControlSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("噪声控制")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if store.noiseMode == .noiseCancellation && store.capabilities.supportsNoiseDepth {
                    Text("\(store.noiseDepth.title)降噪")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            // 主模式：干净的 4 格一体分段槽
            HStack(spacing: 3) {
                ForEach(visibleNoiseModes) { mode in
                    let active = (store.noiseMode == mode)
                    Button(action: { onSelectNoiseMode(mode) }) {
                        Text(mode.title)
                            .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? Color.white : Color.primary.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                    .fill(active ? Color.accentColor : Color.clear)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            // 降噪深度：极简文字分段槽（无冗余彩色）
            if store.noiseMode == .noiseCancellation && store.capabilities.supportsNoiseDepth {
                HStack(spacing: 2) {
                    ForEach(NoiseDepth.allCases) { depth in
                        let selected = (store.noiseDepth == depth)
                        Button(action: { onSelectNoiseDepth(depth) }) {
                            Text(depth.title)
                                .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Color.primary : Color.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(selected ? Color.primary.opacity(0.14) : Color.clear)
                                )
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2.5)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .opacity(store.linkPhase == .connected ? 1.0 : 0.6)
        .animation(.easeInOut(duration: 0.18), value: store.noiseMode)
    }

    // =========================================================================
    // MARK: - 页面 2：更多耳机控制（空间音频 / 游戏低延迟 / 佩戴检测 / 双设备列表）
    // =========================================================================
    private var moreControlsPage: some View {
        VStack(alignment: .leading, spacing: 13) {
            subpageHeader(title: "更多控制", trailing: EmptyView())
            hairline

            if store.capabilities.supportsSpatialAudio {
                VStack(alignment: .leading, spacing: 6) {
                    Text("空间音频")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 2) {
                        ForEach(SpatialAudioMode.allCases) { mode in
                            let active = (store.spatialAudio == mode)
                            Button(action: { onSelectSpatialAudio(mode) }) {
                                Text(mode.title)
                                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? Color.primary : Color.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                            .fill(active ? Color.primary.opacity(0.15) : Color.clear)
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2.5)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                }
            }

            VStack(spacing: 10) {
                if store.capabilities.supportsGameMode {
                    cleanToggleRow("游戏低延迟", isOn: Binding(get: { store.gameMode }, set: { onToggleGameMode($0) }))
                }
                if store.capabilities.supportsWearDetection {
                    cleanToggleRow("佩戴检测", isOn: Binding(get: { store.wearDetection }, set: { onToggleWearDetection($0) }))
                }
                if store.capabilities.supportsMultiConnect {
                    cleanToggleRow("设备双连", isOn: Binding(get: { store.dualConnection }, set: { onToggleDualConnection($0) }))
                }
            }

            if store.capabilities.supportsMultiConnect && !store.connectedHosts.isEmpty {
                hairline
                VStack(alignment: .leading, spacing: 6) {
                    Text("双联设备")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 5) {
                        ForEach(store.connectedHosts) { host in
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(host.isConnected ? Color.green : Color.secondary.opacity(0.35))
                                    .frame(width: 6, height: 6)
                                Text(host.name)
                                    .font(.system(size: 11.5, weight: host.isConnected ? .medium : .regular))
                                    .foregroundStyle(host.isConnected ? .primary : .secondary)
                                    .lineLimit(1)
                                Spacer()
                                if host.isThisDevice {
                                    Text("本机")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(Color.accentColor)
                                } else if host.isConnected {
                                    Text("已连")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5.5)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
        }
        .opacity(store.linkPhase == .connected ? 1.0 : 0.65)
    }

    // =========================================================================
    // MARK: - 页面 3：二级设置页（分段条 + 5 套主题微缩选卡 + 零图标行为开关）
    // =========================================================================
    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 13) {
            subpageHeader(
                title: "设置",
                trailing: Button(action: { withAnimation(.easeInOut(duration: 0.18)) { showDebugLogs.toggle() } }) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(showDebugLogs ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .help("查看 RFCOMM 协议日志")
            )

            hairline

            // 分组一：外观（无任何灰条下拉框）
            VStack(alignment: .leading, spacing: 11) {
                // 顶栏样式 3 段分段条
                VStack(alignment: .leading, spacing: 6) {
                    Text("顶栏样式")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 2) {
                        ForEach(MenuBarDisplayStyle.allCases) { style in
                            let active = (store.menuBarStyle == style)
                            Button(action: { store.menuBarStyle = style }) {
                                Text(style.shortTitle)
                                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? Color.primary : Color.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                            .fill(active ? Color.primary.opacity(0.15) : Color.clear)
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2.5)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                }

                // 弹窗样式 2 段分段条
                VStack(alignment: .leading, spacing: 6) {
                    Text("弹窗样式")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 2) {
                        ForEach(PopupStyle.allCases) { style in
                            let active = (store.popupStyle == style)
                            Button(action: { store.popupStyle = style }) {
                                Text(style.shortTitle)
                                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? Color.primary : Color.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                            .fill(active ? Color.primary.opacity(0.15) : Color.clear)
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2.5)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                }

                // 弹窗主题：横向 5 格真实微缩图选卡 + 右上角自定义文件
                if store.popupStyle == .card {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text("弹窗主题")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("自定义图片 / GIF…", action: onPickCustomImage)
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Color.accentColor)
                        }

                        HStack(spacing: 6) {
                            ForEach(PopupTheme.builtInThemes) { theme in
                                themeThumbnailCard(theme: theme)
                            }
                        }

                        if store.popupTheme == .custom && !store.customThemeImagePath.isEmpty {
                            HStack(spacing: 6) {
                                Text("当前自定义：\(URL(fileURLWithPath: store.customThemeImagePath).lastPathComponent)")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer()
                                Button("恢复默认") {
                                    store.popupTheme = .classicSilver
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5))
                                .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }

                // 自动收起时长
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("自动收起")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(Int(store.autoDismissSeconds)) 秒")
                            .font(.system(size: 11.5, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(
                        value: Binding(
                            get: { store.autoDismissSeconds },
                            set: { store.autoDismissSeconds = $0.rounded() }
                        ),
                        in: 3 ... 15
                    )
                    .controlSize(.small)
                }
            }

            hairline

            // 分组二：行为开关（纯文字行，零冗余小图标）
            VStack(spacing: 9) {
                cleanToggleRow("开盒自动弹窗", isOn: $store.enablePopupOnLidOpen)
                cleanToggleRow("全屏时不打扰", isOn: $store.disableInFullscreen)
                cleanToggleRow("低电量自动提醒", isOn: $store.enableLowBatteryAlert)
                cleanToggleRow("快捷键呼出  ⌘⇧E", isOn: $store.enableGlobalHotKey)
                cleanToggleRow(
                    "开机自动启动",
                    isOn: Binding(get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) })
                )
                cleanToggleRow("自动下载并安装更新", isOn: $updateManager.autoDownloadAndInstall)
            }

            hairline

            // 分组三：版本与关于直达
            HStack {
                Text("v\(updateManager.currentVersionString)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)

                Spacer()

                HStack(spacing: 12) {
                    Button("检查更新") { onCheckForUpdates() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(updateManager.hasUpdateBadge ? Color.accentColor : Color.secondary)

                    Button("官网") { NSWorkspace.shared.open(AppLinks.websiteURL) }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    Button("GitHub") { NSWorkspace.shared.open(AppLinks.githubURL) }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    Button("关于") { onOpenAbout() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            if showDebugLogs {
                hairline
                debugLogsSection
            }
        }
    }

    private func themeThumbnailCard(theme: PopupTheme) -> some View {
        let selected = (store.popupTheme == theme)
        let imgURL = ThemeAssetResolver.imageURL(for: theme, customPath: "")
        return Button(action: { store.popupTheme = theme }) {
            VStack(spacing: 4) {
                ZStack {
                    if let url = imgURL, let img = NSImage(contentsOf: url) {
                        Image(nsImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 49, height: 40)
                            .clipped()
                    } else {
                        LinearGradient(
                            colors: [Color.primary.opacity(0.20), Color.primary.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: 49, height: 40)
                        Image(systemName: "airpodspro.chargingcase.wireless")
                            .font(.system(size: 13))
                            .foregroundStyle(.primary.opacity(0.8))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.14), lineWidth: selected ? 2 : 0.6)
                )

                Text(theme.shortTitle)
                    .font(.system(size: 9.5, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func subpageHeader<Trailing: View>(title: String, trailing: Trailing) -> some View {
        HStack {
            Button(action: { page = .main }) {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                    Text("返回")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: 48, alignment: .leading)

            Spacer()

            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer()

            trailing
                .frame(width: 48, alignment: .trailing)
        }
    }

    private func cleanToggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.primary)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }

    // MARK: - 折叠协议日志（收在设置页右上角波形按钮下）
    private var debugLogsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("RFCOMM 协议日志 (\(store.packetLogs.count))")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 5) {
                    if store.packetLogs.isEmpty {
                        Text("等待耳机连接...")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 4)
                    } else {
                        ForEach(store.packetLogs) { log in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("[\(timeText(log.timestamp))] \(log.summary)")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                if !log.rawHex.isEmpty {
                                    Text(log.rawHex)
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                }
                            }
                            .padding(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
            .frame(maxHeight: 120)
        }
    }

    // MARK: - Helpers
    private var advancedSummary: String {
        var tags: [String] = []
        if store.capabilities.supportsSpatialAudio && store.spatialAudio != .off {
            tags.append(store.spatialAudio.title)
        }
        if store.capabilities.supportsGameMode && store.gameMode {
            tags.append("低延迟")
        }
        if store.capabilities.supportsMultiConnect {
            let activeCount = store.connectedHosts.filter(\.isConnected).count
            if activeCount > 0 { tags.append("\(activeCount) 台已连") }
        }
        return tags.joined(separator: " · ")
    }

    private var isErrorState: Bool {
        if case .failed = store.linkPhase { return true }
        return false
    }

    private var statusDotColor: Color {
        switch store.linkPhase {
        case .connected: .green
        case .connecting: .blue
        case .failed: .orange
        case .disconnected: .secondary
        }
    }

    private var statusSubtitle: String {
        switch store.linkPhase {
        case .connected: "已连接"
        case .connecting: "正在建立控制通道…"
        case .failed(let msg): msg
        case .disconnected: store.isConnectedClassic ? "蓝牙已连" : "待机中"
        }
    }

    private func batteryColor(for reading: BatteryReading?) -> Color {
        guard let r = reading else { return .secondary }
        if r.level <= 15 { return .red }
        if r.level <= 25 { return .orange }
        return .green
    }

    private func timeText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        return fmt.string(from: date)
    }
}

private extension MenuBarDisplayStyle {
    var shortTitle: String {
        switch self {
        case .ringTrio: "环形三电"
        case .compact: "单值"
        case .iconOnly: "纯图标"
        }
    }
}

private extension PopupStyle {
    var shortTitle: String {
        switch self {
        case .card: "悬浮卡片"
        case .notch: "刘海胶囊"
        }
    }
}

private extension PopupTheme {
    static let builtInThemes: [PopupTheme] = [.glass, .classicSilver, .deepNight, .festiveCrimson, .cozyCat]

    var shortTitle: String {
        switch self {
        case .glass: "毛玻璃"
        case .classicSilver: "丹拿银"
        case .deepNight: "深空"
        case .festiveCrimson: "国潮"
        case .cozyCat: "橘猫"
        case .custom: "自定义"
        }
    }
}
