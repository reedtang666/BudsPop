import Foundation
import AppKit
@preconcurrency import IOBluetooth

/// 低电量阈值去重追踪器（每次连接周期对 20% / 10% 仅提醒一次，绝不刷屏）
public struct LowBatteryAlertTracker: Sendable {
    private var alertedLeft: Set<Int> = []
    private var alertedRight: Set<Int> = []
    private var alertedSingle: Set<Int> = []

    public init() {}

    public mutating func reset() {
        alertedLeft.removeAll()
        alertedRight.removeAll()
        alertedSingle.removeAll()
    }

    /// 评估当前左右耳电量，若首次跌破 20% 或 10%（且未在充电）则返回提醒文案
    public mutating func evaluate(left: BatteryReading?, right: BatteryReading?) -> String? {
        let leftMsg = check(reading: left, label: "左耳", alerted: &alertedLeft)
        let rightMsg = check(reading: right, label: "右耳", alerted: &alertedRight)
        if let l = leftMsg, let r = rightMsg {
            return "\(l)；\(r)"
        }
        return leftMsg ?? rightMsg
    }

    /// 评估头戴式单电池电量
    public mutating func evaluateSingle(_ reading: BatteryReading?) -> String? {
        check(reading: reading, label: "耳机", alerted: &alertedSingle)
    }

    private func check(reading: BatteryReading?, label: String, alerted: inout Set<Int>) -> String? {
        guard let r = reading else { return nil }
        if r.isCharging || r.level > 25 {
            alerted.removeAll()
            return nil
        }
        for threshold in [10, 20] {
            if r.level <= threshold {
                if !alerted.contains(threshold) {
                    alerted.insert(threshold)
                    // 已经直接跌破 10% 时顺便标记 20%，避免后续波动再报 20%
                    if threshold == 10 { alerted.insert(20) }
                    return "\(label)电量仅剩 \(r.level)%，请注意充电"
                }
                return nil
            }
        }
        return nil
    }
}

/// 基于欧加系标准 RFCOMM 控制协议（079A/1107）的耳机生命周期与弹窗控制器：
/// - 单一权威数据源（RFCOMM 0x0106 / 0x0204），彻底杜绝 BLE 粗粒度电量闪烁；
/// - 完整握手 + 型号能力自适应（0x0100 / 0x0103）+ 降噪/空间音频/开关/双联双向同步；
/// - 支持多副欧加耳机识别与切换；仅在拿到精准三电后弹窗，合盖/断链自动收起并复位。
@MainActor
public final class BluetoothMonitor: NSObject {
    public let store: EarbudStore
    public var onLidOpened: (() -> Void)?
    public var onLidClosed: (() -> Void)?
    public var onLowBatteryAlert: (() -> Void)?

    private var classicConnectNotif: IOBluetoothUserNotification?
    private var pairedDevice: IOBluetoothDevice?
    private var client: RFCOMMClient?
    private var sonyClient: SonyRFCOMMClient?
    private var connectTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?

    private var lastKnownLidClosed: Bool? = nil
    private var announcedCurrentLink = false
    private var lowBatteryTracker = LowBatteryAlertTracker()
    /// 旧机型游戏模式用 0x06，新机型回报 0x28 后自动切换到 0x28
    private var gameModeFeatureID: UInt8 = OppoFeatureID.gameModeLegacy

    public init(store: EarbudStore) {
        self.store = store
        super.init()
        setupClassicMonitor()
        rescanPairedDevices(announceIfAlreadyConnected: false)
    }

    public func shutdown() {
        connectTask?.cancel()
        pollTask?.cancel()
        client?.close()
        client = nil
        sonyClient?.close()
        sonyClient = nil
        classicConnectNotif?.unregister()
        classicConnectNotif = nil
    }

    public func toggleClassicConnection() {
        if pairedDevice == nil {
            rescanPairedDevices(announceIfAlreadyConnected: false)
        }
        guard let dev = pairedDevice else { return }
        if dev.isConnected() {
            teardownControlLink(hidePopup: true)
            dev.closeConnection()
        } else {
            dev.openConnection(nil, withPageTimeout: 5000, authenticationRequired: false)
        }
    }

    public func selectDevice(address: String) {
        let normalized = normalizeAddress(address)
        guard !normalized.isEmpty, normalized != store.deviceAddress else { return }
        store.preferredDeviceAddress = normalized
        teardownControlLink(hidePopup: false)
        rescanPairedDevices(announceIfAlreadyConnected: false)
    }

