import Foundation
@preconcurrency import IOBluetooth

public enum SonyRFCOMMError: LocalizedError {
    case serviceNotFound
    case openFailed(IOReturn)
    case notConnected
    case timeout(UInt8)

    public var errorDescription: String? {
        switch self {
        case .serviceNotFound:
            return "未在耳机 SDP 中找到 Sony MDR v2 控制服务"
        case .openFailed(let rc):
            if rc == kIOReturnError {
                return "通道被占用（请关闭手机 Sound Connect 或重连耳机）"
            }
            return String(format: "Sony RFCOMM 通道打开失败 (0x%08X)", rc)
        case .notConnected:
            return "Sony RFCOMM 通道未连接"
        case .timeout(let cmd):
            return String(format: "Sony 指令 0x%02X 超时无响应", cmd)
        }
    }
}

func makeSonyV2SDPUUID() -> IOBluetoothSDPUUID {
    IOBluetoothSDPUUID(bytes: sonyMDRv2ServiceUUIDBytes, length: 16)
}

/// 从设备缓存的 SDP 记录中查找 Sony MDR v2 控制通道 ID
func lookupSonyMDRv2Channel(of device: IOBluetoothDevice) -> BluetoothRFCOMMChannelID? {
    let uuid = makeSonyV2SDPUUID()
    if let record = device.getServiceRecord(for: uuid) {
        var ch: BluetoothRFCOMMChannelID = 0
        if record.getRFCOMMChannelID(&ch) == kIOReturnSuccess {
            return ch
        }
    }
    return nil
}

/// Sony MDR v2 经典蓝牙 RFCOMM 传输层（Stop-and-Wait ARQ + 自动回 ACK）
@MainActor
final class SonyRFCOMMClient: NSObject, IOBluetoothRFCOMMChannelDelegate {
    let device: IOBluetoothDevice
    private var channel: IOBluetoothRFCOMMChannel?
    private var decoder = SonyFrameDecoder()
    private var txSeq: UInt8 = 0
    private var pendingAck: CheckedContinuation<Void, Error>?
    private var pendingResponse: (expectedCmd: UInt8, continuation: CheckedContinuation<[UInt8], Error>)?
    private var isSending = false

    var onUnsolicitedPayload: (([UInt8]) -> Void)?
    var onLog: ((String, String) -> Void)?
    var onClose: (() -> Void)?

    init(device: IOBluetoothDevice) {
        self.device = device
    }

    var isOpen: Bool { channel?.isOpen() ?? false }

    func open() async throws {
        var channelID = lookupSonyMDRv2Channel(of: device)
        if channelID == nil {
            channelID = await queryLiveSonyChannelID()
        }
        guard let id = channelID else { throw SonyRFCOMMError.serviceNotFound }

        var ch: IOBluetoothRFCOMMChannel?
        var rc = device.openRFCOMMChannelSync(&ch, withChannelID: id, delegate: self)
        if rc != kIOReturnSuccess {
            // 缓存 SDP 失效或通道未刷新时，主动做一次实时 SDP 查询后再试一次
            if let freshID = await queryLiveSonyChannelID() {
                rc = device.openRFCOMMChannelSync(&ch, withChannelID: freshID, delegate: self)
            }
        }
        guard rc == kIOReturnSuccess, let opened = ch else {
            throw SonyRFCOMMError.openFailed(rc)
        }
        channel = opened
        txSeq = 0
        decoder.reset()
        onLog?("Sony MDR v2 RFCOMM ch=\(opened.getID()) 已打开", "")
    }

    private func queryLiveSonyChannelID() async -> BluetoothRFCOMMChannelID? {
        device.performSDPQuery(nil, uuids: [makeSonyV2SDPUUID()])
        for _ in 0..<12 {
            try? await Task.sleep(for: .milliseconds(150))
            if let found = lookupSonyMDRv2Channel(of: device) {
                return found
            }
        }
        return nil
    }

    func close() {
        channel?.setDelegate(nil)
        channel?.close()
        channel = nil
        failPending(SonyRFCOMMError.notConnected)
    }

