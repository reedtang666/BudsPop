import SwiftUI
import AppKit

/// 原生 macOS 毛玻璃背景封装
public struct VisualEffectBackground: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode
    public var cornerRadius: CGFloat

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        cornerRadius: CGFloat = 28
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.cornerRadius = cornerRadius
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.layer?.cornerRadius = cornerRadius
    }
}

/// 仅用于 GIF 动图：按原图比例精确 Aspect-Fill 铺满容器，绝不留上下透明空隙
public struct AnimatedGIFImageView: NSViewRepresentable {
    public let fileURL: URL

    public func makeNSView(context: Context) -> NSImageView {
        let iv = NSImageView()
        iv.animates = true
        iv.imageScaling = .scaleAxesIndependently
        iv.image = NSImage(contentsOf: fileURL)
        return iv
    }

    public func updateNSView(_ nsView: NSImageView, context: Context) {
        nsView.animates = true
        nsView.image = NSImage(contentsOf: fileURL)
    }
}

/// 统一铺满卡片的主题背景视图：静态图走 SwiftUI scaledToFill，GIF 走等比铺满 NSImageView
public struct ThemeBackdropImageView: View {
    public let fileURL: URL
    public let targetSize: CGSize

    private var isGIF: Bool {
        fileURL.pathExtension.lowercased() == "gif"
    }

    public var body: some View {
        if isGIF, let img = NSImage(contentsOf: fileURL), img.size.width > 0, img.size.height > 0 {
            let scale = max(targetSize.width / img.size.width, targetSize.height / img.size.height)
            AnimatedGIFImageView(fileURL: fileURL)
                .frame(width: img.size.width * scale, height: img.size.height * scale)
                .frame(width: targetSize.width, height: targetSize.height)
                .clipped()
        } else if let img = NSImage(contentsOf: fileURL) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: targetSize.width, height: targetSize.height)
                .clipped()
        }
    }
}

/// 解析主题图片 URL（优先 .app Bundle 内 Resources/Themes，自定义主题读用户本地文件）
public enum ThemeAssetResolver {
    public static func imageURL(for theme: PopupTheme, customPath: String) -> URL? {
        if theme == .custom {
            guard !customPath.isEmpty, FileManager.default.fileExists(atPath: customPath) else { return nil }
            return URL(fileURLWithPath: customPath)
        }
        guard let name = theme.bundledImageName else { return nil }
        if let resURL = Bundle.main.resourceURL?.appendingPathComponent("Themes/\(name)"),
           FileManager.default.fileExists(atPath: resURL.path) {
            return resURL
        }
        // swift run 开发态兜底路径
        let devURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/Themes/\(name)")
        if FileManager.default.fileExists(atPath: devURL.path) {
            return devURL
        }
        return nil
    }
}

/// 样式一：AirPods 风格底部悬浮大卡片（支持 5 套内置主题 + 自定义本地图片/GIF）
public struct AirPodsCardView: View {
    @ObservedObject public var store: EarbudStore
    public var onClose: () -> Void
    public var onToggleConnect: () -> Void
    public var onSelectNoiseMode: (NoiseControlMode) -> Void
    public var onHoverChanged: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var floatPhase: Bool = false

    private var activeThemeImageURL: URL? {
        if store.formFactor == .overEar {
            guard store.overEarTheme == .custom,
                  !store.overEarCustomThemeImagePath.isEmpty,
                  FileManager.default.fileExists(atPath: store.overEarCustomThemeImagePath) else {
                return nil
            }
            return URL(fileURLWithPath: store.overEarCustomThemeImagePath)
        }
        return ThemeAssetResolver.imageURL(for: store.popupTheme, customPath: store.customThemeImagePath)
    }

    private var usesImageTheme: Bool {
        activeThemeImageURL != nil
    }

    private var usesOverEarStyledBackdrop: Bool {
        store.formFactor == .overEar && !usesImageTheme && store.overEarTheme != .glass
    }

