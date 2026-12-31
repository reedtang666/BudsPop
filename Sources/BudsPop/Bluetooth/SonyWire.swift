import Foundation

/// Sony MDR v2（Tandem）经典蓝牙 RFCOMM 服务 UUID：956C7B26-D49A-4BA8-B03F-B17D393CB6E2
/// 注意：严禁连接旧款 MDR v1 UUID（96CC203E-...），因 v2 的电量查询 0x22 在 v1 上为关机指令。
public let sonyMDRv2ServiceUUIDBytes: [UInt8] = [
    0x95, 0x6C, 0x7B, 0x26, 0xD4, 0x9A, 0x4B, 0xA8,
    0xB0, 0x3F, 0xB1, 0x7D, 0x39, 0x3C, 0xB6, 0xE2
]

public enum SonyDataType {
    public static let ack: UInt8 = 0x01
    public static let dataMDR: UInt8 = 0x0C
    public static let dataMDRNo2: UInt8 = 0x0E
}

public enum SonyMDRCommand {
    public static let connectGetProtocolInfo: UInt8 = 0x00
    public static let connectRetProtocolInfo: UInt8 = 0x01
    public static let connectGetDeviceInfo: UInt8 = 0x04
    public static let connectRetDeviceInfo: UInt8 = 0x05

    public static let batteryGetParam: UInt8 = 0x22
    public static let batteryRetParam: UInt8 = 0x23
    public static let powerSetStatus: UInt8 = 0x24
    public static let batteryNtfyParam: UInt8 = 0x25

    public static let eqGetParam: UInt8 = 0x56
    public static let eqRetParam: UInt8 = 0x57
    public static let eqSetParam: UInt8 = 0x58
    public static let eqNtfyParam: UInt8 = 0x59

    public static let ncasmGetParam: UInt8 = 0x66
    public static let ncasmRetParam: UInt8 = 0x67
    public static let ncasmSetParam: UInt8 = 0x68
    public static let ncasmNtfyParam: UInt8 = 0x69

    public static let audioGetParam: UInt8 = 0xE6
    public static let audioRetParam: UInt8 = 0xE7
    public static let audioSetParam: UInt8 = 0xE8
    public static let audioNtfyParam: UInt8 = 0xE9

    // Table 2 (dataType = 0x0E)
    public static let t2MultipointGetParam: UInt8 = 0x36
    public static let t2MultipointRetParam: UInt8 = 0x37
    public static let t2MultipointSetParam: UInt8 = 0x38
    public static let t2MultipointNtfyParam: UInt8 = 0x39
}

public struct SonyFrame: Equatable, Sendable {
    public let dataType: UInt8
    public let sequence: UInt8
    public let payload: [UInt8]

    public init(dataType: UInt8, sequence: UInt8, payload: [UInt8]) {
        self.dataType = dataType
        self.sequence = sequence
        self.payload = payload
    }

    /// 编码为带 0x3E ... 0x3C 边界、转义与 8-bit 校验和的二进制帧
    public func encode() -> [UInt8] {
        var raw: [UInt8] = [dataType, sequence]
        let len = UInt32(payload.count)
        raw.append(UInt8((len >> 24) & 0xFF))
        raw.append(UInt8((len >> 16) & 0xFF))
        raw.append(UInt8((len >> 8) & 0xFF))
        raw.append(UInt8(len & 0xFF))
        raw.append(contentsOf: payload)

        var sum: UInt8 = 0
        for b in raw { sum &+= b }
        raw.append(sum)

        var out: [UInt8] = [0x3E]
        out.reserveCapacity(raw.count + 8)
        for b in raw {
            if b == 0x3C || b == 0x3D || b == 0x3E {
                out.append(0x3D)
                out.append(b & 0xEF)
            } else {
                out.append(b)
            }
        }
        out.append(0x3C)
        return out
    }
}

/// Sony MDR v2 流式帧解码器（处理分包、粘包与 0x3D 转义）
public struct SonyFrameDecoder: Sendable {
    private var inFrame = false
    private var escaped = false
    private var buffer: [UInt8] = []

    public init() {}

    public mutating func reset() {
        inFrame = false
        escaped = false
        buffer.removeAll(keepingCapacity: false)
    }