    public func manualRefreshBattery() {
        refreshAvailableDevicesList()
        Task { [weak self] in
            guard let self else { return }
            if let sony = self.sonyClient, sony.isOpen {
                await self.refreshSonyBattery(using: sony)
                await self.refreshSonyNCASM(using: sony)
                await self.refreshSonyAudioAndMultipoint(using: sony)
            } else if let client = self.client, client.isOpen {
                await self.refreshBattery(using: client)
                if self.store.capabilities.supportsANC { await self.refreshANC(using: client) }
                await self.refreshFeatures(using: client)
                if self.store.capabilities.supportsSpatialAudio { await self.refreshSpatialAudio(using: client) }
                if self.store.capabilities.supportsMultiConnect { await self.refreshMultiConnect(using: client) }
            } else if let dev = self.pairedDevice, dev.isConnected() {
                self.startControlLink(for: dev, announceOnSuccess: false)
            }
        }
    }

    // MARK: - 耳机控制写入

    public func setNoiseControl(mode: NoiseControlMode, depth: NoiseDepth? = nil) {
        if store.protocolKind == .sonyMDRv2 {
            setSonyNoiseControl(mode: mode, ambientLevel: store.ambientLevel, focusOnVoice: store.focusOnVoice)
            return
        }

        guard let client = self.client, client.isOpen else {
            store.showNotice("请先连接耳机后再切换噪声控制")
            return
        }
        let previousMode = store.noiseMode
        let previousDepth = store.noiseDepth
        let targetDepth = depth ?? store.noiseDepth
        store.noiseMode = mode
        if mode == .noiseCancellation {
            store.noiseDepth = targetDepth
        }

        Task { [weak self] in
            guard let self else { return }
            let payload = OppoProtocolParser.encodeNoiseControl(mode: mode, depth: targetDepth)
            do {
                _ = try await client.request(OppoCommand.setANC, payload)
            } catch let err as RFCOMMError {
                self.store.noiseMode = previousMode
                self.store.noiseDepth = previousDepth
                if case .rejected(_, 0x0E) = err {
                    self.store.showNotice("请先佩戴耳机后再切换噪声控制")
                } else {
                    self.store.showNotice("当前状态暂不支持切换该模式")
                }
                self.store.appendLog(summary: "切换降噪失败：\(err.localizedDescription)")
                await self.refreshANC(using: client)
            } catch {
                self.store.noiseMode = previousMode
                self.store.noiseDepth = previousDepth
                self.store.appendLog(summary: "切换降噪失败：\(error.localizedDescription)")
                await self.refreshANC(using: client)
            }
        }
    }

    public func setAmbientLevel(_ level: Int) {
        let clamped = min(max(level, 1), 20)
        store.ambientLevel = clamped
        guard store.protocolKind == .sonyMDRv2 else { return }
        setSonyNoiseControl(mode: .transparency, ambientLevel: clamped, focusOnVoice: store.focusOnVoice)
    }

    public func setFocusOnVoice(_ enabled: Bool) {
        store.focusOnVoice = enabled
        guard store.protocolKind == .sonyMDRv2 else { return }
        setSonyNoiseControl(mode: store.noiseMode, ambientLevel: store.ambientLevel, focusOnVoice: enabled)
    }