    private var isLightImageTheme: Bool {
        if store.formFactor == .overEar {
            if usesImageTheme { return false }
            return store.overEarTheme.isLightBackdrop
        }
        return usesImageTheme && store.popupTheme.isLightTheme
    }

    private var primaryTextColor: Color {
        if usesImageTheme || usesOverEarStyledBackdrop {
            return isLightImageTheme ? Color(white: 0.10) : .white
        }
        return .primary
    }

    private var secondaryTextColor: Color {
        if usesImageTheme || usesOverEarStyledBackdrop {
            return isLightImageTheme ? Color(white: 0.36) : Color.white.opacity(0.72)
        }
        return .secondary
    }

    private var accentColorForTheme: Color {
        if store.formFactor == .overEar {
            if store.overEarTheme == .auroraBlue {
                return Color(red: 0.28, green: 0.56, blue: 0.98)
            }
            return Color.accentColor
        }
        if store.popupTheme == .cozyCat {
            return Color(red: 0.86, green: 0.45, blue: 0.16)
        }
        if store.popupTheme == .festiveCrimson {
            return Color(red: 0.82, green: 0.22, blue: 0.18)
        }
        return Color.accentColor
    }

    public var body: some View {
        ZStack {
            // 始终先垫原生毛玻璃底板，彻底杜绝任何情况下透出底层窗口文字
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow, cornerRadius: 28)

            if let imgURL = activeThemeImageURL {
                // 主题底图 100% 等比铺满整个 348×416 卡片（零留白、零穿透）
                ThemeBackdropImageView(fileURL: imgURL, targetSize: CGSize(width: 348, height: 416))

                LinearGradient(
                    colors: isLightImageTheme
                        ? [Color.white.opacity(0.42), Color.clear, Color.clear, Color.white.opacity(0.80)]
                        : [Color.black.opacity(0.48), Color.clear, Color.clear, Color.black.opacity(0.74)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else if usesOverEarStyledBackdrop {
                overEarBackdropGradient
            }

            VStack(spacing: 12) {
                headerView
                if usesImageTheme {
                    Spacer(minLength: 112)
                } else if store.formFactor == .overEar {
                    overEarIllustration
                } else {
                    earbudsIllustration
                }
                if store.formFactor == .overEar {
                    overEarBatteryCard
                } else {
                    batteryRow
                }
                if let notice = store.transientNotice {
                    HStack(spacing: 5) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(notice)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.orange.opacity(0.88), in: Capsule(style: .continuous))
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
                if store.capabilities.supportsANC {
                    noiseControlBar
                }
                footerActionBar
            }
            .animation(.easeInOut(duration: 0.2), value: store.transientNotice)
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
        }
        .frame(width: 348, height: 416)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isLightImageTheme ? 0.65 : 0.32),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .onHover { hovering in
            onHoverChanged(hovering)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                floatPhase = true
            }
        }
    }

