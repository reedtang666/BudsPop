import Foundation
import ServiceManagement

public struct BatteryReading: Equatable, Sendable {
    public let level: Int        // 0...100
    public let isCharging: Bool

    public init(level: Int, isCharging: Bool) {
        self.level = min(max(level, 0), 100)
        self.isCharging = isCharging
    }
}

public enum NoiseControlMode: String, CaseIterable, Identifiable, Sendable {
    case noiseCancellation = "nc"
    case adaptive = "adaptive"
    case transparency = "transparency"
    case off = "off"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .noiseCancellation: "降噪"
        case .adaptive: "自适应"
        case .transparency: "通透"
        case .off: "关闭"
        }
    }

    public var iconName: String {
        switch self {
        case .noiseCancellation: "ear.badge.waveform"
        case .adaptive: "waveform.and.person.filled"
        case .transparency: "person.wave.2"
        case .off: "speaker.slash"
        }
    }
}

public enum NoiseDepth: UInt8, CaseIterable, Identifiable, Sendable {
    case smart = 0x80
    case deep = 0x10
    case medium = 0x20
    case light = 0x40

    public var id: UInt8 { rawValue }

    public var title: String {
        switch self {
        case .smart: "智能"
        case .deep: "深度"
        case .medium: "中度"
        case .light: "轻度"
        }
    }
}

public enum SpatialAudioMode: UInt8, CaseIterable, Identifiable, Sendable {
    case off = 0
    case fixed = 1
    case headTracking = 2

    public var id: UInt8 { rawValue }

    public var title: String {
        switch self {
        case .off: "关闭"
        case .fixed: "固定"
        case .headTracking: "头部跟踪"
        }
    }
}

public enum SonyEQPreset: UInt8, CaseIterable, Identifiable, Sendable {
    case off = 0x00
    case bright = 0x10
    case excited = 0x11
    case mellow = 0x12
    case relaxed = 0x13
    case vocal = 0x14
    case trebleBoost = 0x15
    case bassBoost = 0x16
    case speech = 0x17
    case manual = 0xA0
    case custom1 = 0xA1
    case custom2 = 0xA2

    public var id: UInt8 { rawValue }

    public static var quickPresets: [SonyEQPreset] {
        [.off, .excited, .bright, .mellow, .relaxed, .vocal, .bassBoost, .trebleBoost, .speech]
    }

    public var title: String {
        switch self {
        case .off: "关闭"
        case .bright: "欢快"
        case .excited: "激昂"
        case .mellow: "柔和"
        case .relaxed: "放松"
        case .vocal: "人声"
        case .trebleBoost: "高音增强"
        case .bassBoost: "低音增强"
        case .speech: "演讲"
        case .manual: "手动"
        case .custom1: "自定义 1"
        case .custom2: "自定义 2"
        }
    }
}

public enum SonyConnectionQuality: UInt8, CaseIterable, Identifiable, Sendable {
    case soundQuality = 0x00
    case stableConnection = 0x01

    public var id: UInt8 { rawValue }

    public var title: String {
        switch self {
        case .soundQuality: "音质优先"
        case .stableConnection: "稳定优先"
        }
    }
}

public struct ConnectedHostDevice: Equatable, Identifiable, Sendable {
    public let address: String
    public let name: String
    public let isConnected: Bool
    public let isThisDevice: Bool
    public let isAudioActive: Bool

    public var id: String { address }
}

public enum DeviceFormFactor: String, Equatable, Sendable {
    case tws
    case overEar
}

public enum HeadphoneProtocolKind: String, Equatable, Sendable {
    case oppo
    case sonyMDRv2
}

public struct PairedEarbudInfo: Equatable, Identifiable, Sendable {
    public let address: String
    public let name: String
    public let isConnected: Bool
    public let protocolKind: HeadphoneProtocolKind

    public var id: String { address }