    public mutating func feed(_ bytes: [UInt8]) -> [SonyFrame] {
        var frames: [SonyFrame] = []
        for b in bytes {
            if b == 0x3E {
                inFrame = true
                escaped = false
                buffer.removeAll(keepingCapacity: true)
                continue
            }
            if !inFrame { continue }
            if b == 0x3C {
                inFrame = false
                if let frame = Self.parseUnescaped(buffer) {
                    frames.append(frame)
                }
                buffer.removeAll(keepingCapacity: true)
                continue
            }
            if escaped {
                buffer.append(b | 0x10)
                escaped = false
            } else if b == 0x3D {
                escaped = true
            } else {
                buffer.append(b)
            }
        }
        return frames
    }

    private static func parseUnescaped(_ raw: [UInt8]) -> SonyFrame? {
        guard raw.count >= 7 else { return nil }
        let expectedSum = raw[raw.count - 1]
        var sum: UInt8 = 0
        for i in 0..<(raw.count - 1) { sum &+= raw[i] }
        guard sum == expectedSum else { return nil }

        let dataType = raw[0]
        let seq = raw[1]
        let len = (Int(raw[2]) << 24) | (Int(raw[3]) << 16) | (Int(raw[4]) << 8) | Int(raw[5])
        guard len >= 0, raw.count == 6 + len + 1 else { return nil }

        let payload = Array(raw[6..<(6 + len)])
        return SonyFrame(dataType: dataType, sequence: seq, payload: payload)
    }
}

public struct SonyNCASMState: Equatable, Sendable {
    public let inquiredType: UInt8
    public let mode: NoiseControlMode
    public let focusOnVoice: Bool
    public let ambientLevel: Int

    public init(inquiredType: UInt8 = 0x17, mode: NoiseControlMode, focusOnVoice: Bool, ambientLevel: Int) {
        self.inquiredType = inquiredType
        self.mode = mode
        self.focusOnVoice = focusOnVoice
        self.ambientLevel = min(max(ambientLevel, 1), 20)
    }
}

public enum SonyBatteryUpdate: Equatable, Sendable {
    case single(BatteryReading)
    case leftRight(left: BatteryReading, right: BatteryReading)
    case cradle(BatteryReading)
}

public enum SonyProtocolParser {
    /// 解析 0x05 设备信息响应（type=0x01 型号名, type=0x02 固件版本）
    public static func parseDeviceInfo(_ payload: [UInt8]) -> (infoType: UInt8, value: String)? {
        guard payload.count >= 3, payload[0] == SonyMDRCommand.connectRetDeviceInfo else { return nil }
        let infoType = payload[1]
        let len = Int(payload[2])
        guard payload.count >= 3 + len else { return nil }
        guard let str = String(bytes: payload[3..<(3 + len)], encoding: .utf8) else { return nil }
        return (infoType, str)
    }

    /// 解析 0x23（查询响应）或 0x25（主动推送）电量包
    /// - type 0x00: 单电池头戴 [cmd, 0x00, level, charging]
    /// - type 0x01: TWS 双耳 [cmd, 0x01, leftLevel, leftCharging, ..., rightLevel, rightCharging]
    /// - type 0x02: TWS 充电盒 [cmd, 0x02, caseLevel, caseCharging]
    public static func parseBattery(_ payload: [UInt8]) -> SonyBatteryUpdate? {
        guard payload.count >= 4,
              payload[0] == SonyMDRCommand.batteryRetParam || payload[0] == SonyMDRCommand.batteryNtfyParam else {
            return nil
        }
        let inquiredType = payload[1]
        switch inquiredType {
        case 0x00:
            let level = Int(payload[2])
            guard level <= 100 else { return nil }
            let charging = payload[3] != 0
            return .single(BatteryReading(level: level, isCharging: charging))
        case 0x01:
            guard payload.count >= 6 else { return nil }
            let leftLevel = Int(payload[2])
            let leftCharging = payload[3] != 0
            let rightLevel = Int(payload[4])
            let rightCharging = payload[5] != 0
            guard leftLevel <= 100, rightLevel <= 100 else { return nil }
            return .leftRight(
                left: BatteryReading(level: leftLevel, isCharging: leftCharging),
                right: BatteryReading(level: rightLevel, isCharging: rightCharging)
            )
        case 0x02:
            let level = Int(payload[2])
            guard level <= 100 else { return nil }
            let charging = payload[3] != 0
            return .cradle(BatteryReading(level: level, isCharging: charging))
        default:
            return nil
        }
    }