    // MARK: - 顶部标题栏
    private var headerView: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(displayTitle)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(primaryTextColor)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Circle()
                        .fill(store.isConnectedClassic ? Color.green : Color.blue)
                        .frame(width: 6, height: 6)
                    Text(
                        store.isConnectedClassic
                            ? "已连接到这台 Mac"
                            : (store.formFactor == .overEar ? "头戴耳机 · 准备连接" : "已开盒 · 准备连接")
                    )
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(secondaryTextColor)
                }
            }

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(secondaryTextColor)
                    .frame(width: 26, height: 26)
                    .background(
                        (isLightImageTheme ? Color.black.opacity(0.08) : Color.white.opacity(0.14)),
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
            .help("关闭弹窗")
        }
    }

    private var displayTitle: String {
        store.deviceName.isEmpty ? "BudsPop" : store.deviceName
    }

    @ViewBuilder
    private var overEarBackdropGradient: some View {
        switch store.overEarTheme {
        case .studioWhite:
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.97, blue: 0.99),
                    Color(red: 0.90, green: 0.92, blue: 0.96)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        case .obsidian:
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.11, green: 0.12, blue: 0.15),
                        Color(red: 0.06, green: 0.07, blue: 0.09)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.08), Color.clear],
                    center: .top,
                    startRadius: 10,
                    endRadius: 210
                )
            }
        case .auroraBlue:
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.09, green: 0.16, blue: 0.34),
                        Color(red: 0.08, green: 0.11, blue: 0.22),
                        Color(red: 0.14, green: 0.10, blue: 0.26)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.26, green: 0.54, blue: 0.98).opacity(0.28), Color.clear],
                    center: .top,
                    startRadius: 12,
                    endRadius: 200
                )
            }
        case .glass, .custom:
            Color.clear
        }
    }

    // MARK: - 原生毛玻璃/氛围主题下的头戴式纯矢量插画（深浅色自适应）
    private var overEarIllustration: some View {
        let finish: OverEarFinish = {
            switch store.overEarTheme {
            case .obsidian: return .obsidianBlack
            case .auroraBlue: return .moonlightSilver
            case .studioWhite: return .pearlWhite
            case .glass, .custom: return colorScheme == .dark ? .moonlightSilver : .pearlWhite
            }
        }()
        let glowColor: Color = {
            switch store.overEarTheme {
            case .auroraBlue: return Color(red: 0.30, green: 0.62, blue: 1.0).opacity(0.28)
            case .obsidian: return Color.white.opacity(0.10)
            case .studioWhite: return Color.black.opacity(0.08)
            case .glass, .custom: return Color.accentColor.opacity(colorScheme == .dark ? 0.22 : 0.13)
            }
        }()

        return ZStack {
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [glowColor, Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 92
                    )
                )
                .frame(width: 210, height: 66)
                .offset(y: 38)

            OverEarHeadphoneGraphic(finish: finish)
                .scaleEffect(0.86)
                .offset(y: floatPhase ? -3 : 3)
        }
        .frame(height: 128)
    }

    // MARK: - 头戴式横向单电卡片（样式 A：经典通透）
    private var overEarBatteryCard: some View {
        let reading = store.singleBattery
        let ringColor: Color = {
            guard let r = reading else { return Color.secondary.opacity(0.3) }
            if r.level <= 15 { return .red }
            if r.level <= 25 { return .orange }
            return .green
        }()
        let cardFill: Color = {
            if usesImageTheme || usesOverEarStyledBackdrop {
                return isLightImageTheme ? Color.white.opacity(0.78) : Color.white.opacity(0.10)
            }
            return Color.primary.opacity(0.055)
        }()
        let statusDesc: String = {
            var parts: [String] = []
            if store.capabilities.supportsANC {
                if store.noiseMode == .transparency && store.capabilities.supportsAmbientLevel {
                    parts.append("环境声 \(store.ambientLevel)/20")
                } else {
                    parts.append(store.noiseMode == .off ? "噪声控制已关" : "\(store.noiseMode.title)中")
                }
            }
            if let fw = store.firmwareVersion, !fw.isEmpty {
                parts.append("固件 \(fw)")
            }
            return parts.isEmpty ? "已连接" : parts.joined(separator: " · ")
        }()

        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(primaryTextColor.opacity(0.14), lineWidth: 4.5)
                if let r = reading {
                    Circle()
                        .trim(from: 0, to: CGFloat(r.level) / 100.0)
                        .stroke(ringColor, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.35), value: r.level)
                }
                Image(systemName: reading?.isCharging == true ? "bolt.fill" : "headphones")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(reading?.isCharging == true ? .green : primaryTextColor)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text("耳机电量")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(secondaryTextColor)
                Text(statusDesc)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(primaryTextColor.opacity(0.86))
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if let r = reading {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(r.level)")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(primaryTextColor)
                        .monospacedDigit()
                    Text("%")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryTextColor)
                }
            } else {
                Text("--")
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(secondaryTextColor)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(usesImageTheme ? (isLightImageTheme ? 0.85 : 0.18) : 0.0), lineWidth: 0.6)
        )
    }

    // MARK: - 原生毛玻璃模式下的矢量耳机插画
    private var earbudsIllustration: some View {
        ZStack {
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [Color.accentColor.opacity(0.18), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 95
                    )
                )
                .frame(width: 210, height: 66)
                .offset(y: 34)

            HStack(spacing: 24) {
                EarbudStemGraphic(side: "L", isCharging: store.leftBattery?.isCharging ?? false)
                    .offset(y: floatPhase ? -4 : 2)

                ChargingCaseGraphic(
                    isLidOpen: store.isLidOpen,
                    caseLevel: store.caseBattery?.level ?? 50
                )
                .offset(y: floatPhase ? 1 : -1)

                EarbudStemGraphic(side: "R", isCharging: store.rightBattery?.isCharging ?? false)
                    .scaleEffect(x: -1, y: 1)
                    .offset(y: floatPhase ? -2 : 4)
            }
            .frame(height: 112)
        }
    }

    // MARK: - 三电环形指标（左耳 · 充电盒 · 右耳）
    private var batteryRow: some View {
        HStack(spacing: 10) {
            BatteryRingTile(
                title: "左耳",
                reading: store.leftBattery,
                isStale: false,
                usesImageTheme: usesImageTheme,
                isLightTheme: isLightImageTheme
            )
            BatteryRingTile(
                title: store.isCaseBatteryStale ? "充电盒·上次" : "充电盒",
                reading: store.caseBattery,
                isStale: store.isCaseBatteryStale,
                usesImageTheme: usesImageTheme,
                isLightTheme: isLightImageTheme
            )
            BatteryRingTile(
                title: "右耳",
                reading: store.rightBattery,
                isStale: false,
                usesImageTheme: usesImageTheme,
                isLightTheme: isLightImageTheme
            )
        }
    }

    // MARK: - 噪声控制快捷栏（按型号能力自动过滤）
    private var visibleNoiseModes: [NoiseControlMode] {
        NoiseControlMode.allCases.filter { mode in
            mode != .adaptive || store.capabilities.supportsAdaptiveANC
        }
    }

    private var noiseControlBar: some View {
        HStack(spacing: 6) {
            ForEach(visibleNoiseModes) { mode in
                let active = (store.noiseMode == mode)
                let inactiveFill: Color = (usesImageTheme || usesOverEarStyledBackdrop)
                    ? (isLightImageTheme ? Color.black.opacity(0.07) : Color.white.opacity(0.12))
                    : Color.primary.opacity(0.06)

                Button(action: { onSelectNoiseMode(mode) }) {
                    Text(mode.title)
                        .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.white : primaryTextColor.opacity(0.86))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(active ? accentColorForTheme : inactiveFill)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 底部快捷连接按钮
    private var footerActionBar: some View {
        let connectedFill: Color = (usesImageTheme || usesOverEarStyledBackdrop)
            ? (isLightImageTheme ? Color.black.opacity(0.08) : Color.white.opacity(0.14))
            : Color.primary.opacity(0.09)

        return Button(action: onToggleConnect) {
            HStack(spacing: 6) {
                Image(systemName: store.isConnectedClassic ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                    .font(.system(size: 12, weight: .semibold))
                Text(store.isConnectedClassic ? "已连接 · 点击断开" : "连接这台 Mac")
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(store.isConnectedClassic ? primaryTextColor : Color.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(store.isConnectedClassic ? connectedFill : accentColorForTheme)
            )
        }
        .buttonStyle(.plain)
    }
}

/// 样式二：顶部刘海下方紧凑毛玻璃胶囊
public struct NotchCapsuleView: View {
    @ObservedObject public var store: EarbudStore
    public var onClose: () -> Void
    public var onHoverChanged: (Bool) -> Void

    public var body: some View {
        ZStack {
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow, cornerRadius: 22)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
                )

            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.18))
                        .frame(width: 36, height: 36)
                    Image(systemName: store.formFactor == .overEar ? "headphones" : "airpodspro.chargingcase.wireless")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.deviceName)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 5.5, height: 5.5)
                        Text("已连接 · \(store.noiseMode.title)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 4)

                if store.formFactor == .overEar {
                    overEarNotchBadge(reading: store.singleBattery)
                } else {
                    HStack(spacing: 8) {
                        compactBadge(label: "L", reading: store.leftBattery, isStale: false)
                        compactBadge(label: "盒", reading: store.caseBattery, isStale: store.isCaseBatteryStale)
                        compactBadge(label: "R", reading: store.rightBattery, isStale: false)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 380, height: 68)
        .onTapGesture { onClose() }
        .onHover { onHoverChanged($0) }
    }

    private func compactBadge(label: String, reading: BatteryReading?, isStale: Bool) -> some View {
        let color: Color = {
            guard let r = reading else { return .secondary }
            if r.level <= 15 { return .red }
            if r.level <= 25 { return .orange }
            return .green
        }()

        return VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.secondary)
            if let r = reading {
                Text("\(r.level)%")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .monospacedDigit()
            } else {
                Text("--")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
        .opacity(isStale ? 0.55 : 1.0)
        .frame(minWidth: 34)
    }

    private func overEarNotchBadge(reading: BatteryReading?) -> some View {
        let color: Color = {
            guard let r = reading else { return .secondary }
            if r.level <= 15 { return .red }
            if r.level <= 25 { return .orange }
            return .green
        }()

        return HStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.16), lineWidth: 2.6)
                if let r = reading {
                    Circle()
                        .trim(from: 0, to: CGFloat(r.level) / 100.0)
                        .stroke(color, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 18, height: 18)

            if let r = reading {
                Text("\(r.level)%")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
            } else {
                Text("--")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.trailing, 2)
    }
}