    public init(
        address: String,
        name: String,
        isConnected: Bool,
        protocolKind: HeadphoneProtocolKind = .oppo
    ) {
        self.address = address
        self.name = name
        self.isConnected = isConnected
        self.protocolKind = protocolKind
    }
}

public enum MenuBarDisplayStyle: String, CaseIterable, Identifiable, Sendable {
    case ringTrio = "ring_trio"
    case compact = "compact"
    case iconOnly = "icon_only"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ringTrio: "环形三电"
        case .compact: "简洁单值"
        case .iconOnly: "纯图标"
        }
    }
}

public enum PopupStyle: String, CaseIterable, Identifiable, Sendable {
    case card = "card"
    case notch = "notch"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .card: "底部悬浮卡片"
        case .notch: "顶部刘海胶囊"
        }
    }
}

public enum PopupTheme: String, CaseIterable, Identifiable, Sendable {
    case glass = "glass"
    case classicSilver = "classic_silver"
    case deepNight = "deep_night"
    case festiveCrimson = "festive_crimson"
    case cozyCat = "cozy_cat"
    case custom = "custom"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .glass: "原生毛玻璃"
        case .classicSilver: "经典丹拿银"
        case .deepNight: "深空暗夜"
        case .festiveCrimson: "国潮迎喜"
        case .cozyCat: "萌宠橘猫"
        case .custom: "自定义图片 / GIF"
        }
    }

    public var bundledImageName: String? {
        switch self {
        case .classicSilver: "theme_classic_silver.jpg"
        case .deepNight: "theme_deep_night.jpg"
        case .festiveCrimson: "theme_festive_crimson.jpg"
        case .cozyCat: "theme_cozy_cat.jpg"
        case .glass, .custom: nil
        }
    }

    public var isLightTheme: Bool {
        switch self {
        case .classicSilver, .cozyCat: true
        default: false
        }
    }
}

public enum OverEarPopupTheme: String, CaseIterable, Identifiable, Sendable {
    case glass = "glass"
    case studioWhite = "studio_white"
    case obsidian = "obsidian"
    case auroraBlue = "aurora_blue"
    case custom = "custom"

    public var id: String { rawValue }

    public static var builtInThemes: [OverEarPopupTheme] {
        [.glass, .studioWhite, .obsidian, .auroraBlue]
    }

    public var shortTitle: String {
        switch self {
        case .glass: "毛玻璃"
        case .studioWhite: "柔光白"
        case .obsidian: "曜石黑"
        case .auroraBlue: "极光蓝"
        case .custom: "自定义"
        }
    }

    public var isLightBackdrop: Bool {
        self == .studioWhite
    }
}

public enum LinkPhase: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case failed(String)
}

public struct PacketLogEntry: Identifiable, Sendable {
    public let id = UUID()
    public let timestamp: Date
    public let summary: String
    public let rawHex: String
}

@MainActor
public final class EarbudStore: ObservableObject {
    @Published public var deviceName: String = "未连接耳机"
    @Published public var deviceAddress: String = ""
    @Published public var productID: String?
    @Published public var firmwareVersion: String?
    @Published public var formFactor: DeviceFormFactor = .tws
    @Published public var protocolKind: HeadphoneProtocolKind = .oppo
    @Published public var capabilities: EarbudCapabilities = .full
    @Published public var availableDevices: [PairedEarbudInfo] = []

    @Published public var leftBattery: BatteryReading?
    @Published public var rightBattery: BatteryReading?
    @Published public var caseBattery: BatteryReading?
    /// 头戴式单电池读数（如 Sony WH-CH720N）
    @Published public var singleBattery: BatteryReading?
    /// 耳机离盒合盖后充电盒不再上报电量时，保留上次读数并标记为历史值
    @Published public var isCaseBatteryStale: Bool = false
    @Published public var noiseMode: NoiseControlMode = .off
    @Published public var noiseDepth: NoiseDepth = .deep
    /// Sony 环境声通透等级（1...20）与语音聚焦开关
    @Published public var ambientLevel: Int = 12
    @Published public var focusOnVoice: Bool = false
    /// Sony 扩展音质与连接控制
    @Published public var sonyEQPreset: SonyEQPreset = .off
    @Published public var sonyDSEE: Bool = false
    @Published public var sonyConnectionQuality: SonyConnectionQuality = .soundQuality
    @Published public var spatialAudio: SpatialAudioMode = .off
    @Published public var gameMode: Bool = false
    @Published public var wearDetection: Bool = false
    @Published public var dualConnection: Bool = false
    @Published public var connectedHosts: [ConnectedHostDevice] = []