    /// 发送一条指令并等待 ACK（可选同时等待指定 responseCmd 的回包）
    @discardableResult
    func send(
        payload: [UInt8],
        dataType: UInt8 = SonyDataType.dataMDR,
        expectResponseCmd: UInt8? = nil,
        timeout: Duration = .seconds(2.5)
    ) async throws -> [UInt8] {
        guard let channel, channel.isOpen() else { throw SonyRFCOMMError.notConnected }

        // 简单串行门闩，保证 Stop-and-Wait 交替序列号不交错
        var waits = 0
        while isSending && waits < 30 {
            try await Task.sleep(for: .milliseconds(60))
            waits += 1
        }
        isSending = true
        defer { isSending = false }

        let frame = SonyFrame(dataType: dataType, sequence: txSeq, payload: payload)
        let cmdByte = payload.first ?? 0

        if let expected = expectResponseCmd {
            return try await withCheckedThrowingContinuation { cont in
                pendingResponse = (expected, cont)
                writeFrame(frame, on: channel)
                Task { [weak self] in
                    try? await Task.sleep(for: timeout)
                    self?.timeoutResponseIfPending(expectedCmd: expected, requestCmd: cmdByte)
                }
            }
        } else {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                pendingAck = cont
                writeFrame(frame, on: channel)
                Task { [weak self] in
                    try? await Task.sleep(for: timeout)
                    self?.timeoutAckIfPending(requestCmd: cmdByte)
                }
            }
            return []
        }
    }

    private func writeFrame(_ frame: SonyFrame, on channel: IOBluetoothRFCOMMChannel) {
        let bytes = frame.encode()
        let mtu = max(Int(channel.getMTU()), 64)
        var offset = 0
        while offset < bytes.count {
            let chunkLen = min(mtu, bytes.count - offset)
            var slice = Array(bytes[offset..<(offset + chunkLen)])
            _ = channel.writeSync(&slice, length: UInt16(slice.count))
            offset += chunkLen
        }
    }

    private func sendAck(forIncomingSeq incomingSeq: UInt8) {
        guard let channel, channel.isOpen() else { return }
        let ackSeq: UInt8 = incomingSeq == 0 ? 1 : 0
        writeFrame(SonyFrame(dataType: SonyDataType.ack, sequence: ackSeq, payload: []), on: channel)
    }

    private func timeoutAckIfPending(requestCmd: UInt8) {
        guard let cont = pendingAck else { return }
        pendingAck = nil
        cont.resume(throwing: SonyRFCOMMError.timeout(requestCmd))
    }

    private func timeoutResponseIfPending(expectedCmd: UInt8, requestCmd: UInt8) {
        guard let pending = pendingResponse, pending.expectedCmd == expectedCmd else { return }
        pendingResponse = nil
        pending.continuation.resume(throwing: SonyRFCOMMError.timeout(requestCmd))
    }

    private func failPending(_ error: Error) {
        if let ack = pendingAck {
            pendingAck = nil
            ack.resume(throwing: error)
        }
        if let resp = pendingResponse {
            pendingResponse = nil
            resp.continuation.resume(throwing: error)
        }
    }

    // MARK: - IOBluetoothRFCOMMChannelDelegate

    nonisolated func rfcommChannelData(
        _ rfcommChannel: IOBluetoothRFCOMMChannel!,
        data dataPointer: UnsafeMutableRawPointer!,
        length dataLength: Int
    ) {
        guard dataPointer != nil, dataLength > 0 else { return }
        let raw = Array(UnsafeBufferPointer(
            start: dataPointer.assumingMemoryBound(to: UInt8.self),
            count: dataLength
        ))
        Task { @MainActor [weak self] in
            self?.handleIncomingBytes(raw)
        }
    }

    nonisolated func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.channel = nil
            self.failPending(SonyRFCOMMError.notConnected)
            self.onLog?("Sony RFCOMM 通道已关闭", "")
            self.onClose?()
        }
    }

    private func handleIncomingBytes(_ bytes: [UInt8]) {
        let frames = decoder.feed(bytes)
        for frame in frames {
            if frame.dataType == SonyDataType.ack {
                txSeq = frame.sequence
                if let ack = pendingAck {
                    pendingAck = nil
                    ack.resume()
                }
                continue
            }

            // 收到耳机数据包，立即回 ACK
            sendAck(forIncomingSeq: frame.sequence)

            if let cmd = frame.payload.first,
               let pending = pendingResponse,
               pending.expectedCmd == cmd {
                pendingResponse = nil
                pending.continuation.resume(returning: frame.payload)
            } else {
                onUnsolicitedPayload?(frame.payload)
            }
        }
    }
}