// MARK: - 头戴式纯矢量图形（多配色自适应，零外部素材依赖）
private enum OverEarFinish {
    case pearlWhite
    case moonlightSilver
    case obsidianBlack
}

private struct OverEarHeadphoneGraphic: View {
    let finish: OverEarFinish

    private var shellLight: Color {
        switch finish {
        case .pearlWhite: Color(white: 0.98)
        case .moonlightSilver: Color(white: 0.94)
        case .obsidianBlack: Color(red: 0.30, green: 0.32, blue: 0.36)
        }
    }
    private var shellMid: Color {
        switch finish {
        case .pearlWhite: Color(white: 0.86)
        case .moonlightSilver: Color(white: 0.78)
        case .obsidianBlack: Color(red: 0.19, green: 0.21, blue: 0.24)
        }
    }
    private var shellDark: Color {
        switch finish {
        case .pearlWhite: Color(white: 0.70)
        case .moonlightSilver: Color(white: 0.56)
        case .obsidianBlack: Color(red: 0.11, green: 0.12, blue: 0.15)
        }
    }
    private var padOuter: Color {
        switch finish {
        case .pearlWhite: Color(white: 0.91)
        case .moonlightSilver: Color(white: 0.84)
        case .obsidianBlack: Color(red: 0.22, green: 0.23, blue: 0.26)
        }
    }
    private var padInner: Color {
        switch finish {
        case .pearlWhite: Color(white: 0.54)
        case .moonlightSilver: Color(white: 0.36)
        case .obsidianBlack: Color(white: 0.06)
        }
    }
    private var strokeColor: Color {
        switch finish {
        case .pearlWhite: Color.black.opacity(0.14)
        case .moonlightSilver: Color.white.opacity(0.32)
        case .obsidianBlack: Color.white.opacity(0.22)
        }
    }
    private var accentMic: Color {
        switch finish {
        case .pearlWhite: Color(white: 0.52)
        case .moonlightSilver: Color(white: 0.42)
        case .obsidianBlack: Color(white: 0.56)
        }
    }
    private var isDarkFinish: Bool { finish != .pearlWhite }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            (isDarkFinish ? Color.black.opacity(0.45) : Color.black.opacity(0.18)),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 6,
                        endRadius: 62
                    )
                )
                .frame(width: 118, height: 26)
                .offset(y: 66)

            // 后侧左耳罩（3/4 立体景深）
            ZStack {
                Ellipse()
                    .fill(LinearGradient(colors: [shellMid, shellDark], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 50, height: 64)
                    .overlay(Ellipse().stroke(strokeColor, lineWidth: 0.8))

                Ellipse()
                    .fill(LinearGradient(colors: [padOuter, shellMid], startPoint: .leading, endPoint: .trailing))
                    .frame(width: 44, height: 58)
                    .offset(x: 5, y: 1)

                Ellipse()
                    .fill(LinearGradient(colors: [padInner.opacity(0.75), padInner.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 24, height: 36)
                    .offset(x: 7, y: 1)
            }
            .rotationEffect(.degrees(-14))
            .offset(x: -26, y: 26)

            // 顶部圆弧头梁
            OverEarHeadbandArchShape()
                .stroke(
                    LinearGradient(colors: [shellDark, shellLight, shellMid, shellLight], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 15, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 102, height: 112)
                .offset(x: 0, y: -12)

            OverEarHeadbandArchShape()
                .stroke(
                    LinearGradient(colors: [Color.white.opacity(isDarkFinish ? 0.35 : 0.75), Color.clear], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                )
                .frame(width: 96, height: 106)
                .offset(x: 0, y: -15)

            // 右侧转轴衔接件
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(LinearGradient(colors: [shellLight, shellMid], startPoint: .leading, endPoint: .trailing))
                .frame(width: 12, height: 28)
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(strokeColor, lineWidth: 0.7))
                .rotationEffect(.degrees(-10))
                .offset(x: 42, y: -2)

            // 前侧主耳罩
            ZStack {
                Ellipse()
                    .fill(LinearGradient(colors: [padOuter, shellDark.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 56, height: 70)
                    .offset(x: -7, y: 2)
                    .overlay(Ellipse().stroke(strokeColor, lineWidth: 0.8).offset(x: -7, y: 2))

                Ellipse()
                    .fill(LinearGradient(colors: [shellLight, shellMid, shellDark.opacity(0.88)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 56, height: 68)
                    .shadow(color: Color.black.opacity(isDarkFinish ? 0.35 : 0.16), radius: 6, x: -3, y: 4)
                    .overlay(
                        Ellipse()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(isDarkFinish ? 0.45 : 0.9), strokeColor],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.1
                            )
                    )

                Ellipse()
                    .stroke(strokeColor.opacity(0.7), lineWidth: 0.9)
                    .frame(width: 44, height: 54)
                    .offset(x: 2, y: 1)

                Capsule(style: .continuous)
                    .fill(accentMic)
                    .frame(width: 4.5, height: 11)
                    .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                    .rotationEffect(.degrees(8))
                    .offset(x: 7, y: -18)
            }
            .rotationEffect(.degrees(12))
            .offset(x: 20, y: 28)
        }
        .frame(width: 146, height: 146)
    }
}

private struct OverEarHeadbandArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        p.move(to: CGPoint(x: w * 0.14, y: h * 0.72))
        p.addCurve(
            to: CGPoint(x: w * 0.54, y: h * 0.06),
            control1: CGPoint(x: w * 0.02, y: h * 0.28),
            control2: CGPoint(x: w * 0.24, y: h * 0.04)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.88, y: h * 0.68),
            control1: CGPoint(x: w * 0.84, y: h * 0.08),
            control2: CGPoint(x: w * 0.96, y: h * 0.34)
        )
        return p
    }
}