    @Published public var isConnectedClassic: Bool = false
    @Published public var linkPhase: LinkPhase = .disconnected
    @Published public var isLidOpen: Bool = false
    @Published public var lastUpdated: Date?
    @Published public var isPopupVisible: Bool = false
    @Published public var transientNotice: String?
    @Published public var packetLogs: [PacketLogEntry] = []

    private var noticeDismissTask: Task<Void, Never>?

    // 用户偏好设置（持久化）
    @Published public var preferredDeviceAddress: String {
        didSet { UserDefaults.standard.set(preferredDeviceAddress, forKey: "preferredDeviceAddress") }
    }
    @Published public var autoDismissSeconds: Double {
        didSet { UserDefaults.standard.set(autoDismissSeconds, forKey: "autoDismissSeconds") }
    }
    @Published public var enablePopupOnLidOpen: Bool {
        didSet { UserDefaults.standard.set(enablePopupOnLidOpen, forKey: "enablePopupOnLidOpen") }
    }
    @Published public var popupStyle: PopupStyle {
        didSet { UserDefaults.standard.set(popupStyle.rawValue, forKey: "popupStyle") }
    }
    @Published public var popupTheme: PopupTheme {
        didSet { UserDefaults.standard.set(popupTheme.rawValue, forKey: "popupTheme") }
    }
    @Published public var customThemeImagePath: String {
        didSet { UserDefaults.standard.set(customThemeImagePath, forKey: "customThemeImagePath") }
    }
    @Published public var overEarTheme: OverEarPopupTheme {
        didSet { UserDefaults.standard.set(overEarTheme.rawValue, forKey: "overEarTheme") }
    }
    @Published public var overEarCustomThemeImagePath: String {
        didSet { UserDefaults.standard.set(overEarCustomThemeImagePath, forKey: "overEarCustomThemeImagePath") }
    }
    @Published public var disableInFullscreen: Bool {
        didSet { UserDefaults.standard.set(disableInFullscreen, forKey: "disableInFullscreen") }
    }
    @Published public var menuBarStyle: MenuBarDisplayStyle {
        didSet { UserDefaults.standard.set(menuBarStyle.rawValue, forKey: "menuBarStyle") }
    }
    @Published public var enableLowBatteryAlert: Bool {
        didSet { UserDefaults.standard.set(enableLowBatteryAlert, forKey: "enableLowBatteryAlert") }
    }
    @Published public var enableGlobalHotKey: Bool {
        didSet { UserDefaults.standard.set(enableGlobalHotKey, forKey: "enableGlobalHotKey") }
    }
    @Published public var launchAtLogin: Bool = false

