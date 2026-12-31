import XCTest
@testable import BudsPop

final class SonyWireTests: XCTestCase {
    func testFrameEncodeDecodeWithEscapesAndFragmentation() {
        // payload 刻意包含 0x3C / 0x3D / 0x3E 边界字节，验证转义与分包重组
        let payload: [UInt8] = [0x68, 0x17, 0x3C, 0x3D, 0x3E, 0x0C]
        let frame = SonyFrame(dataType: SonyDataType.dataMDR, sequence: 1, payload: payload)
        let wire = frame.encode()

        XCTAssertEqual(wire.first, 0x3E)
        XCTAssertEqual(wire.last, 0x3C)

        var decoder = SonyFrameDecoder()
        let part1 = Array(wire.prefix(5))
        let part2 = Array(wire.dropFirst(5))
        XCTAssertTrue(decoder.feed(part1).isEmpty)
        let decoded = decoder.feed(part2)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded.first, frame)
    }

    func testRealWHCH720NDeviceInfoAndBattery() {
        let modelPayload: [UInt8] = [0x05, 0x01, 0x09, 0x57, 0x48, 0x2D, 0x43, 0x48, 0x37, 0x32, 0x30, 0x4E]
        let model = SonyProtocolParser.parseDeviceInfo(modelPayload)
        XCTAssertEqual(model?.infoType, 0x01)
        XCTAssertEqual(model?.value, "WH-CH720N")

        let fwPayload: [UInt8] = [0x05, 0x02, 0x05, 0x31, 0x2E, 0x31, 0x2E, 0x34]
        let fw = SonyProtocolParser.parseDeviceInfo(fwPayload)
        XCTAssertEqual(fw?.infoType, 0x02)
        XCTAssertEqual(fw?.value, "1.1.4")

        let batteryPayload: [UInt8] = [0x23, 0x00, 0x64, 0x00]
        XCTAssertEqual(
            SonyProtocolParser.parseBattery(batteryPayload),
            .single(BatteryReading(level: 100, isCharging: false))
        )
    }

    func testRealWHCH720NNCASMDecodeAndEncode() {
        // 实机抓包：开启降噪，记忆环境声 12 档
        let ncPayload: [UInt8] = [0x67, 0x17, 0x01, 0x01, 0x00, 0x00, 0x0C]
        let state = SonyProtocolParser.parseNCASM(ncPayload)
        XCTAssertEqual(state?.mode, .noiseCancellation)
        XCTAssertEqual(state?.ambientLevel, 12)
        XCTAssertEqual(state?.focusOnVoice, false)

        // 环境声模式 15 档 + 语音聚焦
        let asmEncoded = SonyProtocolParser.encodeNCASM(mode: .transparency, ambientLevel: 15, focusOnVoice: true)
        XCTAssertEqual(asmEncoded, [0x68, 0x17, 0x01, 0x01, 0x01, 0x01, 0x0F])

        // 关闭模式
        let offEncoded = SonyProtocolParser.encodeNCASM(mode: .off, ambientLevel: 12, focusOnVoice: false)
        XCTAssertEqual(offEncoded, [0x68, 0x17, 0x01, 0x00, 0x00, 0x00, 0x0C])
    }

    func testSingleBatteryLowAlertDeduplication() {
        var tracker = LowBatteryAlertTracker()
        XCTAssertNil(tracker.evaluateSingle(BatteryReading(level: 50, isCharging: false)))
        XCTAssertNotNil(tracker.evaluateSingle(BatteryReading(level: 20, isCharging: false)))
        XCTAssertNil(tracker.evaluateSingle(BatteryReading(level: 18, isCharging: false)))
        XCTAssertNotNil(tracker.evaluateSingle(BatteryReading(level: 10, isCharging: false)))
        XCTAssertNil(tracker.evaluateSingle(BatteryReading(level: 9, isCharging: false)))
    }

    func testRealWHCH720NEQDSEEQualityAndMultipoint() {
        // 实机抓包：EQ 激昂 (0x11)
        let eqPayload: [UInt8] = [0x57, 0x00, 0x11, 0x06, 0x12, 0x09, 0x0B, 0x0A, 0x0D, 0x0F]
        XCTAssertEqual(SonyProtocolParser.parseEQPreset(eqPayload), .excited)
        XCTAssertEqual(SonyProtocolParser.encodeEQPreset(.vocal), [0x58, 0x00, 0x14, 0x00])

        // 实机抓包：连接质量 (音质优先 0x00) & DSEE (关闭 0x00)
        let qualPayload: [UInt8] = [0xE7, 0x00, 0x00]
        XCTAssertEqual(SonyProtocolParser.parseAudioParam(qualPayload)?.value, SonyConnectionQuality.soundQuality.rawValue)
        XCTAssertEqual(SonyProtocolParser.encodeConnectionQuality(.stableConnection), [0xE8, 0x00, 0x01])

        let dseePayload: [UInt8] = [0xE7, 0x01, 0x00]
        XCTAssertEqual(SonyProtocolParser.parseAudioParam(dseePayload)?.value, 0x00)
        XCTAssertEqual(SonyProtocolParser.encodeDSEE(true), [0xE8, 0x01, 0x01])

        // 实机抓包：Table 2 双设备连接开关 (开启 0x01)
        let mpPayload: [UInt8] = [0x37, 0x01, 0x01]
        XCTAssertEqual(SonyProtocolParser.parseMultipointSwitch(mpPayload), true)
        XCTAssertEqual(SonyProtocolParser.encodeMultipointSwitch(false), [0x38, 0x01, 0x00])

        // 远程关机
        XCTAssertEqual(SonyProtocolParser.encodePowerOff(), [0x24, 0x01, 0x00])
    }
}
