import Foundation

/// OPPO / OnePlus / realme RFCOMM 命令 ID（对齐 QuickBuds OPPO-PROTOCOL.md 与 buds-control）
public enum OppoCommand {
    public static let getCapability: UInt16 = 0x0100
    public static let getProductID: UInt16 = 0x0103
    public static let getBattery: UInt16 = 0x0106
    public static let getEarStatus: UInt16 = 0x0109
    public static let getANC: UInt16 = 0x010C
    public static let getFeatureSwitch: UInt16 = 0x010D
    public static let getMultiConnect: UInt16 = 0x0112
    public static let getSpatialAudio: UInt16 = 0x012A

    public static let getNotificationCapability: UInt16 = 0x0200
    public static let registerNotification: UInt16 = 0x0201
    public static let notificationEvent: UInt16 = 0x0204
    public static let registerMultiNotification: UInt16 = 0x0205

    public static let setFeatureSwitch: UInt16 = 0x0403
    public static let setANC: UInt16 = 0x0404
    public static let setSpatialAudio: UInt16 = 0x0422

    public static let deviceRequestsUTCTime: UInt16 = 0x0500
    public static let deviceFeatureSwitchSync: UInt16 = 0x0503
    public static let deviceMultiConnectChanged: UInt16 = 0x0507
    public static let deviceSpatialAudioPush: UInt16 = 0x0510
}

/// 欧加通用功能开关 ID（对齐 OPPO-Pods-Connect Protocol_Notes.md）
public enum OppoFeatureID {
    public static let wearDetection: UInt8 = 0x04
    public static let gameModeLegacy: UInt8 = 0x06
    public static let dualConnection: UInt8 = 0x11
    public static let gameModePrimary: UInt8 = 0x28
}

/// 应用层数据包：`cmd:u16le | seq:u8 | len:u16le | payload`
public struct OppoPacket: Equatable, Sendable {
    public var command: UInt16
    public var sequence: UInt8
    public var payload: [UInt8]

    public init(command: UInt16, sequence: UInt8, payload: [UInt8] = []) {
        self.command = command
        self.sequence = sequence
        self.payload = payload
    }

    public var isResponse: Bool { (command & 0x8000) != 0 }
    public var baseCommand: UInt16 { command & 0x7FFF }

    public func encoded() -> [UInt8] {
        [
            UInt8(command & 0xFF),
            UInt8((command >> 8) & 0xFF),
            sequence,
            UInt8(payload.count & 0xFF),
            UInt8((payload.count >> 8) & 0xFF)
        ] + payload
    }

    public init?(decoding bytes: [UInt8]) {
        guard bytes.count >= 5 else { return nil }
        command = UInt16(bytes[0]) | (UInt16(bytes[1]) << 8)
        sequence = bytes[2]
        let declared = Int(bytes[3]) | (Int(bytes[4]) << 8)
        payload = Array(bytes[5..<min(bytes.count, 5 + declared)])
    }
}

/// 线缆层封包：`AA | varint(L) | flags | 00 | [fsn] | chunk`
public enum OppoFraming {
    public static let startOfFrame: UInt8 = 0xAA

    public static func encodeVarint(_ value: Int) -> [UInt8] {
        var v = value
        var out: [UInt8] = []
        repeat {
            var b = UInt8(v & 0x7F)
            v >>= 7
            if v != 0 { b |= 0x80 }
            out.append(b)
        } while v != 0
        return out
    }

    public static func frames(for packet: OppoPacket, maxFrameSize: Int = 660) -> [[UInt8]] {
        let body = packet.encoded()
        let singleOverhead = 1 + encodeVarint(body.count + 2).count + 2
        if body.count + singleOverhead <= maxFrameSize {
            return [[startOfFrame] + encodeVarint(body.count + 2) + [0x00, 0x00] + body]
        }
        let chunkSize = max(32, maxFrameSize - 1 - 2 - 3)
        var out: [[UInt8]] = []
        var offset = 0
        var fsn: UInt8 = 0
        while offset < body.count {
            let end = min(offset + chunkSize, body.count)
            let flags: UInt8 = offset == 0 ? 1 : (end == body.count ? 3 : 2)
            let chunk = Array(body[offset..<end])
            out.append([startOfFrame] + encodeVarint(chunk.count + 3) + [flags, 0x00, fsn] + chunk)
            fsn &+= 1
            offset = end
        }
        return out
    }
}

/// 增量流解码器：处理分包、粘包与分片重组
public struct OppoFrameDecoder: Sendable {
    private var buffer: [UInt8] = []
    private var fragments: [UInt8] = []
    private var collectingFragments = false

    public init() {}

