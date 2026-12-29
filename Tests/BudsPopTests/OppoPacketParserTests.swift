import XCTest
@testable import BudsPop

final class OppoWireTests: XCTestCase {
    func testEncodeAndDecodeSingleFrame() {
        let pkt = OppoPacket(command: OppoCommand.getBattery, sequence: 0x05, payload: [])
        let frames = OppoFraming.frames(for: pkt)
        XCTAssertEqual(frames.count, 1)
        XCTAssertEqual(frames[0], [0xAA, 0x07, 0x00, 0x00, 0x06, 0x01, 0x05, 0x00, 0x00])

        var decoder = OppoFrameDecoder()
        let decoded = decoder.feed(frames[0])
        XCTAssertEqual(decoded, [pkt])
    }

    func testStreamDecoderHandlesSplitAndResync() {
        let pkt = OppoPacket(command: 0x8106, sequence: 0x01, payload: [0x00, 0x03, 0x01, 0xE4, 0x02, 0xE4, 0x03, 0x64])
        let frame = OppoFraming.frames(for: pkt)[0]
        // 前面加脏字节 + 拆成两段喂给解码器
        let garbage: [UInt8] = [0x11, 0x22, 0x33]
        var decoder = OppoFrameDecoder()
        XCTAssertTrue(decoder.feed(garbage + Array(frame.prefix(5))).isEmpty)
        let out = decoder.feed(Array(frame.dropFirst(5)))
        XCTAssertEqual(out, [pkt])
    }

    func testMultiSliceFrameReassembly() {
        let bigPayload = Array(repeating: UInt8(0x42), count: 120)
        let pkt = OppoPacket(command: 0x8100, sequence: 0x02, payload: bigPayload)
        let frames = OppoFraming.frames(for: pkt, maxFrameSize: 48)
        XCTAssertGreaterThan(frames.count, 1)

        var decoder = OppoFrameDecoder()
        var results: [OppoPacket] = []
        for f in frames {
            results += decoder.feed(f)
        }
        XCTAssertEqual(results, [pkt])
    }

    func testParseBatteryPayload() {
        // 3 个部件: 左 100% 充电中(0xE4), 右 100% 充电中(0xE4), 盒 100% 未充电(0x64)
        let snap = OppoProtocolParser.parseBattery([0x03, 0x01, 0xE4, 0x02, 0xE4, 0x03, 0x64])
        XCTAssertEqual(snap.left, BatteryReading(level: 100, isCharging: true))
        XCTAssertEqual(snap.right, BatteryReading(level: 100, isCharging: true))
        XCTAssertEqual(snap.caseBox, BatteryReading(level: 100, isCharging: false))
    }

    func testParseBatteryIgnoresZeroAndInvalid() {
        let snap = OppoProtocolParser.parseBattery([0x03, 0x01, 0x00, 0x02, 0xFF, 0x03, 0x5A])
        XCTAssertNil(snap.left)
        XCTAssertNil(snap.right)
        XCTAssertEqual(snap.caseBox, BatteryReading(level: 90, isCharging: false))
    }

    func testParseEarStatusLidOpenAndClosed() {
        let closed = OppoProtocolParser.parseEarStatus([0x03, 0x01, 0x00, 0x02, 0x00, 0x03, 0x00])
        XCTAssertEqual(closed.count, 3)
        XCTAssertTrue(closed.allSatisfy(\.lidClosed))

        let openInCase = OppoProtocolParser.parseEarStatus([0x03, 0x01, 0x04, 0x02, 0x04, 0x03, 0x04])
        XCTAssertEqual(openInCase.count, 3)
        XCTAssertTrue(openInCase.allSatisfy { !$0.lidClosed && $0.inCase })
    }

    func testCapabilityMultiNotificationBit22() {
        // bit 22 = byte 2, bit 6 (0x40)
        XCTAssertTrue(OppoProtocolParser.supportsMultiNotification(capabilityBitmap: [0x00, 0x00, 0x40]))
        XCTAssertFalse(OppoProtocolParser.supportsMultiNotification(capabilityBitmap: [0x00, 0x00, 0x00]))
    }