    public init() {
        let ud = UserDefaults.standard
        self.preferredDeviceAddress = ud.string(forKey: "preferredDeviceAddress") ?? ""
        self.autoDismissSeconds = ud.object(forKey: "autoDismissSeconds") as? Double ?? 7.0
        self.enablePopupOnLidOpen = ud.object(forKey: "enablePopupOnLidOpen") as? Bool ?? true
        self.popupStyle = PopupStyle(rawValue: ud.string(forKey: "popupStyle") ?? "") ?? .card
        self.popupTheme = PopupTheme(rawValue: ud.string(forKey: "popupTheme") ?? "") ?? .classicSilver
        self.customThemeImagePath = ud.string(forKey: "customThemeImagePath") ?? ""
        self.overEarTheme = OverEarPopupTheme(rawValue: ud.string(forKey: "overEarTheme") ?? "") ?? .glass
        self.overEarCustomThemeImagePath = ud.string(forKey: "overEarCustomThemeImagePath") ?? ""
        self.disableInFullscreen = ud.object(forKey: "disableInFullscreen") as? Bool ?? true
        self.menuBarStyle = MenuBarDisplayStyle(rawValue: ud.string(forKey: "menuBarStyle") ?? "") ?? .ringTrio
        self.enableLowBatteryAlert = ud.object(forKey: "enableLowBatteryAlert") as? Bool ?? true
        self.enableGlobalHotKey = ud.object(forKey: "enableGlobalHotKey") as? Bool ?? true
        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        let bundlePath = Bundle.main.bundlePath
        if enabled && !bundlePath.hasPrefix("/Applications/") {
            launchAtLogin = false
            showNotice("请先将 BudsPop.app 移入「应用程序」文件夹后再开启自启", duration: 4.0)
            appendLog(summary: "开机自启跳过：当前路径 \(bundlePath) 不在 /Applications")
            return
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            let status = SMAppService.mainApp.status
            launchAtLogin = (status == .enabled)
            if enabled && status == .requiresApproval {
                showNotice("请在「系统设置 → 通用 → 登录项」中允许 BudsPop", duration: 4.0)
            }
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
            showNotice("开机自启设置失败：请确保应用位于「应用程序」文件夹", duration: 4.0)
            appendLog(summary: "开机自启设置失败：\(error.localizedDescription)")
        }
    }

    public func showNotice(_ message: String, duration: Double = 2.6) {
        noticeDismissTask?.cancel()
        transientNotice = message
        noticeDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self?.transientNotice = nil
        }
    }

    public func appendLog(summary: String, rawHex: String = "") {
        let entry = PacketLogEntry(timestamp: Date(), summary: summary, rawHex: rawHex)
        packetLogs.insert(entry, at: 0)
        if packetLogs.count > 50 {
            packetLogs.removeLast(packetLogs.count - 50)
        }
    }

    public var hasAnyBattery: Bool {
        if formFactor == .overEar {
            return singleBattery != nil
        }
        return leftBattery != nil || rightBattery != nil || caseBattery != nil
    }

    public func resetBatteryAndRuntimeState() {
        leftBattery = nil
        rightBattery = nil
        caseBattery = nil
        singleBattery = nil
        isCaseBatteryStale = false
        firmwareVersion = nil
        connectedHosts = []
    }

    public func applySingleBattery(_ reading: BatteryReading) {
        singleBattery = reading
        lastUpdated = Date()
    }

    public func applyBattery(_ snap: BatterySnapshot) {
        if let l = snap.left { leftBattery = l }
        if let r = snap.right { rightBattery = r }
        if let c = snap.caseBox {
            caseBattery = c
            isCaseBatteryStale = false
        } else if (snap.left != nil || snap.right != nil), caseBattery != nil {
            // 上报了耳机但未上报充电盒（典型场景：双耳取出后合盖）-> 保留上次盒电并标为“上次”
            isCaseBatteryStale = true
        }
        if snap.hasAny { lastUpdated = Date() }
    }

    public func loadDemoData() {
        if formFactor == .overEar {
            singleBattery = BatteryReading(level: 100, isCharging: false)
            noiseMode = .noiseCancellation
            ambientLevel = 12
            isLidOpen = true
            lastUpdated = Date()
            return
        }
        leftBattery = BatteryReading(level: 100, isCharging: true)
        rightBattery = BatteryReading(level: 100, isCharging: true)
        caseBattery = BatteryReading(level: 90, isCharging: false)
        isCaseBatteryStale = false
        noiseMode = .noiseCancellation
        noiseDepth = .deep
        isLidOpen = true
        lastUpdated = Date()
    }
}
