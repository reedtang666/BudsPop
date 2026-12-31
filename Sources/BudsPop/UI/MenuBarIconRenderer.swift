import AppKit
import CoreGraphics
import Foundation

/// 顶部菜单栏状态栏图形渲染器（Retina @2x CoreGraphics 绘制，零后台定时器开销）
@MainActor
public enum MenuBarIconRenderer {
    public static func render(
        style: MenuBarDisplayStyle,
        formFactor: DeviceFormFactor = .tws,
        connected: Bool,
        left: BatteryReading?,
        caseBattery: BatteryReading?,
        caseStale: Bool,
        right: BatteryReading?,
        singleBattery: BatteryReading? = nil,
        isDarkBar: Bool
    ) -> NSImage {
        let fallbackSymbol = (formFactor == .overEar) ? "headphones" : "airpodspro.chargingcase.wireless"
        // 未连接或用户选「纯图标」时：返回极简矢量模板图标（自动跟随系统菜单栏颜色）
        if !connected || style == .iconOnly {
            let cfg = NSImage.SymbolConfiguration(pointSize: formFactor == .overEar ? 15.0 : 16.5, weight: .medium)
            let img = NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: "BudsPop")?
                .withSymbolConfiguration(cfg) ?? NSImage()
            img.isTemplate = true
            return img
        }

        if formFactor == .overEar {
            return renderOverEarSingleRing(level: singleBattery?.level, isDarkBar: isDarkBar)
        }