    func testParseAndEncodeNoiseControl() {
        XCTAssertEqual(OppoProtocolParser.encodeNoiseControl(mode: .off), [0x01, 0x01, 0x08])
        XCTAssertEqual(OppoProtocolParser.encodeNoiseControl(mode: .noiseCancellation, depth: .deep), [0x01, 0x01, 0x10])
        XCTAssertEqual(OppoProtocolParser.encodeNoiseControl(mode: .noiseCancellation, depth: .smart), [0x01, 0x01, 0x80])
        XCTAssertEqual(OppoProtocolParser.encodeNoiseControl(mode: .transparency), [0x01, 0x01, 0x00, 0x01])
        XCTAssertEqual(OppoProtocolParser.encodeNoiseControl(mode: .adaptive), [0x01, 0x01, 0x00, 0x08])

        let ncDeep = OppoProtocolParser.parseNoiseControl([0x01, 0x01, 0x10, 0x00])
        XCTAssertEqual(ncDeep?.mode, .noiseCancellation)
        XCTAssertEqual(ncDeep?.depth, .deep)

        let ncSmart = OppoProtocolParser.parseNoiseControl([0x01, 0x01, 0x80, 0x00])
        XCTAssertEqual(ncSmart?.mode, .noiseCancellation)
        XCTAssertEqual(ncSmart?.depth, .smart)

        let trans = OppoProtocolParser.parseNoiseControl([0x01, 0x01, 0x00, 0x01])
        XCTAssertEqual(trans?.mode, .transparency)

        let adapt = OppoProtocolParser.parseNoiseControl([0x01, 0x01, 0x00, 0x08])
        XCTAssertEqual(adapt?.mode, .adaptive)

        let off = OppoProtocolParser.parseNoiseControl([0x01, 0x01, 0x08, 0x00])
        XCTAssertEqual(off?.mode, .off)
    }

    @MainActor
    func testCaseBatteryStaleMemory() {
        let store = EarbudStore()
        // 首次上报完整三电
        store.applyBattery(BatterySnapshot(
            left: BatteryReading(level: 100, isCharging: false),
            right: BatteryReading(level: 100, isCharging: false),
            caseBox: BatteryReading(level: 90, isCharging: false)
        ))
        XCTAssertEqual(store.caseBattery?.level, 90)
        XCTAssertFalse(store.isCaseBatteryStale)

        // 双耳取出合盖后只报左右耳、不报充电盒 -> 保留 90% 并标为 stale
        store.applyBattery(BatterySnapshot(
            left: BatteryReading(level: 95, isCharging: false),
            right: BatteryReading(level: 95, isCharging: false),
            caseBox: nil
        ))
        XCTAssertEqual(store.caseBattery?.level, 90)
        XCTAssertTrue(store.isCaseBatteryStale)
    }

    func testParseProductIDAndCapabilitiesResolve() {
        // Enco Free4: 10 C0 06 -> 06C010
        let pid = OppoProtocolParser.parseProductID([0x10, 0xC0, 0x06])
        XCTAssertEqual(pid, "06C010")
        let free4Caps = EarbudCapabilities.resolve(capabilityBitmap: [], productID: pid)
        XCTAssertTrue(free4Caps.supportsANC)
        XCTAssertTrue(free4Caps.supportsAdaptiveANC)
        XCTAssertTrue(free4Caps.supportsNoiseDepth)

        // 入门款 Enco Buds (062410): 自动隐藏 ANC 与佩戴检测
        let budsCaps = EarbudCapabilities.resolve(capabilityBitmap: [], productID: "062410")
        XCTAssertFalse(budsCaps.supportsANC)
        XCTAssertFalse(budsCaps.supportsAdaptiveANC)
        XCTAssertFalse(budsCaps.supportsWearDetection)
    }

