import Foundation
@preconcurrency import IOBluetooth

public enum RFCOMMError: LocalizedError {
    case serviceNotFound
    case openFailed(IOReturn)
    case notConnected
    case timeout(UInt16)
    case rejected(UInt16, UInt8)

    public var errorDescription: String? {
        switch self {
        case .serviceNotFound: "未在耳机 SDP 中找到欧加控制服务 (079A/1107)"
        case .openFailed(let rc): String(format: "RFCOMM 通道打开失败 (0x%08X)", rc)
        case .notConnected: "RFCOMM 通道未连接"
        case .timeout(let cmd): String(format: "指令 0x%04X 超时无响应", cmd)
        case .rejected(let cmd, let st): String(format: "指令 0x%04X 被拒绝 (status=%d)", cmd, st)
        }
    }
}

/// 欧加系（OPPO / OnePlus / realme）RFCOMM 控制通道 UUID 优先级列表
public let oppoControlServiceUUIDs: [[UInt8]] = [
    [0x00, 0x00, 0x07, 0x9A, 0xD1, 0x02, 0x11, 0xE1, 0x9B, 0x23, 0x00, 0x02, 0x5B, 0x00, 0xA5, 0xA5],
    [0x00, 0x00, 0x11, 0x07, 0xD1, 0x02, 0x11, 0xE1, 0x9B, 0x23, 0x00, 0x02, 0x5B, 0x00, 0xA5, 0xA5]
]

func makeSDPUUIDs() -> [IOBluetoothSDPUUID] {
    oppoControlServiceUUIDs.map { IOBluetoothSDPUUID(bytes: $0, length: 16) }
}

/// 从设备缓存的 SDP 记录中查找控制通道 ID
func lookupOppoControlChannel(of device: IOBluetoothDevice) -> BluetoothRFCOMMChannelID? {
    for uuid in makeSDPUUIDs() {
        if let record = device.getServiceRecord(for: uuid) {
            var ch: BluetoothRFCOMMChannelID = 0
            if record.getRFCOMMChannelID(&ch) == kIOReturnSuccess {
                return ch
            }
        }
    }
    return nil
}

/// 单条 RFCOMM 请求/响应传输层（严格运行在 @MainActor，与 IOBluetooth 主 RunLoop 回调模型一致）
@MainActor
final class RFCOMMClient: NSObject, IOBluetoothRFCOMMChannelDelegate {
    let device: IOBluetoothDevice
    private var channel: IOBluetoothRFCOMMChannel?
    private var decoder = OppoFrameDecoder()
    private var nextSequence: UInt8 = 1
    private var pending: [UInt8: (command: UInt16, continuation: CheckedContinuation<[UInt8], Error>)] = [:]

    var onUnsolicitedPacket: ((OppoPacket) -> Void)?
    var onLog: ((String, String) -> Void)?
    var onClose: (() -> Void)?

    init(device: IOBluetoothDevice) {
        self.device = device
    }

    var isOpen: Bool { channel?.isOpen() ?? false }

    func open() async throws {
        var channelID = lookupOppoControlChannel(of: device)
        if channelID == nil {
            device.performSDPQuery(nil, uuids: makeSDPUUIDs())
            for _ in 0..<20 where channelID == nil {
                try await Task.sleep(for: .milliseconds(200))
                channelID = lookupOppoControlChannel(of: device)
            }
        }
        guard let id = channelID else { throw RFCOMMError.serviceNotFound }

        var ch: IOBluetoothRFCOMMChannel?
        let rc = device.openRFCOMMChannelSync(&ch, withChannelID: id, delegate: self)
        guard rc == kIOReturnSuccess, let opened = ch else {
            throw RFCOMMError.openFailed(rc)
        }
        channel = opened
        onLog?("RFCOMM ch=\(id) 已打开", "")
    }

    func close() {
        channel?.setDelegate(nil)
        channel?.close()
        channel = nil
        failAll(RFCOMMError.notConnected)
    }

    /// 发送请求并等待对应响应（已剥离首字节 status；status != 0 抛错）
    func request(_ command: UInt16, _ payload: [UInt8] = [], timeout: Duration = .seconds(3)) async throws -> [UInt8] {
        guard let channel, channel.isOpen() else { throw RFCOMMError.notConnected }
        let seq = nextSequence
        nextSequence &+= 1
        if nextSequence == 0 || nextSequence == 0xFF { nextSequence = 1 }

        let response: [UInt8] = try await withCheckedThrowingContinuation { cont in
            pending[seq] = (command, cont)
            write(OppoPacket(command: command, sequence: seq, payload: payload), on: channel)
            Task { [weak self] in
                try? await Task.sleep(for: timeout)
                self?.resolve(seq, with: .failure(RFCOMMError.timeout(command)))
            }
        }

        guard let status = response.first else { return [] }
        if status != 0 {
            throw RFCOMMError.rejected(command, status)
        }
        return Array(response.dropFirst())
    }

    func reply(to packet: OppoPacket, payload: [UInt8]) {
        guard let channel, channel.isOpen() else { return }
        write(OppoPacket(command: packet.command | 0x8000, sequence: packet.sequence, payload: payload), on: channel)
    }

    private func write(_ packet: OppoPacket, on channel: IOBluetoothRFCOMMChannel) {
        let mtu = Int(channel.getMTU())
        let maxFrame = min(660, max(64, mtu))
        for var frame in OppoFraming.frames(for: packet, maxFrameSize: maxFrame) {
            let hex = frame.map { String(format: "%02X", $0) }.joined(separator: " ")
            onLog?(String(format: "TX cmd=0x%04X seq=%02X", packet.command, packet.sequence), hex)
            _ = frame.withUnsafeMutableBytes { buf in
                channel.writeSync(buf.baseAddress, length: UInt16(buf.count))
            }
        }
    }

    private func resolve(_ seq: UInt8, with result: Result<[UInt8], Error>) {
        guard let entry = pending.removeValue(forKey: seq) else { return }
        entry.continuation.resume(with: result)
    }

    private func failAll(_ error: Error) {
        let all = pending
        pending.removeAll()
        all.values.forEach { $0.continuation.resume(throwing: error) }
    }

    // MARK: - IOBluetoothRFCOMMChannelDelegate

    nonisolated func rfcommChannelData(
        _ rfcommChannel: IOBluetoothRFCOMMChannel!,
        data dataPointer: UnsafeMutableRawPointer!,
        length dataLength: Int
    ) {
        let bytes = Array(UnsafeBufferPointer(
            start: dataPointer.assumingMemoryBound(to: UInt8.self),
            count: dataLength
        ))
        MainActor.assumeIsolated {
            self.handleIncoming(bytes)
        }
    }

    nonisolated func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        MainActor.assumeIsolated {
            self.channel = nil
            self.failAll(RFCOMMError.notConnected)
            self.onLog?("RFCOMM 通道已关闭", "")
            self.onClose?()
        }
    }

    private func handleIncoming(_ bytes: [UInt8]) {
        for packet in decoder.feed(bytes) {
            let hex = packet.payload.map { String(format: "%02X", $0) }.joined(separator: " ")
            onLog?(String(format: "RX cmd=0x%04X seq=%02X", packet.command, packet.sequence), hex)
            if packet.isResponse,
               let entry = pending[packet.sequence],
               entry.command == packet.baseCommand {
                resolve(packet.sequence, with: .success(packet.payload))
            } else {
                onUnsolicitedPacket?(packet)
            }
        }
    }
}