    public func setSonyEQPreset(_ preset: SonyEQPreset) {
        guard store.protocolKind == .sonyMDRv2, let sony = self.sonyClient, sony.isOpen else {
            store.showNotice("请先连接耳机后再切换均衡器")
            return
        }
        let previous = store.sonyEQPreset
        store.sonyEQPreset = preset
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await sony.send(payload: SonyProtocolParser.encodeEQPreset(preset))
            } catch {
                self.store.sonyEQPreset = previous
                self.store.appendLog(summary: "Sony 切换 EQ 失败：\(error.localizedDescription)")
                await self.refreshSonyAudioAndMultipoint(using: sony)
            }
        }
    }

    public func setSonyDSEE(_ enabled: Bool) {
        guard store.protocolKind == .sonyMDRv2, let sony = self.sonyClient, sony.isOpen else { return }
        let previous = store.sonyDSEE
        store.sonyDSEE = enabled
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await sony.send(payload: SonyProtocolParser.encodeDSEE(enabled))
            } catch {
                self.store.sonyDSEE = previous
                self.store.appendLog(summary: "Sony 设置 DSEE 失败：\(error.localizedDescription)")
                await self.refreshSonyAudioAndMultipoint(using: sony)
            }
        }
    }

    public func setSonyConnectionQuality(_ quality: SonyConnectionQuality) {
        guard store.protocolKind == .sonyMDRv2, let sony = self.sonyClient, sony.isOpen else { return }
        let previous = store.sonyConnectionQuality
        store.sonyConnectionQuality = quality
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await sony.send(payload: SonyProtocolParser.encodeConnectionQuality(quality))
            } catch {
                self.store.sonyConnectionQuality = previous
                self.store.appendLog(summary: "Sony 切换连接质量失败：\(error.localizedDescription)")
                await self.refreshSonyAudioAndMultipoint(using: sony)
            }
        }
    }

    public func powerOffSonyHeadphone() {
        guard store.protocolKind == .sonyMDRv2, let sony = self.sonyClient, sony.isOpen else {
            store.showNotice("耳机未连接，无法远程关机")
            return
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await sony.send(payload: SonyProtocolParser.encodePowerOff())
                self.store.appendLog(summary: "已发送 Sony 远程关机指令")
                self.teardownControlLink(hidePopup: true)
            } catch {
                self.store.showNotice("远程关机失败：\(error.localizedDescription)")
            }
        }
    }

    private func setSonyNoiseControl(mode: NoiseControlMode, ambientLevel: Int, focusOnVoice: Bool) {
        guard let sony = self.sonyClient, sony.isOpen else {
            store.showNotice("请先连接耳机后再切换噪声控制")
            return
        }
        let previousMode = store.noiseMode
        let previousLevel = store.ambientLevel
        let previousVoice = store.focusOnVoice
        store.noiseMode = mode
        store.ambientLevel = min(max(ambientLevel, 1), 20)
        store.focusOnVoice = focusOnVoice

        Task { [weak self] in
            guard let self else { return }
            let payload = SonyProtocolParser.encodeNCASM(
                mode: mode,
                ambientLevel: self.store.ambientLevel,
                focusOnVoice: self.store.focusOnVoice
            )
            do {
                _ = try await sony.send(payload: payload)
            } catch {
                self.store.noiseMode = previousMode
                self.store.ambientLevel = previousLevel
                self.store.focusOnVoice = previousVoice
                self.store.appendLog(summary: "Sony 切换降噪失败：\(error.localizedDescription)")
                await self.refreshSonyNCASM(using: sony)
            }
        }
    }

    public func setSpatialAudio(_ mode: SpatialAudioMode) {
        store.spatialAudio = mode
        Task { [weak self] in
            guard let self, let client = self.client, client.isOpen else { return }
            do {
                _ = try await client.request(OppoCommand.setSpatialAudio, [mode.rawValue])
            } catch {
                self.store.appendLog(summary: "设置空间音频失败：\(error.localizedDescription)")
                await self.refreshSpatialAudio(using: client)
            }
        }
    }

    public func setGameMode(_ enabled: Bool) {
        store.gameMode = enabled
        setFeatureSwitch(id: gameModeFeatureID, enabled: enabled, label: "游戏低延迟")
    }

    public func setWearDetection(_ enabled: Bool) {
        store.wearDetection = enabled
        setFeatureSwitch(id: OppoFeatureID.wearDetection, enabled: enabled, label: "佩戴检测")
    }

    public func setDualConnection(_ enabled: Bool) {
        if store.protocolKind == .sonyMDRv2 {
            guard let sony = self.sonyClient, sony.isOpen else { return }
            let previous = store.dualConnection
            store.dualConnection = enabled
            Task { [weak self] in
                guard let self else { return }
                do {
                    _ = try await sony.send(
                        payload: SonyProtocolParser.encodeMultipointSwitch(enabled),
                        dataType: SonyDataType.dataMDRNo2
                    )
                } catch {
                    self.store.dualConnection = previous
                    self.store.appendLog(summary: "Sony 设置双设备连接失败：\(error.localizedDescription)")
                    await self.refreshSonyAudioAndMultipoint(using: sony)
                }
            }
            return
        }

        store.dualConnection = enabled
        setFeatureSwitch(id: OppoFeatureID.dualConnection, enabled: enabled, label: "双设备连接")
        if enabled {
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(1500))
                guard let self, let client = self.client, client.isOpen else { return }
                await self.refreshMultiConnect(using: client)
            }
        }
    }

    private func setFeatureSwitch(id: UInt8, enabled: Bool, label: String) {
        Task { [weak self] in
            guard let self, let client = self.client, client.isOpen else { return }
            do {
                _ = try await client.request(OppoCommand.setFeatureSwitch, [id, enabled ? 1 : 0])
            } catch {
                self.store.appendLog(summary: "设置\(label)失败：\(error.localizedDescription)")
                await self.refreshFeatures(using: client)
            }
        }
    }

    // MARK: - 设备发现与经典蓝牙监听

    private func setupClassicMonitor() {
        classicConnectNotif = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(handleClassicConnect(_:device:))
        )
    }

    private func normalizeAddress(_ raw: String?) -> String {
        (raw ?? "").uppercased().replacingOccurrences(of: "-", with: ":")
    }

    @discardableResult
    private func refreshAvailableDevicesList() -> [IOBluetoothDevice] {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            store.availableDevices = []
            return []
        }
        let candidates = devices.filter { detectProtocolKind(of: $0) != nil }
        store.availableDevices = candidates.map { dev in
            PairedEarbudInfo(
                address: normalizeAddress(dev.addressString),
                name: dev.name ?? normalizeAddress(dev.addressString),
                isConnected: dev.isConnected(),
                protocolKind: detectProtocolKind(of: dev) ?? .oppo
            )
        }
        return candidates
    }

    private func rescanPairedDevices(announceIfAlreadyConnected: Bool) {
        let candidates = refreshAvailableDevicesList()
        guard !candidates.isEmpty else { return }

        let pref = normalizeAddress(store.preferredDeviceAddress)
        let target = candidates.first(where: { $0.isConnected() && !pref.isEmpty && normalizeAddress($0.addressString) == pref })
            ?? candidates.first(where: { $0.isConnected() })
            ?? candidates.first(where: { !pref.isEmpty && normalizeAddress($0.addressString) == pref })
            ?? candidates.first(where: { lookupOppoControlChannel(of: $0) != nil || lookupSonyMDRv2Channel(of: $0) != nil })
            ?? candidates.first

        guard let dev = target else { return }
        adoptDevice(dev)

        if dev.isConnected() {
            store.isConnectedClassic = true
            dev.register(forDisconnectNotification: self, selector: #selector(handleClassicDisconnect(_:device:)))
            startControlLink(for: dev, announceOnSuccess: announceIfAlreadyConnected)
        } else {
            store.isConnectedClassic = false
            store.linkPhase = .disconnected
        }
    }

    private func adoptDevice(_ dev: IOBluetoothDevice) {
        let nextAddr = normalizeAddress(dev.addressString)
        let switchingDevice = !store.deviceAddress.isEmpty && store.deviceAddress != nextAddr
        pairedDevice = dev
        if let name = dev.name, !name.isEmpty {
            store.deviceName = name
        }
        store.deviceAddress = nextAddr

        let kind = detectProtocolKind(of: dev) ?? .oppo
        if switchingDevice || store.protocolKind != kind {
            store.resetBatteryAndRuntimeState()
        }
        store.protocolKind = kind
        if kind == .sonyMDRv2 {
            store.formFactor = guessSonyFormFactor(name: dev.name)
            store.capabilities = .sonyOverEar
        } else {
            store.formFactor = .tws
        }
    }

    private func detectProtocolKind(of device: IOBluetoothDevice) -> HeadphoneProtocolKind? {
        if lookupSonyMDRv2Channel(of: device) != nil { return .sonyMDRv2 }
        if lookupOppoControlChannel(of: device) != nil { return .oppo }
        if isLikelySonyMDRv2ByName(device.name) { return .sonyMDRv2 }
        if isLikelyOppoEarbudsByName(device.name) { return .oppo }
        return nil
    }

    private func isLikelyOppoEarbudsByName(_ name: String?) -> Bool {
        let lower = (name ?? "").lowercased()
        return lower.contains("oppo") || lower.contains("enco") || lower.contains("oneplus") || lower.contains("realme")
    }

    private func isLikelySonyMDRv2ByName(_ name: String?) -> Bool {
        let lower = (name ?? "").lowercased()
        let hints = ["wh-ch720", "wh-1000xm5", "wh-1000xm6", "wf-1000xm5", "ult wear", "linkbuds", "wh-ch520", "wf-c700", "wf-c710", "wf-c510"]
        return hints.contains { lower.contains($0) }
    }

    private func guessSonyFormFactor(name: String?) -> DeviceFormFactor {
        let lower = (name ?? "").lowercased()
        if lower.contains("wf-") || lower.contains("linkbuds") {
            return .tws
        }
        return .overEar
    }

    @objc private func handleClassicConnect(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        guard detectProtocolKind(of: device) != nil else { return }
        refreshAvailableDevicesList()
        adoptDevice(device)
        store.isConnectedClassic = true
        store.appendLog(summary: "经典蓝牙已连接：\(store.deviceName)")
        device.register(forDisconnectNotification: self, selector: #selector(handleClassicDisconnect(_:device:)))

        announcedCurrentLink = false
        lastKnownLidClosed = nil
        startControlLink(for: device, announceOnSuccess: true)
    }

    @objc private func handleClassicDisconnect(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        refreshAvailableDevicesList()
        guard normalizeAddress(device.addressString) == store.deviceAddress || detectProtocolKind(of: device) != nil else { return }
        store.isConnectedClassic = false
        store.connectedHosts = []
        store.appendLog(summary: "经典蓝牙已断开")
        teardownControlLink(hidePopup: true)
    }

    // MARK: - RFCOMM 控制通道生命周期（按协议自动分流）

    private func startControlLink(for device: IOBluetoothDevice, announceOnSuccess: Bool) {
        if store.protocolKind == .sonyMDRv2 {
            startSonyControlLink(for: device, announceOnSuccess: announceOnSuccess)
        } else {
            startOppoControlLink(for: device, announceOnSuccess: announceOnSuccess)
        }
    }

    private func startOppoControlLink(for device: IOBluetoothDevice, announceOnSuccess: Bool) {
        connectTask?.cancel()
        connectTask = Task { [weak self] in
            guard let self else { return }
            self.store.linkPhase = .connecting

            let retryDelays: [Duration] = [
                .milliseconds(900),
                .milliseconds(1200),
                .milliseconds(2000)
            ]

            for (attempt, delay) in retryDelays.enumerated() {
                if attempt > 0 || announceOnSuccess {
                    try? await Task.sleep(for: delay)
                }
                guard !Task.isCancelled, device.isConnected() else {
                    self.store.linkPhase = .disconnected
                    return
                }

                let newClient = RFCOMMClient(device: device)
                newClient.onLog = { [weak self] summary, hex in
                    self?.store.appendLog(summary: summary, rawHex: hex)
                }
                newClient.onUnsolicitedPacket = { [weak self] pkt in
                    self?.handleUnsolicited(pkt, on: newClient)
                }
                newClient.onClose = { [weak self] in
                    self?.handleRFCOMMClosed()
                }

                do {
                    try await newClient.open()
                    self.client = newClient
                    self.store.linkPhase = .connected
                    let gotBattery = await self.performInitialHandshake(using: newClient)

                    if announceOnSuccess && !self.announcedCurrentLink && self.store.enablePopupOnLidOpen && gotBattery {
                        self.announcedCurrentLink = true
                        self.store.isLidOpen = true
                        self.onLidOpened?()
                    }
                    self.startBatteryPolling()
                    return
                } catch {
                    newClient.close()
                    self.store.appendLog(summary: "RFCOMM 第 \(attempt + 1) 次建链失败：\(error.localizedDescription)")
                    if attempt == retryDelays.count - 1 {
                        self.store.linkPhase = .failed(error.localizedDescription)
                    }
                }
            }
        }
    }

    private func startSonyControlLink(for device: IOBluetoothDevice, announceOnSuccess: Bool) {
        connectTask?.cancel()
        connectTask = Task { [weak self] in
            guard let self else { return }
            self.store.linkPhase = .connecting

            let retryDelays: [Duration] = [
                .milliseconds(600),
                .milliseconds(1200),
                .milliseconds(2000)
            ]

            for (attempt, delay) in retryDelays.enumerated() {
                if attempt > 0 || announceOnSuccess {
                    try? await Task.sleep(for: delay)
                }
                guard !Task.isCancelled, device.isConnected() else {
                    self.store.linkPhase = .disconnected
                    return
                }

                let newClient = SonyRFCOMMClient(device: device)
                newClient.onLog = { [weak self] summary, hex in
                    self?.store.appendLog(summary: summary, rawHex: hex)
                }
                newClient.onUnsolicitedPayload = { [weak self] payload in
                    self?.handleSonyUnsolicited(payload)
                }
                newClient.onClose = { [weak self] in
                    self?.handleRFCOMMClosed()
                }

                do {
                    try await newClient.open()
                    self.sonyClient = newClient
                    self.store.linkPhase = .connected
                    let gotBattery = await self.performSonyInitialHandshake(using: newClient)

                    if announceOnSuccess && !self.announcedCurrentLink && self.store.enablePopupOnLidOpen && gotBattery {
                        self.announcedCurrentLink = true
                        self.store.isLidOpen = true
                        self.onLidOpened?()
                    }
                    self.startBatteryPolling()
                    return
                } catch {
                    newClient.close()
                    self.store.appendLog(summary: "Sony RFCOMM 第 \(attempt + 1) 次建链失败：\(error.localizedDescription)")
                    if attempt == retryDelays.count - 1 {
                        self.store.linkPhase = .failed(error.localizedDescription)
                    }
                }
            }
        }
    }

    private func performSonyInitialHandshake(using client: SonyRFCOMMClient) async -> Bool {
        _ = try? await client.send(
            payload: [SonyMDRCommand.connectGetProtocolInfo, 0x00],
            expectResponseCmd: SonyMDRCommand.connectRetProtocolInfo
        )

        if let nameRaw = try? await client.send(
            payload: [SonyMDRCommand.connectGetDeviceInfo, 0x01],
            expectResponseCmd: SonyMDRCommand.connectRetDeviceInfo
        ), let info = SonyProtocolParser.parseDeviceInfo(nameRaw), !info.value.isEmpty {
            store.deviceName = info.value
            store.appendLog(summary: "Sony 型号识别：\(info.value)")
        }

        if let fwRaw = try? await client.send(
            payload: [SonyMDRCommand.connectGetDeviceInfo, 0x02],
            expectResponseCmd: SonyMDRCommand.connectRetDeviceInfo
        ), let info = SonyProtocolParser.parseDeviceInfo(fwRaw), !info.value.isEmpty {
            store.firmwareVersion = info.value
            store.appendLog(summary: "Sony 固件版本：\(info.value)")
        }

        let gotBattery = await refreshSonyBattery(using: client)
        await refreshSonyNCASM(using: client)
        await refreshSonyAudioAndMultipoint(using: client)
        return gotBattery
    }

    private func refreshSonyAudioAndMultipoint(using client: SonyRFCOMMClient) async {
        if let eqRaw = try? await client.send(
            payload: [SonyMDRCommand.eqGetParam, 0x00],
            expectResponseCmd: SonyMDRCommand.eqRetParam
        ), let preset = SonyProtocolParser.parseEQPreset(eqRaw) {
            store.sonyEQPreset = preset
        }

        if let qualRaw = try? await client.send(
            payload: [SonyMDRCommand.audioGetParam, 0x00],
            expectResponseCmd: SonyMDRCommand.audioRetParam
        ), let parsed = SonyProtocolParser.parseAudioParam(qualRaw),
           let q = SonyConnectionQuality(rawValue: parsed.value) {
            store.sonyConnectionQuality = q
        }

        if let dseeRaw = try? await client.send(
            payload: [SonyMDRCommand.audioGetParam, 0x01],
            expectResponseCmd: SonyMDRCommand.audioRetParam
        ), let parsed = SonyProtocolParser.parseAudioParam(dseeRaw) {
            store.sonyDSEE = (parsed.value != 0)
        }

        if let mpRaw = try? await client.send(
            payload: [SonyMDRCommand.t2MultipointGetParam, 0x01],
            dataType: SonyDataType.dataMDRNo2,
            expectResponseCmd: SonyMDRCommand.t2MultipointRetParam
        ), let enabled = SonyProtocolParser.parseMultipointSwitch(mpRaw) {
            store.dualConnection = enabled
        }
    }

    @discardableResult
    private func refreshSonyBattery(using client: SonyRFCOMMClient) async -> Bool {
        guard let raw = try? await client.send(
            payload: [SonyMDRCommand.batteryGetParam, 0x00],
            expectResponseCmd: SonyMDRCommand.batteryRetParam
        ), let update = SonyProtocolParser.parseBattery(raw) else {
            return false
        }
        applySonyBatteryUpdate(update)
        return true
    }

    private func refreshSonyNCASM(using client: SonyRFCOMMClient) async {
        guard let raw = try? await client.send(
            payload: [SonyMDRCommand.ncasmGetParam, 0x17],
            expectResponseCmd: SonyMDRCommand.ncasmRetParam
        ), let state = SonyProtocolParser.parseNCASM(raw) else {
            return
        }
        store.noiseMode = state.mode
        store.ambientLevel = state.ambientLevel
        store.focusOnVoice = state.focusOnVoice
    }

    private func applySonyBatteryUpdate(_ update: SonyBatteryUpdate) {
        switch update {
        case .single(let reading):
            store.formFactor = .overEar
            store.applySingleBattery(reading)
            checkLowBatteryIfNeeded()
        case .leftRight(let left, let right):
            store.formFactor = .tws
            store.applyBattery(BatterySnapshot(left: left, right: right, caseBox: nil))
            checkLowBatteryIfNeeded()
        case .cradle(let box):
            store.applyBattery(BatterySnapshot(left: nil, right: nil, caseBox: box))
        }
    }

    private func handleSonyUnsolicited(_ payload: [UInt8]) {
        guard let cmd = payload.first else { return }
        switch cmd {
        case SonyMDRCommand.batteryNtfyParam, SonyMDRCommand.batteryRetParam:
            if let update = SonyProtocolParser.parseBattery(payload) {
                applySonyBatteryUpdate(update)
            }
        case SonyMDRCommand.ncasmNtfyParam, SonyMDRCommand.ncasmRetParam:
            if let state = SonyProtocolParser.parseNCASM(payload) {
                store.noiseMode = state.mode
                store.ambientLevel = state.ambientLevel
                store.focusOnVoice = state.focusOnVoice
            }
        case SonyMDRCommand.eqNtfyParam, SonyMDRCommand.eqRetParam:
            if let preset = SonyProtocolParser.parseEQPreset(payload) {
                store.sonyEQPreset = preset
            }
        case SonyMDRCommand.audioNtfyParam, SonyMDRCommand.audioRetParam:
            if let parsed = SonyProtocolParser.parseAudioParam(payload) {
                if parsed.paramType == 0x00, let q = SonyConnectionQuality(rawValue: parsed.value) {
                    store.sonyConnectionQuality = q
                } else if parsed.paramType == 0x01 {
                    store.sonyDSEE = (parsed.value != 0)
                }
            }
        case SonyMDRCommand.t2MultipointNtfyParam, SonyMDRCommand.t2MultipointRetParam:
            if let enabled = SonyProtocolParser.parseMultipointSwitch(payload) {
                store.dualConnection = enabled
            }
        default:
            break
        }
    }

    private func teardownControlLink(hidePopup: Bool) {
        connectTask?.cancel()
        connectTask = nil
        pollTask?.cancel()
        pollTask = nil
        client?.close()
        client = nil
        sonyClient?.close()
        sonyClient = nil
        announcedCurrentLink = false
        lastKnownLidClosed = nil
        lowBatteryTracker.reset()
        store.isLidOpen = false
        store.linkPhase = .disconnected
        if hidePopup {
            onLidClosed?()
        }
    }

    private func handleRFCOMMClosed() {
        pollTask?.cancel()
        pollTask = nil
        client = nil
        sonyClient = nil
        announcedCurrentLink = false
        lastKnownLidClosed = true
        store.isLidOpen = false
        store.linkPhase = .disconnected
        onLidClosed?()

        // 如果经典蓝牙仍在线（例如耳机短暂回收了空闲 RFCOMM 通道），静默重连一次控制通道
        if let dev = pairedDevice, dev.isConnected() {
            startControlLink(for: dev, announceOnSuccess: false)
        }
    }

    // MARK: - 标准协议握手、能力自适应、事件订阅与轮询

    private func performInitialHandshake(using client: RFCOMMClient) async -> Bool {
        // 1. 0x0100 能力位图 + 0x0103 Product ID -> 动态解析该副耳机的真实能力
        let capabilityBitmap = (try? await client.request(OppoCommand.getCapability)) ?? []
        if let pidRaw = try? await client.request(OppoCommand.getProductID),
           let pid = OppoProtocolParser.parseProductID(pidRaw) {
            store.productID = pid
            store.appendLog(summary: "识别型号 ProductID=\(pid)")
        }
        store.capabilities = EarbudCapabilities.resolve(
            capabilityBitmap: capabilityBitmap,
            productID: store.productID
        )

        // 2. 0x0106 获取精准三电
        let gotBattery = await refreshBattery(using: client)

        // 3. 0x010C 获取噪声控制模式与深度
        if store.capabilities.supportsANC {
            await refreshANC(using: client)
        }

        // 4. 0x0109 获取佩戴与开合盖状态
        if let earRaw = try? await client.request(OppoCommand.getEarStatus) {
            let statuses = OppoProtocolParser.parseEarStatus(earRaw)
            if !statuses.isEmpty {
                let allClosed = statuses.allSatisfy(\.lidClosed)
                lastKnownLidClosed = allClosed
                store.isLidOpen = !allClosed
            }
        }

        // 5. 0x010D 功能开关 + 0x012A 空间音频 + 0x0112 双联列表
        await refreshFeatures(using: client)
        if store.capabilities.supportsSpatialAudio {
            await refreshSpatialAudio(using: client)
        }
        if store.capabilities.supportsMultiConnect {
            await refreshMultiConnect(using: client)
        }

        // 6. 0x0200 + 0x0205/0x0201 订阅耳机主动事件推送
        if let notifRaw = try? await client.request(OppoCommand.getNotificationCapability) {
            let events = OppoProtocolParser.parseIDList(notifRaw)
            if !events.isEmpty {
                if OppoProtocolParser.supportsMultiNotification(capabilityBitmap: capabilityBitmap) {
                    _ = try? await client.request(OppoCommand.registerMultiNotification, [UInt8(events.count)] + events)
                } else {
                    for e in events {
                        _ = try? await client.request(OppoCommand.registerNotification, [e])
                    }
                }
            }
        }

        return gotBattery
    }

    @discardableResult
    private func refreshBattery(using client: RFCOMMClient) async -> Bool {
        guard let raw = try? await client.request(OppoCommand.getBattery) else { return false }
        let snap = OppoProtocolParser.parseBattery(raw)
        if snap.hasAny {
            store.applyBattery(snap)
            checkLowBatteryIfNeeded()
            return true
        }
        return false
    }

    private func checkLowBatteryIfNeeded() {
        guard store.enableLowBatteryAlert else { return }
        let message: String?
        if store.formFactor == .overEar {
            message = lowBatteryTracker.evaluateSingle(store.singleBattery)
        } else {
            message = lowBatteryTracker.evaluate(left: store.leftBattery, right: store.rightBattery)
        }
        if let message {
            store.showNotice(message, duration: 4.5)
            onLowBatteryAlert?()
        }
    }

    private func refreshANC(using client: RFCOMMClient) async {
        guard let raw = try? await client.request(OppoCommand.getANC, [0x01, 0x01]) else { return }
        if let parsed = OppoProtocolParser.parseNoiseControl(raw) {
            store.noiseMode = parsed.mode
            if let d = parsed.depth {
                store.noiseDepth = d
            }
        }
    }

    private func refreshFeatures(using client: RFCOMMClient) async {
        let queryIDs: [UInt8] = [
            OppoFeatureID.wearDetection,
            OppoFeatureID.gameModeLegacy,
            OppoFeatureID.dualConnection,
            OppoFeatureID.gameModePrimary
        ]
        guard let raw = try? await client.request(
            OppoCommand.getFeatureSwitch,
            [UInt8(queryIDs.count)] + queryIDs
        ) else { return }
        applyFeatureSwitchMap(OppoProtocolParser.parseFeatureSwitches(raw))
    }

    private func applyFeatureSwitchMap(_ map: [UInt8: Bool]) {
        if let wear = map[OppoFeatureID.wearDetection] {
            store.wearDetection = wear
        }
        if let dual = map[OppoFeatureID.dualConnection] {
            store.dualConnection = dual
        }
        if let gameNew = map[OppoFeatureID.gameModePrimary] {
            gameModeFeatureID = OppoFeatureID.gameModePrimary
            store.gameMode = gameNew
        } else if let gameOld = map[OppoFeatureID.gameModeLegacy] {
            store.gameMode = gameOld
        }
    }

    private func refreshSpatialAudio(using client: RFCOMMClient) async {
        guard let raw = try? await client.request(OppoCommand.getSpatialAudio) else { return }
        if let mode = OppoProtocolParser.parseSpatialAudio(raw) {
            store.spatialAudio = mode
        }
    }

    private func refreshMultiConnect(using client: RFCOMMClient) async {
        guard let raw = try? await client.request(OppoCommand.getMultiConnect) else { return }
        store.connectedHosts = OppoProtocolParser.parseMultiConnect(raw)
    }

    private func startBatteryPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled, let self else { return }
                if let sony = self.sonyClient, sony.isOpen {
                    await self.refreshSonyBattery(using: sony)
                } else if let client = self.client, client.isOpen {
                    await self.refreshBattery(using: client)
                } else {
                    return
                }
            }
        }
    }

    // MARK: - 耳机主动推送处理（0x0204 / 0x0500 / 0x0503 / 0x0507 / 0x0510）

    private func handleUnsolicited(_ packet: OppoPacket, on client: RFCOMMClient) {
        switch packet.command {
        case OppoCommand.deviceRequestsUTCTime:
            let now = UInt32(Date().timeIntervalSince1970)
            client.reply(to: packet, payload: [
                0,
                UInt8(now & 0xFF),
                UInt8((now >> 8) & 0xFF),
                UInt8((now >> 16) & 0xFF),
                UInt8((now >> 24) & 0xFF)
            ])

        case OppoCommand.deviceFeatureSwitchSync:
            applyFeatureSwitchMap(OppoProtocolParser.parseFeatureSwitches(packet.payload))

        case OppoCommand.deviceMultiConnectChanged:
            Task { [weak self] in
                guard let self else { return }
                await self.refreshMultiConnect(using: client)
            }

        case OppoCommand.deviceSpatialAudioPush:
            if let mode = OppoProtocolParser.parseSpatialAudio(packet.payload) {
                store.spatialAudio = mode
            }

        case OppoCommand.notificationEvent:
            guard let eventCode = packet.payload.first else { return }
            let body = Array(packet.payload.dropFirst())
            switch eventCode {
            case 1:
                store.applyBattery(OppoProtocolParser.parseBattery(body))
                checkLowBatteryIfNeeded()
            case 2:
                let statuses = OppoProtocolParser.parseEarStatus(body)
                guard !statuses.isEmpty else { return }
                let allClosed = statuses.allSatisfy(\.lidClosed)
                let prevClosed = lastKnownLidClosed
                lastKnownLidClosed = allClosed
                store.isLidOpen = !allClosed

                if allClosed {
                    announcedCurrentLink = false
                    onLidClosed?()
                } else if prevClosed == true {
                    Task { [weak self] in
                        guard let self else { return }
                        _ = await self.refreshBattery(using: client)
                        if self.store.enablePopupOnLidOpen {
                            self.announcedCurrentLink = true
                            self.onLidOpened?()
                        }
                    }
                }
            case 3, 4:
                if let parsed = OppoProtocolParser.parseNoiseControl(body) {
                    store.noiseMode = parsed.mode
                    if let d = parsed.depth {
                        store.noiseDepth = d
                    }
                }
            case 6:
                store.connectedHosts = OppoProtocolParser.parseMultiConnect(body)
            default:
                break
            }

        default:
            break
        }
    }
}