    func testParseFeatureSwitchesAndSpatialAudio() {
        let map = OppoProtocolParser.parseFeatureSwitches([0x03, 0x04, 0x01, 0x11, 0x01, 0x28, 0x00])
        XCTAssertEqual(map[OppoFeatureID.wearDetection], true)
        XCTAssertEqual(map[OppoFeatureID.dualConnection], true)
        XCTAssertEqual(map[OppoFeatureID.gameModePrimary], false)

        XCTAssertEqual(OppoProtocolParser.parseSpatialAudio([0x00]), .off)
        XCTAssertEqual(OppoProtocolParser.parseSpatialAudio([0x01]), .fixed)
        XCTAssertEqual(OppoProtocolParser.parseSpatialAudio([0x02]), .headTracking)
    }

    func testParseMultiConnectDevices() {
        // 1 台设备: MAC 48:1D:94:E8:E6:A8 (倒序 -> A8:E6:E8:94:1D:48), recordLen=6, state=2(已连), flags=0x01(本机), name="Mac"
        let payload: [UInt8] = [
            0x01,
            0x48, 0x1D, 0x94, 0xE8, 0xE6, 0xA8,
            0x06,
            0x02,
            0x01,
            0x03,
            0x4D, 0x61, 0x63
        ]
        let hosts = OppoProtocolParser.parseMultiConnect(payload)
        XCTAssertEqual(hosts.count, 1)
        XCTAssertEqual(hosts[0].address, "A8:E6:E8:94:1D:48")
        XCTAssertEqual(hosts[0].name, "Mac")
        XCTAssertTrue(hosts[0].isConnected)
        XCTAssertTrue(hosts[0].isThisDevice)
    }

    func testLowBatteryAlertTrackerDeduplicatesAndResets() {
        var tracker = LowBatteryAlertTracker()

        // 正常电量不提醒
        XCTAssertNil(tracker.evaluate(
            left: BatteryReading(level: 60, isCharging: false),
            right: BatteryReading(level: 55, isCharging: false)
        ))

        // 左耳跌破 20% -> 首次提醒
        let msg20 = tracker.evaluate(
            left: BatteryReading(level: 18, isCharging: false),
            right: BatteryReading(level: 55, isCharging: false)
        )
        XCTAssertNotNil(msg20)
        XCTAssertTrue(msg20?.contains("左耳") == true)

        // 同一阈值不重复刷屏
        XCTAssertNil(tracker.evaluate(
            left: BatteryReading(level: 15, isCharging: false),
            right: BatteryReading(level: 55, isCharging: false)
        ))

        // 继续跌破 10% -> 再次提醒
        let msg10 = tracker.evaluate(
            left: BatteryReading(level: 9, isCharging: false),
            right: BatteryReading(level: 55, isCharging: false)
        )
        XCTAssertNotNil(msg10)

        // 充电中不提醒，且自动复位
        XCTAssertNil(tracker.evaluate(
            left: BatteryReading(level: 15, isCharging: true),
            right: BatteryReading(level: 55, isCharging: false)
        ))

        // 停止充电且仍低于 20% -> 复位后可重新提醒
        XCTAssertNotNil(tracker.evaluate(
            left: BatteryReading(level: 18, isCharging: false),
            right: BatteryReading(level: 55, isCharging: false)
        ))
    }

    @MainActor
    func testMenuBarIconRendererOutputsValidImages() {
        let ring = MenuBarIconRenderer.render(
            style: .ringTrio,
            connected: true,
            left: BatteryReading(level: 85, isCharging: false),
            caseBattery: BatteryReading(level: 60, isCharging: false),
            caseStale: false,
            right: BatteryReading(level: 18, isCharging: false),
            isDarkBar: true
        )
        XCTAssertGreaterThan(ring.size.width, 40)
        XCTAssertEqual(ring.size.height, 22)

        let disconnected = MenuBarIconRenderer.render(
            style: .ringTrio,
            connected: false,
            left: nil,
            caseBattery: nil,
            caseStale: false,
            right: nil,
            isDarkBar: true
        )
        XCTAssertTrue(disconnected.isTemplate)
    }
}