    /// 解析 0x67 / 0x69 降噪与环境声状态（支持 WH-CH720N / XM5 / ULT WEAR 的 0x17 变体）
    /// 格式：[cmd, 0x17, valueChangeStatus(0x01), ncAsmMaster(0/1), mode(0=NC, 1=ASM), voiceFocus(0/1), ambientLevel(1..20)]
    public static func parseNCASM(_ payload: [UInt8]) -> SonyNCASMState? {
        guard payload.count >= 7,
              payload[0] == SonyMDRCommand.ncasmRetParam || payload[0] == SonyMDRCommand.ncasmNtfyParam else {
            return nil
        }
        let inquiredType = payload[1]
        guard inquiredType == 0x17 else { return nil }

        let masterOn = payload[3] != 0
        let modeByte = payload[4]
        let voiceFocus = payload[5] != 0
        let level = Int(payload[6])

        let mode: NoiseControlMode
        if !masterOn {
            mode = .off
        } else if modeByte == 0x00 {
            mode = .noiseCancellation
        } else {
            mode = .transparency
        }

        return SonyNCASMState(
            inquiredType: inquiredType,
            mode: mode,
            focusOnVoice: voiceFocus,
            ambientLevel: level > 0 ? level : 12
        )
    }

    /// 编码 0x68 0x17 降噪 / 环境声 / 关闭写入指令
    public static func encodeNCASM(
        mode: NoiseControlMode,
        ambientLevel: Int,
        focusOnVoice: Bool = false
    ) -> [UInt8] {
        let clampedLevel = UInt8(min(max(ambientLevel, 1), 20))
        let voice: UInt8 = focusOnVoice ? 0x01 : 0x00
        switch mode {
        case .noiseCancellation, .adaptive:
            return [SonyMDRCommand.ncasmSetParam, 0x17, 0x01, 0x01, 0x00, voice, clampedLevel]
        case .transparency:
            return [SonyMDRCommand.ncasmSetParam, 0x17, 0x01, 0x01, 0x01, voice, clampedLevel]
        case .off:
            return [SonyMDRCommand.ncasmSetParam, 0x17, 0x01, 0x00, 0x00, voice, clampedLevel]
        }
    }

    /// 解析 0x57 / 0x59 EQ 均衡器预设
    public static func parseEQPreset(_ payload: [UInt8]) -> SonyEQPreset? {
        guard payload.count >= 3,
              payload[0] == SonyMDRCommand.eqRetParam || payload[0] == SonyMDRCommand.eqNtfyParam,
              payload[1] == 0x00 else {
            return nil
        }
        return SonyEQPreset(rawValue: payload[2])
    }

    /// 编码 0x58 EQ 预设切换指令（bandCount = 0 使用硬件内置曲线）
    public static func encodeEQPreset(_ preset: SonyEQPreset) -> [UInt8] {
        [SonyMDRCommand.eqSetParam, 0x00, preset.rawValue, 0x00]
    }

    /// 解析 0xE7 / 0xE9 音频参数（type 0x00 = 连接质量优先模式，type 0x01 = DSEE 开关）
    public static func parseAudioParam(_ payload: [UInt8]) -> (paramType: UInt8, value: UInt8)? {
        guard payload.count >= 3,
              payload[0] == SonyMDRCommand.audioRetParam || payload[0] == SonyMDRCommand.audioNtfyParam else {
            return nil
        }
        return (payload[1], payload[2])
    }

    public static func encodeDSEE(_ enabled: Bool) -> [UInt8] {
        [SonyMDRCommand.audioSetParam, 0x01, enabled ? 0x01 : 0x00]
    }

    public static func encodeConnectionQuality(_ quality: SonyConnectionQuality) -> [UInt8] {
        [SonyMDRCommand.audioSetParam, 0x00, quality.rawValue]
    }

    /// 解析 Table 2 (0x0E) 0x37 / 0x39 双设备连接开关
    public static func parseMultipointSwitch(_ payload: [UInt8]) -> Bool? {
        guard payload.count >= 3,
              payload[0] == SonyMDRCommand.t2MultipointRetParam || payload[0] == SonyMDRCommand.t2MultipointNtfyParam,
              payload[1] == 0x01 else {
            return nil
        }
        return payload[2] != 0
    }

    public static func encodeMultipointSwitch(_ enabled: Bool) -> [UInt8] {
        [SonyMDRCommand.t2MultipointSetParam, 0x01, enabled ? 0x01 : 0x00]
    }

    /// 编码远程关机指令（Table 1: 0x24 0x01 0x00）
    public static func encodePowerOff() -> [UInt8] {
        [SonyMDRCommand.powerSetStatus, 0x01, 0x00]
    }
}
