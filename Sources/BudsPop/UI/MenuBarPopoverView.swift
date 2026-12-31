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
    public var onPreviewPopupKeepOpen: () -> Void = {}
    public var onToggleConnect: () -> Void
    public var onRefreshBattery: () -> Void
    public var onSelectDevice: (String) -> Void
    public var onSelectNoiseMode: (NoiseControlMode) -> Void
    public var onSelectNoiseDepth: (NoiseDepth) -> Void
    public var onSelectAmbientLevel: (Int) -> Void = { _ in }
    public var onToggleFocusOnVoice: (Bool) -> Void = { _ in }
    public var onSelectSonyEQ: (SonyEQPreset) -> Void = { _ in }
    public var onToggleSonyDSEE: (Bool) -> Void = { _ in }
    public var onSelectSonyQuality: (SonyConnectionQuality) -> Void = { _ in }
    public var onPowerOffHeadphone: () -> Void = {}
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
    @State private var confirmPowerOff: Bool = false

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
        return c.supportsSonyEQ || c.supportsSonyDSEE || c.supportsSonyConnectionQuality || c.supportsRemotePowerOff
            || c.supportsSpatialAudio || c.supportsGameMode || c.supportsWearDetection || c.supportsMultiConnect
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

            // 2. 电量指标区（头戴式单电池 vs TWS 环形三电）
            if store.formFactor == .overEar {
                overEarBatteryCell(reading: store.singleBattery)
            } else {
                HStack(spacing: 8) {
                    batteryCell(title: "左耳", reading: store.leftBattery, isStale: false)
                    batteryCell(
                        title: store.isCaseBatteryStale ? "充电盒·上次" : "充电盒",
                        reading: store.caseBattery,
                        isStale: store.isCaseBatteryStale
                    )
                    batteryCell(title: "右耳", reading: store.rightBattery, isStale: false)
                }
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
                        Text(advancedSummary.isEmpty ? (store.protocolKind == .sonyMDRv2 ? "EQ · DSEE · 双连" : "空间音频 · 双连") : advancedSummary)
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

    private func overEarBatteryCell(reading: BatteryReading?) -> some View {
        let barColor = batteryColor(for: reading)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Image(systemName: "headphones")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("耳机电量")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    if let fw = store.firmwareVersion, !fw.isEmpty {
                        Text("· 固件 \(fw)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    if reading?.isCharging == true {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.green)
                    }
                    if let r = reading {
                        Text("\(r.level)")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                            .monospacedDigit()
                        Text("%")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("--")
                            .font(.system(size: 17, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.10))
                    if let r = reading {
                        Capsule()
                            .fill(barColor)
                            .frame(width: max(4, geo.size.width * CGFloat(r.level) / 100.0))
                            .animation(.easeOut(duration: 0.35), value: r.level)
                    }
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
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

            // Sony 环境声等级（1-20 档）+ 关注语音开关
            if store.noiseMode == .transparency && store.capabilities.supportsAmbientLevel {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("环境声等级")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(store.ambientLevel) / 20")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.primary)
                    }

                    Slider(
                        value: Binding(
                            get: { Double(store.ambientLevel) },
                            set: { newValue in
                                let rounded = Int(newValue.rounded())
                                if rounded != store.ambientLevel {
                                    onSelectAmbientLevel(rounded)
                                }
                            }
                        ),
                        in: 1...20,
                        step: 1
                    )
                    .controlSize(.small)

                    Toggle(
                        "关注语音",
                        isOn: Binding(
                            get: { store.focusOnVoice },
                            set: { onToggleFocusOnVoice($0) }
                        )
                    )
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .opacity(store.isConnectedClassic ? 1.0 : 0.6)
        .animation(.easeInOut(duration: 0.18), value: store.noiseMode)
    }

    // =========================================================================
    // MARK: - 页面 2：更多耳机控制（空间音频 / 游戏低延迟 / 佩戴检测 / 双设备列表）
    // =========================================================================
    private var moreControlsPage: some View {
        VStack(alignment: .leading, spacing: 13) {
            subpageHeader(title: "更多控制", trailing: EmptyView())
            hairline

            if store.capabilities.supportsSonyEQ {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("均衡器 EQ")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(store.sonyEQPreset.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.primary)
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 3), spacing: 5) {
                        ForEach(SonyEQPreset.quickPresets) { preset in
                            let active = (store.sonyEQPreset == preset)
                            Button(action: { onSelectSonyEQ(preset) }) {
                                Text(preset.title)
                                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? Color.white : Color.primary.opacity(0.82))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(active ? Color.accentColor : Color.primary.opacity(0.07))
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if store.capabilities.supportsSonyConnectionQuality {
                VStack(alignment: .leading, spacing: 6) {
                    Text("蓝牙连接质量")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 2) {
                        ForEach(SonyConnectionQuality.allCases) { quality in
                            let active = (store.sonyConnectionQuality == quality)
                            Button(action: { onSelectSonyQuality(quality) }) {
                                Text(quality.title)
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
                if store.capabilities.supportsSonyDSEE {
                    cleanToggleRow("DSEE 声音增强", isOn: Binding(get: { store.sonyDSEE }, set: { onToggleSonyDSEE($0) }))
                }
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

            if store.capabilities.supportsRemotePowerOff {
                hairline
                if confirmPowerOff {
                    HStack(spacing: 8) {
                        Button("取消") {
                            confirmPowerOff = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6.5)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Button("确认关闭耳机") {
                            confirmPowerOff = false
                            onPowerOffHeadphone()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6.5)
                        .background(Color.red.opacity(0.88), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                } else {
                    Button(action: { confirmPowerOff = true }) {
                        HStack(spacing: 6) {
                            Image(systemName: "power")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("关闭耳机电源")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Color.red.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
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
        .opacity(store.isConnectedClassic ? 1.0 : 0.65)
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
                // 顶栏样式（头戴式：单电环 | 纯图标；TWS：环形三电 | 单值 | 纯图标）
                VStack(alignment: .leading, spacing: 6) {
                    Text("顶栏样式")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    if store.formFactor == .overEar {
                        HStack(spacing: 2) {
                            let isIconOnly = (store.menuBarStyle == .iconOnly)
                            overEarMenuBarStyleButton(title: "单电环", active: !isIconOnly) {
                                store.menuBarStyle = .ringTrio
                            }
                            overEarMenuBarStyleButton(title: "纯图标", active: isIconOnly) {
                                store.menuBarStyle = .iconOnly
                            }
                        }
                        .padding(2.5)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                    } else {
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

                // 弹窗主题：按设备形态自动切换（头戴式 4 套纯矢量主题 vs TWS 5 套充电盒主题）
                if store.popupStyle == .card {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 10) {
                            Text("弹窗主题")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("预览效果", action: onPreviewPopupKeepOpen)
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Color.accentColor)
                            Text("·")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                            Button("自定义图…", action: onPickCustomImage)
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Color.accentColor)
                        }

                        if store.formFactor == .overEar {
                            HStack(spacing: 8) {
                                ForEach(OverEarPopupTheme.builtInThemes) { theme in
                                    overEarThemeThumbnailCard(theme: theme)
                                }
                            }

                            if store.overEarTheme == .custom && !store.overEarCustomThemeImagePath.isEmpty {
                                HStack(spacing: 6) {
                                    Text("当前自定义：\(URL(fileURLWithPath: store.overEarCustomThemeImagePath).lastPathComponent)")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Button("恢复默认") {
                                        store.overEarTheme = .glass
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(Color.accentColor)
                                }
                            }
                        } else {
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
                cleanToggleRow(
                    store.formFactor == .overEar ? "连接自动弹窗" : "开盒自动弹窗",
                    isOn: $store.enablePopupOnLidOpen
                )
                cleanToggleRow("全屏时不打扰", isOn: $store.disableInFullscreen)
                cleanToggleRow("低电量自动提醒", isOn: $store.enableLowBatteryAlert)
                cleanToggleRow("快捷键  ⌘⇧E 弹窗 · ⌘⇧N 降噪", isOn: $store.enableGlobalHotKey)
                cleanToggleRow(
                    "开机自动启动",
                    isOn: Binding(get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) })
                )
                cleanToggleRow("自动下载并安装更新", isOn: $updateManager.autoDownloadAndInstall)
            }

            // 轻提示胶囊（如开机自启路径提示）
            if let notice = store.transientNotice {
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(notice)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(2)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.orange.opacity(0.90), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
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

    private func overEarMenuBarStyleButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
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

    private func overEarThemeThumbnailCard(theme: OverEarPopupTheme) -> some View {
        let selected = (store.overEarTheme == theme)
        let bgGradient: LinearGradient = {
            switch theme {
            case .glass:
                return LinearGradient(
                    colors: [Color.primary.opacity(0.20), Color.primary.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .studioWhite:
                return LinearGradient(
                    colors: [Color(red: 0.96, green: 0.97, blue: 0.99), Color(red: 0.87, green: 0.90, blue: 0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .obsidian:
                return LinearGradient(
                    colors: [Color(red: 0.16, green: 0.17, blue: 0.21), Color(red: 0.06, green: 0.07, blue: 0.09)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .auroraBlue:
                return LinearGradient(
                    colors: [Color(red: 0.12, green: 0.24, blue: 0.52), Color(red: 0.16, green: 0.11, blue: 0.30)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .custom:
                return LinearGradient(colors: [.secondary.opacity(0.2)], startPoint: .top, endPoint: .bottom)
            }
        }()
        let iconColor: Color = {
            switch theme {
            case .studioWhite: Color(white: 0.20)
            case .obsidian: Color(white: 0.82)
            case .auroraBlue: Color.white
            case .glass, .custom: Color.primary.opacity(0.85)
            }
        }()

        return Button(action: { store.overEarTheme = theme }) {
            VStack(spacing: 4) {
                ZStack {
                    bgGradient
                        .frame(height: 40)
                    Image(systemName: "headphones")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(iconColor)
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
        if store.capabilities.supportsSonyEQ && store.sonyEQPreset != .off {
            tags.append("EQ \(store.sonyEQPreset.title)")
        }
        if store.capabilities.supportsSonyDSEE && store.sonyDSEE {
            tags.append("DSEE")
        }
        if store.capabilities.supportsSpatialAudio && store.spatialAudio != .off {
            tags.append(store.spatialAudio.title)
        }
        if store.capabilities.supportsGameMode && store.gameMode {
            tags.append("低延迟")
        }
        if store.capabilities.supportsMultiConnect {
            let activeCount = store.connectedHosts.filter(\.isConnected).count
            if activeCount > 0 {
                tags.append("\(activeCount) 台已连")
            } else if store.protocolKind == .sonyMDRv2 && store.dualConnection {
                tags.append("双连开")
            }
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