// MARK: - 单耳矢量图形
private struct EarbudStemGraphic: View {
    let side: String
    let isCharging: Bool

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.96), Color(white: 0.80)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 11, height: 54)
                .offset(x: 4, y: 24)
                .shadow(color: .black.opacity(0.18), radius: 5, y: 3)

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.98), Color(white: 0.84)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 28, height: 22)
                .rotationEffect(.degrees(-14))
                .offset(x: -2, y: 12)
                .shadow(color: .black.opacity(0.16), radius: 4, y: 2)

            Ellipse()
                .fill(Color(white: 0.90))
                .frame(width: 13, height: 16)
                .offset(x: -14, y: 16)

            Capsule()
                .fill(Color(white: 0.65).opacity(0.75))
                .frame(width: 4, height: 14)
                .offset(x: 4, y: 66)
        }
        .frame(width: 44, height: 84)
    }
}

// MARK: - 充电盒矢量图形
private struct ChargingCaseGraphic: View {
    let isLidOpen: Bool
    let caseLevel: Int

    var body: some View {
        ZStack {
            if isLidOpen {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.92), Color(white: 0.78)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 78, height: 34)
                    .offset(y: -30)
                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)

                Capsule()
                    .fill(Color.black.opacity(0.22))
                    .frame(width: 60, height: 10)
                    .offset(y: -15)
            }

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.97), Color(white: 0.82)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 82, height: 64)
                .offset(y: 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.7), lineWidth: 1)
                        .offset(y: 12)
                )
                .shadow(color: .black.opacity(0.22), radius: 10, y: 6)

            Rectangle()
                .fill(Color.black.opacity(0.10))
                .frame(width: 80, height: 1)
                .offset(y: -4)

            Circle()
                .fill(caseLevel <= 20 ? Color.orange : Color.green)
                .frame(width: 6, height: 6)
                .shadow(color: (caseLevel <= 20 ? Color.orange : Color.green).opacity(0.8), radius: 4)
                .offset(y: 12)
        }
        .frame(width: 90, height: 96)
    }
}

