import Foundation

public struct EarbudCapabilities: Equatable, Sendable {
    public var supportsANC: Bool = true
    public var supportsAdaptiveANC: Bool = true
    public var supportsNoiseDepth: Bool = true
    public var supportsAmbientLevel: Bool = false
    public var supportsSonyEQ: Bool = false
    public var supportsSonyDSEE: Bool = false
    public var supportsSonyConnectionQuality: Bool = false
    public var supportsRemotePowerOff: Bool = false
    public var supportsSpatialAudio: Bool = true
    public var supportsGameMode: Bool = true
    public var supportsWearDetection: Bool = true
    public var supportsMultiConnect: Bool = true

    public static let full = EarbudCapabilities()

    public static let sonyOverEar = EarbudCapabilities(
        supportsANC: true,
        supportsAdaptiveANC: false,
        supportsNoiseDepth: false,
        supportsAmbientLevel: true,
        supportsSonyEQ: true,
        supportsSonyDSEE: true,
        supportsSonyConnectionQuality: true,
        supportsRemotePowerOff: true,
        supportsSpatialAudio: false,
        supportsGameMode: false,
        supportsWearDetection: false,
        supportsMultiConnect: true
    )

    /// 结合 0x0100 能力位图与 0x0103 Product ID 计算该副耳机的真实能力
    public static func resolve(capabilityBitmap: [UInt8], productID: String?) -> EarbudCapabilities {
        var caps = EarbudCapabilities.full

        // 1. 先按硬件实时回报的 0x0100 位图约束（对齐 buds-control Capabilities.swift）
        if !capabilityBitmap.isEmpty {
            func hasBit(_ bit: Int) -> Bool {
                let idx = bit / 8
                guard idx < capabilityBitmap.count else { return false }
                return (capabilityBitmap[idx] & (1 << (bit % 8))) != 0
            }
            caps.supportsANC = hasBit(8)          // 0x010C / 0x0404
            caps.supportsMultiConnect = hasBit(29) // 0x0112 / 0x040B
            caps.supportsSpatialAudio = hasBit(40) // 0x012A / 0x0422
            if !hasBit(7) {                        // 0x0403 setSwitchFeature
                caps.supportsGameMode = false
                caps.supportsWearDetection = false
            }
        }

        // 2. 再按已知型号表微调子特性（例如入门无降噪/无自适应机型）
        if let pid = productID?.uppercased(), let profile = DeviceCatalog.profile(for: pid) {
            if !profile.hasANC {
                caps.supportsANC = false
                caps.supportsAdaptiveANC = false
                caps.supportsNoiseDepth = false
            } else {
                caps.supportsAdaptiveANC = profile.hasAdaptiveANC
                caps.supportsNoiseDepth = profile.hasNoiseDepth
            }
            if !profile.hasWearSensor {
                caps.supportsWearDetection = false
            }
        }

        return caps
    }
}

public struct DeviceProfile: Sendable {
    public let productID: String
    public let modelName: String
    public let hasANC: Bool
    public let hasAdaptiveANC: Bool
    public let hasNoiseDepth: Bool
    public let hasWearSensor: Bool
}

/// 欧加系（OPPO / OnePlus / realme）常见型号能力表（整理自 QuickBuds & OPPO-Pods-Connect）
public enum DeviceCatalog {
    public static let profiles: [String: DeviceProfile] = {
        let list: [DeviceProfile] = [
            // OPPO Enco 系列
            DeviceProfile(productID: "06C010", modelName: "OPPO Enco Free4（丹拿版）", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "066010", modelName: "OPPO Enco Free3", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "062010", modelName: "OPPO Enco Free2", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: true),
            DeviceProfile(productID: "061410", modelName: "OPPO Enco X", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "063C10", modelName: "OPPO Enco X2", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "06EC10", modelName: "OPPO Enco X4", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "06C410", modelName: "OPPO Enco Air5 Pro", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "06D810", modelName: "OPPO Enco Air5", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "065C10", modelName: "OPPO Enco Air3 Pro", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "063810", modelName: "OPPO Enco Air2 Pro", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: true),
            DeviceProfile(productID: "062410", modelName: "OPPO Enco Buds", hasANC: false, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false),
            DeviceProfile(productID: "060C12", modelName: "OPPO Enco Buds2", hasANC: false, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false),
            DeviceProfile(productID: "06A850", modelName: "OPPO Enco Buds3 Pro", hasANC: false, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false),

            // OnePlus Buds 系列
            DeviceProfile(productID: "067814", modelName: "OnePlus Buds Pro 4", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "064014", modelName: "OnePlus Buds Pro 3", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "062014", modelName: "OnePlus Buds Pro 2", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "065414", modelName: "OnePlus Buds 4", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "063C14", modelName: "OnePlus Buds 3", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "066814", modelName: "OnePlus Nord Buds 4 Pro", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "064414", modelName: "OnePlus Nord Buds 3 Pro", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "065014", modelName: "OnePlus Nord Buds 3", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false),
            DeviceProfile(productID: "065854", modelName: "OnePlus Nord Buds 3r", hasANC: false, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false),
            DeviceProfile(productID: "06E410", modelName: "OnePlus Buds Clip", hasANC: false, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: true),

            // realme Buds 系列
            DeviceProfile(productID: "066C12", modelName: "realme Buds Air8 Pro", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "066812", modelName: "realme Buds Air8", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "064C12", modelName: "realme Buds Air7 Pro", hasANC: true, hasAdaptiveANC: true, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "064812", modelName: "realme Buds Air7", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "063012", modelName: "realme Buds Air6 Pro", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "063412", modelName: "realme Buds Air6", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: true),
            DeviceProfile(productID: "063C12", modelName: "realme Buds T310", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: true, hasWearSensor: false),
            DeviceProfile(productID: "062412", modelName: "realme Buds T300", hasANC: true, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false),
            DeviceProfile(productID: "065052", modelName: "realme Buds T200 Lite", hasANC: false, hasAdaptiveANC: false, hasNoiseDepth: false, hasWearSensor: false)
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.productID, $0) })
    }()

    public static func profile(for productID: String) -> DeviceProfile? {
        profiles[productID.uppercased()]
    }
}