    public mutating func feed(_ bytes: [UInt8]) -> [OppoPacket] {
        buffer.append(contentsOf: bytes)
        var packets: [OppoPacket] = []

        while true {
            if let start = buffer.firstIndex(of: OppoFraming.startOfFrame), start > 0 {
                buffer.removeFirst(start)
            } else if buffer.first != OppoFraming.startOfFrame {
                buffer.removeAll()
                break
            }

            guard let (length, varintSize) = readVarint(at: 1) else { break }
            // 防御异常帧长度
            guard length >= 2 && length <= 4096 else {
                buffer.removeFirst()
                continue
            }

            let total = 1 + varintSize + length
            guard buffer.count >= total else { break }

            let body = Array(buffer[(1 + varintSize)..<total])
            buffer.removeFirst(total)

            guard body.count >= 2 else { continue }
            let sliceFlags = body[0] & 0x03
            if sliceFlags == 0 {
                collectingFragments = false
                if let pkt = OppoPacket(decoding: Array(body.dropFirst(2))) {
                    packets.append(pkt)
                }
                continue
            }

            guard body.count >= 3 else { continue }
            let chunk = body.dropFirst(3)
            if sliceFlags == 1 {
                fragments = Array(chunk)
                collectingFragments = true
                continue
            }
            guard collectingFragments else { continue }
            fragments.append(contentsOf: chunk)
            if sliceFlags == 3 {
                collectingFragments = false
                if let pkt = OppoPacket(decoding: fragments) {
                    packets.append(pkt)
                }
                fragments.removeAll()
            }
        }

        return packets
    }

    private func readVarint(at index: Int) -> (Int, Int)? {
        var value = 0
        var shift = 0
        var i = index
        while i < buffer.count && i < index + 3 {
            let b = buffer[i]
            value |= Int(b & 0x7F) << shift
            if (b & 0x80) == 0 {
                return (value, i - index + 1)
            }
            shift += 7
            i += 1
        }
        return nil
    }
}

public struct EarStatusReading: Equatable, Sendable {
    public let side: UInt8
    public let inCase: Bool
    public let inEar: Bool
    public let lidClosed: Bool
}

public struct BatterySnapshot: Equatable, Sendable {
    public var left: BatteryReading?
    public var right: BatteryReading?
    public var caseBox: BatteryReading?

    public var hasAny: Bool { left != nil || right != nil || caseBox != nil }
}

/// 协议载荷解析器（输入不含响应首字节 status）
public enum OppoProtocolParser {
    /// `<count>, (<side>, <level | charging<<7>) × count`
    /// side: 1=左耳, 2=右耳, 3=充电盒
    public static func parseBattery(_ payload: [UInt8]) -> BatterySnapshot {
        var snap = BatterySnapshot()
        for (side, raw) in pairs(payload) {
            let level = Int(raw & 0x7F)
            guard level > 0 && level <= 100 else { continue }
            let reading = BatteryReading(level: level, isCharging: (raw & 0x80) != 0)
            switch side {
            case 1: snap.left = reading
            case 2: snap.right = reading
            case 3: snap.caseBox = reading
            default: break
            }
        }
        return snap
    }

    /// `<count>, (<side>, <flags>) × count`
    /// bit 0: 离盒, bit 1: 入耳, bit 2: 开盖
    public static func parseEarStatus(_ payload: [UInt8]) -> [EarStatusReading] {
        // 兼容部分固件在 count 前多带 1 字节 status（对齐 OPPO-PROTOCOL.md 第 13 节）
        let list = pairs(payload)
        let effective = list.isEmpty && payload.count > 1 ? pairs(Array(payload.dropFirst())) : list
        return effective.map { side, flags in
            let clean = flags & ~0x08 // 清除 bit 3 (safe remind)
            return EarStatusReading(
                side: side,
                inCase: (clean & 0x01) == 0,
                inEar: (clean & 0x02) != 0,
                lidClosed: (clean & 0x04) == 0
            )
        }
    }

    /// `<count>, <eventId> × count`
    public static func parseIDList(_ payload: [UInt8]) -> [UInt8] {
        guard let n = payload.first.map(Int.init), n > 0, payload.count >= 1 + n else { return [] }
        return Array(payload[1...n])
    }

    /// 0x8100 能力位图判断 bit 22 (0x0205 registerMultiNotification)
    public static func supportsMultiNotification(capabilityBitmap: [UInt8]) -> Bool {
        let bitIndex = 22
        let byteIdx = bitIndex / 8
        guard byteIdx < capabilityBitmap.count else { return false }
        return (capabilityBitmap[byteIdx] & (1 << (bitIndex % 8))) != 0
    }