        switch style {
        case .ringTrio:
            return renderRingTrio(
                left: left?.level,
                caseLevel: caseBattery?.level,
                caseStale: caseStale,
                right: right?.level,
                isDarkBar: isDarkBar
            )
        case .compact:
            let minLevel = [left?.level, right?.level].compactMap { $0 }.min()
            return renderCompact(minLevel: minLevel, isDarkBar: isDarkBar)
        case .iconOnly:
            let cfg = NSImage.SymbolConfiguration(pointSize: 16.5, weight: .medium)
            let img = NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: "BudsPop")?
                .withSymbolConfiguration(cfg) ?? NSImage()
            img.isTemplate = true
            return img
        }
    }

    // MARK: - 头戴式单电环（彩色电量环包裹迷你头戴图标 + 右侧单数字）
    private static func renderOverEarSingleRing(level: Int?, isDarkBar: Bool) -> NSImage {
        let barH: CGFloat = 22
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .semibold)
        let text = level.map { "\($0)" } ?? "--"
        let attr = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: textNSColor(level, isDarkBar: isDarkBar)
        ])
        let textSize = attr.size()
        let ringDiameter: CGFloat = 18.5
        let gap: CGFloat = 4.0
        let pad: CGFloat = 2.0
        let totalWidth = ceil(pad * 2 + ringDiameter + gap + textSize.width)

        let image = NSImage(size: NSSize(width: totalWidth, height: barH), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let fgColor = isDarkBar ? NSColor.white : NSColor.black
            let center = CGPoint(x: pad + ringDiameter / 2, y: barH / 2)
            let radius = ringDiameter / 2 - 1.1

            ctx.saveGState()
            ctx.setLineWidth(2.0)
            let trackColor: CGColor = isDarkBar
                ? NSColor.white.withAlphaComponent(0.22).cgColor
                : NSColor.black.withAlphaComponent(0.16).cgColor
            ctx.setStrokeColor(trackColor)
            ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()

            if let lv = level, lv > 0 {
                let fraction = CGFloat(min(max(lv, 0), 100)) / 100.0
                let startAngle = CGFloat.pi / 2
                let endAngle = startAngle - fraction * CGFloat.pi * 2
                ctx.setLineCap(.round)
                ctx.setStrokeColor(ringNSColor(lv, isStale: false, isDarkBar: isDarkBar).cgColor)
                ctx.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
                ctx.strokePath()
            }
            ctx.restoreGState()

            let symCfg = NSImage.SymbolConfiguration(pointSize: 8.5, weight: .bold)
                .applying(.init(paletteColors: [fgColor.withAlphaComponent(0.95)]))
            if let sym = NSImage(systemSymbolName: "headphones", accessibilityDescription: nil)?
                .withSymbolConfiguration(symCfg) {
                let s = sym.size
                sym.draw(in: NSRect(x: center.x - s.width / 2, y: center.y - s.height / 2, width: s.width, height: s.height))
            }

            attr.draw(at: NSPoint(x: pad + ringDiameter + gap, y: (barH - textSize.height) / 2 + 0.5))
            return true
        }
        image.isTemplate = false
        return image
    }

    // MARK: - 样式 1：环形三电（左耳数字 · 充电盒外环+迷你盒 · 右耳数字）
    private static func renderRingTrio(
        left: Int?,
        caseLevel: Int?,
        caseStale: Bool,
        right: Int?,
        isDarkBar: Bool
    ) -> NSImage {
        let barH: CGFloat = 22
        let font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
        let leftText = left.map { "\($0)" } ?? "--"
        let rightText = right.map { "\($0)" } ?? "--"

        let leftAttr = NSAttributedString(string: leftText, attributes: [
            .font: font,
            .foregroundColor: textNSColor(left, isDarkBar: isDarkBar)
        ])
        let rightAttr = NSAttributedString(string: rightText, attributes: [
            .font: font,
            .foregroundColor: textNSColor(right, isDarkBar: isDarkBar)
        ])

        let leftSize = leftAttr.size()
        let rightSize = rightAttr.size()
        let ringDiameter: CGFloat = 18.5
        let gap: CGFloat = 3.5
        let horizontalPadding: CGFloat = 2.0
        let totalWidth = ceil(horizontalPadding * 2 + leftSize.width + gap + ringDiameter + gap + rightSize.width)

        let image = NSImage(size: NSSize(width: totalWidth, height: barH), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let fgColor = isDarkBar ? NSColor.white : NSColor.black
            var cursorX = horizontalPadding

            // 左耳数字
            leftAttr.draw(at: NSPoint(x: cursorX, y: (barH - leftSize.height) / 2 + 0.5))
            cursorX += leftSize.width + gap

            // 中间：充电盒圆环进度条 + 迷你耳机盒图标
            let center = CGPoint(x: cursorX + ringDiameter / 2, y: barH / 2)
            let radius = ringDiameter / 2 - 1.1
            let lineWidth: CGFloat = 2.0

            ctx.saveGState()
            ctx.setLineWidth(lineWidth)
            let trackColor: CGColor = (caseLevel == 0)
                ? NSColor.systemRed.withAlphaComponent(0.35).cgColor
                : (isDarkBar ? NSColor.white.withAlphaComponent(0.22).cgColor : NSColor.black.withAlphaComponent(0.16).cgColor)
            ctx.setStrokeColor(trackColor)
            ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()

            if let clv = caseLevel, clv > 0 {
                let fraction = CGFloat(min(max(clv, 0), 100)) / 100.0
                let startAngle = CGFloat.pi / 2
                let endAngle = startAngle - fraction * CGFloat.pi * 2
                ctx.setLineCap(.round)
                ctx.setStrokeColor(ringNSColor(clv, isStale: caseStale, isDarkBar: isDarkBar).cgColor)
                ctx.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
                ctx.strokePath()
            }
            ctx.restoreGState()

            let innerColor = (caseLevel == 0)
                ? NSColor.systemRed
                : fgColor.withAlphaComponent(caseStale ? 0.65 : 0.95)
            let symCfg = NSImage.SymbolConfiguration(pointSize: 8.5, weight: .semibold)
                .applying(.init(paletteColors: [innerColor]))
            if let sym = NSImage(systemSymbolName: "airpodspro.chargingcase.wireless", accessibilityDescription: nil)?
                .withSymbolConfiguration(symCfg) {
                let s = sym.size
                sym.draw(in: NSRect(x: center.x - s.width / 2, y: center.y - s.height / 2, width: s.width, height: s.height))
            }

            cursorX += ringDiameter + gap

            // 右耳数字
            rightAttr.draw(at: NSPoint(x: cursorX, y: (barH - rightSize.height) / 2 + 0.5))
            return true
        }

        image.isTemplate = false
        return image
    }

    // MARK: - 样式 2：简洁单值（耳机盒图标 + 较低那只耳机电量%，低电变色）
    private static func renderCompact(minLevel: Int?, isDarkBar: Bool) -> NSImage {
        let barH: CGFloat = 22
        let fgColor = isDarkBar ? NSColor.white : NSColor.black
        let symCfg = NSImage.SymbolConfiguration(pointSize: 15.5, weight: .medium)
            .applying(.init(paletteColors: [fgColor.withAlphaComponent(0.95)]))
        let sym = NSImage(systemSymbolName: "airpodspro.chargingcase.wireless", accessibilityDescription: nil)?
            .withSymbolConfiguration(symCfg)
        let symSize = sym?.size ?? NSSize(width: 18, height: 14)

        let text = minLevel.map { "\($0)%" } ?? ""
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        let attr = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: textNSColor(minLevel, isDarkBar: isDarkBar)
        ])
        let textSize = attr.size()
        let gap: CGFloat = text.isEmpty ? 0 : 4.0
        let totalWidth = ceil(2 + symSize.width + gap + textSize.width + 2)

        let image = NSImage(size: NSSize(width: totalWidth, height: barH), flipped: false) { _ in
            sym?.draw(in: NSRect(x: 2, y: (barH - symSize.height) / 2, width: symSize.width, height: symSize.height))
            if !text.isEmpty {
                attr.draw(at: NSPoint(x: 2 + symSize.width + gap, y: (barH - textSize.height) / 2 + 0.5))
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func ringNSColor(_ level: Int, isStale: Bool, isDarkBar: Bool) -> NSColor {
        if isStale {
            return isDarkBar ? NSColor.white.withAlphaComponent(0.42) : NSColor.black.withAlphaComponent(0.35)
        }
        if level <= 10 { return NSColor.systemRed }
        if level <= 20 { return NSColor.systemOrange }
        return NSColor(calibratedRed: 0.20, green: 0.84, blue: 0.42, alpha: 1.0)
    }

    private static func textNSColor(_ level: Int?, isDarkBar: Bool) -> NSColor {
        guard let lv = level else {
            return isDarkBar ? NSColor.white.withAlphaComponent(0.35) : NSColor.black.withAlphaComponent(0.35)
        }
        if lv <= 10 { return NSColor.systemRed }
        if lv <= 20 { return NSColor.systemOrange }
        return isDarkBar ? NSColor.white.withAlphaComponent(0.95) : NSColor.black.withAlphaComponent(0.88)
    }
}