// MARK: - 单个环形电量组件
private struct BatteryRingTile: View {
    let title: String
    let reading: BatteryReading?
    let isStale: Bool
    let usesImageTheme: Bool
    let isLightTheme: Bool

    private var ringColor: Color {
        guard let r = reading else { return Color.secondary.opacity(0.3) }
        if isStale { return .secondary }
        if r.level <= 15 { return .red }
        if r.level <= 25 { return .orange }
        return .green
    }

    private var textPrimary: Color {
        guard usesImageTheme else { return .primary }
        return isLightTheme ? Color(white: 0.12) : .white
    }

    private var textSecondary: Color {
        guard usesImageTheme else { return .secondary }
        return isLightTheme ? Color(white: 0.36) : Color.white.opacity(0.74)
    }

    private var tileBackground: Color {
        guard usesImageTheme else { return Color.primary.opacity(0.05) }
        return isLightTheme ? Color.white.opacity(0.78) : Color.black.opacity(0.45)
    }

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .stroke(textPrimary.opacity(0.14), lineWidth: 4.2)

                if let r = reading {
                    Circle()
                        .trim(from: 0, to: CGFloat(r.level) / 100.0)
                        .stroke(ringColor, style: StrokeStyle(lineWidth: 4.2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.35), value: r.level)
                }

                VStack(spacing: 0) {
                    if let r = reading {
                        HStack(spacing: 1) {
                            Text("\(r.level)")
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .foregroundStyle(textPrimary)
                                .monospacedDigit()
                            Text("%")
                                .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(textSecondary)
                        }
                        if r.isCharging && !isStale {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.green)
                        }
                    } else {
                        Text("--")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(textSecondary)
                    }
                }
            }
            .frame(width: 50, height: 50)
            .opacity(isStale ? 0.65 : 1.0)

            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(tileBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.white.opacity(usesImageTheme ? (isLightTheme ? 0.85 : 0.18) : 0.0), lineWidth: 0.6)
        )
    }
}