    /// 解析 0x810C 降噪回复或 0x0204 (event 0x03/0x04) 降噪推送：
    /// 扫描 `01 01 <low> [<high>]`
    public static func parseNoiseControl(_ payload: [UInt8]) -> (mode: NoiseControlMode, depth: NoiseDepth?)? {
        guard payload.count >= 3 else { return nil }
        guard let idx = payload.indices.dropLast(2).first(where: {
            payload[$0] == 0x01 && payload[$0 + 1] == 0x01
        }) else { return nil }

        let low = payload[idx + 2]
        let high = (idx + 3 < payload.count) ? payload[idx + 3] : 0x00

        switch (low, high) {
        case (0x10, 0x00): return (.noiseCancellation, .deep)
        case (0x20, 0x00): return (.noiseCancellation, .medium)
        case (0x40, 0x00): return (.noiseCancellation, .light)
        case (0x80, 0x00): return (.noiseCancellation, .smart)
        case (0x00, 0x01): return (.transparency, nil)
        case (0x08, 0x00): return (.off, nil)
        case (0x00, 0x08): return (.adaptive, nil)
        default: return nil
        }
    }

    /// 构造 0x0404 设置降噪模式与深度的 payload
    public static func encodeNoiseControl(mode: NoiseControlMode, depth: NoiseDepth = .deep) -> [UInt8] {
        switch mode {
        case .off: return [0x01, 0x01, 0x08]
        case .noiseCancellation: return [0x01, 0x01, depth.rawValue]
        case .transparency: return [0x01, 0x01, 0x00, 0x01]
        case .adaptive: return [0x01, 0x01, 0x00, 0x08]
        }
    }

    /// 解析 0x8103 Product ID（剥离 status 后为 3 字节小端）
    public static func parseProductID(_ payload: [UInt8]) -> String? {
        guard payload.count >= 3 else { return nil }
        let val = Int(payload[0]) | (Int(payload[1]) << 8) | (Int(payload[2]) << 16)
        guard val != 0 else { return nil }
        return String(format: "%06X", val)
    }

    /// 解析 0x810D / 0x0503 功能开关状态：`<count>, (<featureID>, <0|1>) × count`
    public static func parseFeatureSwitches(_ payload: [UInt8]) -> [UInt8: Bool] {
        var result: [UInt8: Bool] = [:]
        for (fid, val) in pairs(payload) {
            result[fid] = (val == 1)
        }
        return result
    }

    /// 解析 0x812A / 0x0510 空间音频三档类型（0=关闭, 1=固定, 2=头部跟踪）
    public static func parseSpatialAudio(_ payload: [UInt8]) -> SpatialAudioMode? {
        guard let raw = payload.first else { return nil }
        return SpatialAudioMode(rawValue: raw)
    }

    /// 解析 0x8112 / 0x0204(event 6) 双联设备列表：
    /// `<count>, (mac[6] reversed, recordLen, state, flags, nameLen, name, pad...) × count`
    public static func parseMultiConnect(_ payload: [UInt8]) -> [ConnectedHostDevice] {
        guard let count = payload.first.map(Int.init), count > 0, count <= 16 else { return [] }
        var hosts: [ConnectedHostDevice] = []
        var offset = 1
        for _ in 0..<count {
            guard offset + 10 <= payload.count else { break }
            let mac = payload[offset..<(offset + 6)]
                .reversed()
                .map { String(format: "%02X", $0) }
                .joined(separator: ":")
            let recordLen = Int(payload[offset + 6])
            let state = payload[offset + 7]
            let flags = payload[offset + 8]
            let nameLen = Int(payload[offset + 9])
            let nameStart = offset + 10
            guard nameStart + nameLen <= payload.count else { break }
            let name = String(decoding: payload[nameStart..<(nameStart + nameLen)], as: UTF8.self)
            if mac != "00:00:00:00:00:00" {
                hosts.append(ConnectedHostDevice(
                    address: mac,
                    name: name.isEmpty ? mac : name,
                    isConnected: state == 2,
                    isThisDevice: (flags & 0x01) != 0,
                    isAudioActive: (flags & 0x04) != 0
                ))
            }
            let consumedAfterRecordLen = 3 + nameLen
            offset = nameStart + nameLen + max(0, recordLen - consumedAfterRecordLen)
        }
        return hosts
    }

    private static func pairs(_ d: [UInt8]) -> [(UInt8, UInt8)] {
        guard let n = d.first.map(Int.init), n > 0, d.count >= 1 + n * 2 else { return [] }
        return (0..<n).map { (d[1 + $0 * 2], d[2 + $0 * 2]) }
    }
}
