import SwiftUI

public struct MenuBarPopoverView: View {
    @ObservedObject public var store: EarbudStore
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
    public var onQuit: () -> Void

    @State private var showMoreControls: Bool = false
    @State private var showDebugLogs: Bool = false

    public var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            headerCard
            batterySection
            if store.capabilities.supportsANC {
                noiseControlCard
            }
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
            if hasAnyAdvancedControl {
                moreControlsCard
            }
            settingsCard
            actionFooter
            if showDebugLogs {
                debugLogsSection
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.transientNotice)
        .padding(14)
        .frame(width: 326)
    }

    private var hasAnyAdvancedControl: Bool {
        let c = store.capabilities
        return c.supportsSpatialAudio || c.supportsGameMode || c.supportsWearDetection || c.supportsMultiConnect
    }

    // MARK: - 1. 顶部设备状态卡片（多副耳机自动显示切换菜单）
    private var headerCard: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: store.isConnectedClassic
                                ? [Color.green.opacity(0.85), Color.teal]
                                : [Color.accentColor.opacity(0.9), Color.indigo.opacity(0.85)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 38, height: 38)
                    .shadow(color: (store.isConnectedClassic ? Color.green : Color.accentColor).opacity(0.28), radius: 6, y: 2)

                Image(systemName: "airpodspro.chargingcase.wireless")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }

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
                                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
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
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 6, height: 6)
                    Text(statusSubtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isErrorState ? .orange : .secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Button(action: onToggleConnect) {
                Text(store.isConnectedClassic ? "断开" : "连接")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(store.isConnectedClassic ? Color.primary : Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(store.isConnectedClassic ? Color.primary.opacity(0.10) : Color.accentColor)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 2. 三电状态卡片（左耳 · 充电盒 · 右耳）
    private var batterySection: some View {
        HStack(spacing: 8) {
            batteryTile(label: "左耳", reading: store.leftBattery, isStale: false)
            batteryTile(
                label: store.isCaseBatteryStale ? "充电盒·上次" : "充电盒",
                reading: store.caseBattery,
                isStale: store.isCaseBatteryStale
            )
            batteryTile(label: "右耳", reading: store.rightBattery, isStale: false)
        }
    }

    private func batteryTile(label: String, reading: BatteryReading?, isStale: Bool) -> some View {
        let color = isStale ? Color.secondary : batteryColor(for: reading)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if reading?.isCharging == true && !isStale {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.green)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 1) {
                if let r = reading {
                    Text("\(r.level)")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("%")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                } else {
                    Text("--")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            .opacity(isStale ? 0.6 : 1.0)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.10))
                    if let r = reading {
                        Capsule()
                            .fill(color)
                            .frame(width: max(4, geo.size.width * CGFloat(r.level) / 100.0))
                            .animation(.easeOut(duration: 0.35), value: r.level)
                    }
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                )
        )
    }

    // MARK: - 3. 噪声控制与降噪深度卡片（按型号能力自适应）
    private var visibleNoiseModes: [NoiseControlMode] {
        NoiseControlMode.allCases.filter { mode in
            mode != .adaptive || store.capabilities.supportsAdaptiveANC
        }
    }

    private var noiseControlCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("噪声控制")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if store.noiseMode == .noiseCancellation && store.capabilities.supportsNoiseDepth {
                    Text("降噪 · \(store.noiseDepth.title)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
            }

            HStack(spacing: 6) {
                ForEach(visibleNoiseModes) { mode in
                    let active = (store.noiseMode == mode)
                    Button(action: { onSelectNoiseMode(mode) }) {
                        VStack(spacing: 4) {
                            Image(systemName: mode.iconName)
                                .font(.system(size: 13, weight: .semibold))
                            Text(mode.title)
                                .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                        }
                        .foregroundStyle(active ? Color.white : Color.primary.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(active ? Color.accentColor : Color.primary.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if store.noiseMode == .noiseCancellation && store.capabilities.supportsNoiseDepth {
                HStack(spacing: 6) {
                    ForEach(NoiseDepth.allCases) { depth in
                        let selected = (store.noiseDepth == depth)
                        Button(action: { onSelectNoiseDepth(depth) }) {
                            Text(depth.title)
                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.045))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                )
        )
        .opacity(store.linkPhase == .connected ? 1.0 : 0.65)
        .animation(.easeInOut(duration: 0.18), value: store.noiseMode)
    }

    // MARK: - 4. 可折叠「更多耳机控制」卡片（空间音频 / 游戏低延迟 / 佩戴检测 / 双设备）
    private var moreControlsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showMoreControls.toggle() } }) {
                HStack {
                    Label("更多耳机控制", systemImage: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(advancedSummary)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Image(systemName: showMoreControls ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showMoreControls {
                Divider().opacity(0.5)

                if store.capabilities.supportsSpatialAudio {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("空间音频")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(SpatialAudioMode.allCases) { mode in
                                let active = (store.spatialAudio == mode)
                                Button(action: { onSelectSpatialAudio(mode) }) {
                                    Text(mode.title)
                                        .font(.system(size: 11, weight: active ? .semibold : .medium))
                                        .foregroundStyle(active ? Color.white : Color.primary.opacity(0.85))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(active ? Color.accentColor : Color.primary.opacity(0.06))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if store.capabilities.supportsGameMode {
                    HStack {
                        Label("游戏低延迟", systemImage: "gamecontroller")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Toggle("", isOn: Binding(get: { store.gameMode }, set: { onToggleGameMode($0) }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                }

                if store.capabilities.supportsWearDetection {
                    HStack {
                        Label("佩戴检测", systemImage: "ear.and.waveform")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Toggle("", isOn: Binding(get: { store.wearDetection }, set: { onToggleWearDetection($0) }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                }

                if store.capabilities.supportsMultiConnect {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Label("设备双连", systemImage: "laptopcomputer.and.iphone")
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            Toggle("", isOn: Binding(get: { store.dualConnection }, set: { onToggleDualConnection($0) }))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                        }

                        if !store.connectedHosts.isEmpty {
                            VStack(spacing: 4) {
                                ForEach(store.connectedHosts) { host in
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(host.isConnected ? Color.green : Color.secondary.opacity(0.4))
                                            .frame(width: 6, height: 6)
                                        Text(host.name)
                                            .font(.system(size: 11, weight: host.isConnected ? .medium : .regular))
                                            .foregroundStyle(host.isConnected ? .primary : .secondary)
                                            .lineLimit(1)
                                        Spacer()
                                        if host.isThisDevice {
                                            Text("本机")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundStyle(Color.accentColor)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1.5)
                                                .background(Color.accentColor.opacity(0.14), in: Capsule())
                                        } else if host.isConnected {
                                            Text("已连")
                                                .font(.system(size: 9.5))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                )
        )
        .opacity(store.linkPhase == .connected ? 1.0 : 0.65)
    }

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
            if activeCount > 0 { tags.append("\(activeCount)台已连") }
        }
        return tags.joined(separator: " · ")
    }

    // MARK: - 5. 偏好设置卡片
    private var settingsCard: some View {
        VStack(spacing: 10) {
            HStack {
                Label("开盒自动弹窗", systemImage: "sparkles")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Toggle("", isOn: $store.enablePopupOnLidOpen)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack {
                Label("全屏时不打扰", systemImage: "rectangle.inset.filled")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Toggle("", isOn: $store.disableInFullscreen)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack {
                Label("低电量自动提醒", systemImage: "battery.25")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Toggle("", isOn: $store.enableLowBatteryAlert)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack {
                Label("快捷键呼出 (⌘⇧E)", systemImage: "command")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Toggle("", isOn: $store.enableGlobalHotKey)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            HStack {
                Label("开机自动启动", systemImage: "power.circle")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Toggle(
                    "",
                    isOn: Binding(
                        get: { store.launchAtLogin },
                        set: { store.setLaunchAtLogin($0) }
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            Divider().opacity(0.5)

            HStack {
                Text("顶栏样式")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Picker("", selection: $store.menuBarStyle) {
                    ForEach(MenuBarDisplayStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
            }

            HStack {
                Text("弹窗样式")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Picker("", selection: $store.popupStyle) {
                    ForEach(PopupStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
            }

            if store.popupStyle == .card {
                HStack {
                    Text("弹窗主题")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Picker("", selection: $store.popupTheme) {
                        ForEach(PopupTheme.allCases) { theme in
                            Text(theme.title).tag(theme)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                }

                if store.popupTheme == .custom {
                    HStack(spacing: 6) {
                        Text(store.customThemeImagePath.isEmpty
                             ? "未选择图片 / GIF"
                             : URL(fileURLWithPath: store.customThemeImagePath).lastPathComponent)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button("选择文件…", action: onPickCustomImage)
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("自动收起")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("\(Int(store.autoDismissSeconds)) 秒")
                        .font(.system(size: 11, design: .rounded))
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
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                )
        )
    }

    // MARK: - 6. 底部操作栏
    private var actionFooter: some View {
        HStack(spacing: 8) {
            Button(action: onPreviewPopup) {
                HStack(spacing: 5) {
                    Image(systemName: "rectangle.inset.bottomleading.filled")
                        .font(.system(size: 11, weight: .semibold))
                    Text("预览弹窗")
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onRefreshBattery) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 26)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("手动刷新电量与耳机状态")

            Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showDebugLogs.toggle() } }) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(showDebugLogs ? Color.accentColor : Color.secondary)
                    .frame(width: 28, height: 26)
                    .background(
                        (showDebugLogs ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.06)),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .help("查看 RFCOMM 协议日志")

            Spacer()

            Button(action: onQuit) {
                HStack(spacing: 4) {
                    Image(systemName: "power")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("退出")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 7. 折叠协议日志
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
            .frame(maxHeight: 130)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }

    // MARK: - Helpers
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
        case .connected:
            return "已连接 · 精确三电已同步"
        case .connecting:
            return "正在建立控制通道..."
        case .failed(let msg):
            return msg
        case .disconnected:
            return store.isConnectedClassic ? "蓝牙已连 · 点击刷新" : "待机中 · 开盒连接自动弹窗"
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
