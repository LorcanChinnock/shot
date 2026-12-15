import CoreGraphics
import CoreText
import Foundation
import Synchronization

public enum StickerArt {
    public static let accent = RGBA(hex: 0xFFD43B)
    public static let ink = RGBA(hex: 0x16161A)
    static let grid: CGFloat = 48
    static let outlineWidth: CGFloat = 3

    public static func canDraw(_ sticker: Sticker) -> Bool {
        switch sticker.source {
        case let .emoji(emoji): emojiBounds(of: emoji) != nil
        case .shot: true
        case let .mine(id): library?.image(for: id) != nil
        }
    }

    public static var library: StickerLibrary? {
        get { activeLibrary.withLock { $0 } }
        set { activeLibrary.withLock { $0 = newValue } }
    }

    static func forget(_ source: Sticker.Source) {
        rendered.withLock { entries in entries.removeAll { $0.sticker.source == source } }
    }

    @discardableResult
    public static func draw(_ sticker: Sticker, in rect: CGRect, ctx: CGContext) -> Bool {
        guard rect.width > 0, rect.height > 0 else {
            return false
        }
        let side = min(rect.width, rect.height)
        let square = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        switch sticker.source {
        case let .emoji(emoji):
            return drawEmoji(emoji, in: square, ctx: ctx)
        case let .shot(shot):
            drawShot(shot, fill: sticker.tint ?? accent, in: square, ctx: ctx)
            return true
        case let .mine(id):
            guard let image = library?.image(for: id) else {
                return false
            }
            drawPicture(image, in: square, ctx: ctx)
            return true
        }
    }

    private static func drawPicture(_ image: CGImage, in square: CGRect, ctx: CGContext) {
        let fit = min(square.width / CGFloat(image.width), square.height / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * fit, height: CGFloat(image.height) * fit)
        let rect = CGRect(x: square.midX - size.width / 2, y: square.midY - size.height / 2, width: size.width, height: size.height)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: rect.minY + rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: rect)
        ctx.restoreGState()
    }

    public static func image(of sticker: Sticker, side: Int) -> CGImage? {
        guard side > 0 else {
            return nil
        }
        if let cached = rendered.withLock({ entries in entries.first { $0.sticker == sticker && $0.side == side }?.image }) {
            return cached
        }
        guard let ctx = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
            return nil
        }
        ctx.translateBy(x: 0, y: CGFloat(side))
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        guard draw(sticker, in: CGRect(x: 0, y: 0, width: side, height: side), ctx: ctx), let image = ctx.makeImage() else {
            return nil
        }
        rendered.withLock { entries in
            entries.removeAll { $0.sticker == sticker && $0.side == side }
            entries.append((sticker, side, image))
            if entries.count > maxRendered {
                entries.removeFirst(entries.count - maxRendered)
            }
        }
        return image
    }

    static func renderSide(for rect: CGRect, pixelScale: CGFloat) -> Int {
        let pixels = max(rect.width, rect.height) * max(pixelScale, 0.01)
        let step: CGFloat = 32
        return max(Int(((pixels / step).rounded(.up) * step)), Int(step))
    }

    private static let maxRendered = 24
    private static let activeLibrary = Mutex<StickerLibrary?>(nil)
    private static let rendered = Mutex<[(sticker: Sticker, side: Int, image: CGImage)]>([])
    private static let measured = Mutex<[String: CGRect?]>([:])
    private static let probeSize: CGFloat = 100

    static func emojiBounds(of emoji: String) -> CGRect? {
        if let known = measured.withLock({ $0[emoji] }) {
            return known
        }
        let bounds = measureEmoji(emoji)
        measured.withLock { $0[emoji] = bounds }
        return bounds
    }

    private static func emojiLine(_ emoji: String, size: CGFloat) -> CoreTextLine? {
        let line = CoreTextShaper.line(emoji, font: TextFont(size: size), color: ink)
        let runs = CTLineGetGlyphRuns(line.line) as? [CTRun] ?? []
        guard !runs.isEmpty else {
            return nil
        }
        for run in runs {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName as String] else {
                return nil
            }
            let object = value as AnyObject
            guard CFGetTypeID(object) == CTFontGetTypeID() else {
                return nil
            }
            if CTFontCopyPostScriptName(unsafeBitCast(object, to: CTFont.self)) as String == "LastResort" {
                return nil
            }
        }
        return line
    }

    private static func measureEmoji(_ emoji: String) -> CGRect? {
        guard !emoji.isEmpty, let line = emojiLine(emoji, size: probeSize) else {
            return nil
        }
        let side = Int(probeSize * 4)
        let origin = CGPoint(x: probeSize, y: probeSize * 2.5)
        guard let ctx = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
            return nil
        }
        ctx.translateBy(x: 0, y: CGFloat(side))
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(line, at: origin, outlined: false)
        guard let bitmap = ctx.makeBitmap() else {
            return nil
        }
        var minX = side, minY = side, maxX = -1, maxY = -1
        let bytes = bitmap.pixels, bytesPerRow = bitmap.bytesPerRow
        for y in 0..<bitmap.height {
            let row = bytes.startIndex + y * bytesPerRow
            for x in 0..<bitmap.width where bytes[row + x * 4 + 3] > 8 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else {
            return nil
        }
        return CGRect(
            x: (CGFloat(minX) - origin.x) / probeSize, y: (CGFloat(minY) - origin.y) / probeSize,
            width: CGFloat(maxX - minX + 1) / probeSize, height: CGFloat(maxY - minY + 1) / probeSize
        )
    }

    private static func drawEmoji(_ emoji: String, in square: CGRect, ctx: CGContext) -> Bool {
        guard let bounds = emojiBounds(of: emoji), bounds.width > 0, bounds.height > 0 else {
            return false
        }
        let size = square.width / max(bounds.width, bounds.height)
        guard let line = emojiLine(emoji, size: size) else {
            return false
        }
        let origin = CGPoint(x: square.midX - bounds.midX * size, y: square.midY - bounds.midY * size)
        ctx.saveGState()
        ctx.clip(to: square)
        ctx.draw(line, at: origin, outlined: false)
        ctx.restoreGState()
        return true
    }

    private static func drawShot(_ sticker: ShotSticker, fill: RGBA, in square: CGRect, ctx: CGContext) {
        let unit = square.width / grid
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: square.minX, y: square.minY)
        ctx.scaleBy(x: unit, y: unit)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        let palette = StickerPalette(fill: fill)
        for part in StickerShapes.parts(of: sticker) {
            switch part {
            case let .shape(path, paint):
                ctx.setFillColor(palette.color(paint).cgColor)
                ctx.fill(path)
                ctx.setStrokeColor(ink.cgColor)
                ctx.setLineWidth(outlineWidth)
                ctx.stroke(path)
            case let .fill(path, paint):
                ctx.setFillColor(palette.color(paint).cgColor)
                ctx.fill(path)
            case let .stroke(path, paint, width):
                ctx.setStrokeColor(palette.color(paint).cgColor)
                ctx.setLineWidth(width)
                ctx.stroke(path)
            case let .label(text):
                drawLabel(text, color: palette.mark, unit: unit, ctx: ctx)
            }
        }
    }

    private static func drawLabel(_ text: String, color: RGBA, unit: CGFloat, ctx: CGContext) {
        let roomWidth: CGFloat = 34
        let wanted: CGFloat = 13
        let measured = TextLayout(string: text, fontSize: wanted * unit, color: color)
        guard let first = measured.lines.first, first.width > 0 else {
            return
        }
        let fitted = min(wanted, wanted * roomWidth * unit / first.width)
        let layout = TextLayout(string: text, fontSize: fitted * unit, color: color)
        guard let line = layout.lines.first else {
            return
        }
        ctx.saveGState()
        ctx.scaleBy(x: 1 / unit, y: 1 / unit)
        let center = CGPoint(x: 24 * unit, y: 24 * unit)
        ctx.draw(line, at: CGPoint(x: center.x - line.width / 2, y: center.y + (line.ascent - line.descent) / 2), outlined: false)
        ctx.restoreGState()
    }
}

struct StickerPalette {
    enum Paint {
        case main, mark, paper, ink, shine
    }

    let fill: RGBA

    var mark: RGBA { fill.contrastingInk == RGBA(1, 1, 1) ? RGBA(1, 1, 1) : StickerArt.ink }

    func color(_ paint: Paint) -> RGBA {
        switch paint {
        case .main: fill
        case .mark: mark
        case .paper: RGBA(1, 1, 1)
        case .ink: StickerArt.ink
        case .shine: RGBA(1, 1, 1, 0.7)
        }
    }
}

enum StickerShapes {
    enum Part {
        case shape(CGPath, StickerPalette.Paint)
        case fill(CGPath, StickerPalette.Paint)
        case stroke(CGPath, StickerPalette.Paint, width: CGFloat)
        case label(String)
    }

    static func parts(of sticker: ShotSticker) -> [Part] {
        let thick: CGFloat = 4.5
        let ink = StickerArt.outlineWidth
        switch sticker {
        case .check:
            return [.shape(circle(24, 24, 19), .main), .stroke(polyline([(15, 24.5), (21, 30.5), (33, 17.5)]), .mark, width: thick)]
        case .cross:
            return [.shape(circle(24, 24, 19), .main), .stroke(lines([((17, 17), (31, 31)), ((31, 17), (17, 31))]), .mark, width: thick)]
        case .question:
            let hook = CGMutablePath()
            hook.move(to: CGPoint(x: 18.5, y: 19))
            hook.addArc(center: CGPoint(x: 24, y: 18.9), radius: 5.5, startAngle: .pi, endAngle: 2 * .pi + 1.1, clockwise: false)
            hook.addCurve(to: CGPoint(x: 24, y: 27.8), control1: CGPoint(x: 24.7, y: 24.8), control2: CGPoint(x: 24, y: 25.8))
            return [.shape(circle(24, 24, 19), .main), .stroke(hook, .mark, width: 4), .fill(circle(24, 34, 2.6), .mark)]
        case .warning:
            return [
                .shape(polygon([(24, 6), (44, 41), (4, 41)]), .main),
                .stroke(polyline([(24, 18), (24, 29)]), .mark, width: thick), .fill(circle(24, 35, 2.6), .mark),
            ]
        case .info:
            return [.shape(circle(24, 24, 19), .main), .stroke(polyline([(24, 22), (24, 33)]), .mark, width: thick), .fill(circle(24, 15.5, 2.8), .mark)]
        case .star:
            return [.shape(polygon([(24, 5), (29.6, 17), (42.6, 18.4), (32.9, 27.2), (35.7, 40), (24, 33.4), (12.3, 40), (15.1, 27.2), (5.4, 18.4), (18.4, 17)]), .main)]
        case .heart:
            let heart = CGMutablePath()
            heart.move(to: CGPoint(x: 24, y: 41))
            heart.addCurve(to: CGPoint(x: 6, y: 18), control1: CGPoint(x: 24, y: 41), control2: CGPoint(x: 6, y: 30))
            heart.addArc(center: CGPoint(x: 15, y: 17), radius: 9.06, startAngle: atan2(1, -9), endAngle: atan2(-1, 9) + 2 * .pi, clockwise: false)
            heart.addArc(center: CGPoint(x: 33, y: 17), radius: 9.06, startAngle: atan2(-1, -9) + 2 * .pi, endAngle: atan2(1, 9) + 2 * .pi, clockwise: false)
            heart.addCurve(to: CGPoint(x: 24, y: 41), control1: CGPoint(x: 42, y: 30), control2: CGPoint(x: 24, y: 41))
            heart.closeSubpath()
            return [.shape(heart, .main)]
        case .thumbsUp:
            return thumb(flipped: false)
        case .thumbsDown:
            return thumb(flipped: true)
        case .pointer:
            return [.shape(polygon([(4, 24), (24, 10), (24, 18), (42, 18), (42, 30), (24, 30), (24, 38)]), .main)]
        case .click:
            return [
                .shape(polygon([(19, 17), (39, 26), (30.5, 28.5), (36, 37), (32, 40), (26.5, 31.4), (21, 37)]), .main),
                .stroke(lines([((13, 9), (16, 13)), ((9, 17), (14, 17)), ((20, 5), (20, 10)), ((28, 8), (25.5, 12))]), .ink, width: ink),
            ]
        case .bug:
            let legs = lines([
                ((24, 15), (24, 40)), ((13, 24), (6, 24)), ((42, 24), (35, 24)), ((14, 33), (8, 37)),
                ((34, 33), (40, 37)), ((15, 17), (10, 13)), ((33, 17), (38, 13)),
            ])
            return [.shape(CGPath(ellipseIn: CGRect(x: 13, y: 14, width: 22, height: 26), transform: nil), .main), .stroke(legs, .ink, width: ink), .shape(circle(24, 12, 6), .main)]
        case .pin:
            return [.stroke(polyline([(24, 44), (24, 30)]), .ink, width: ink), .shape(circle(24, 17, 12), .main), .fill(circle(20, 13, 3.5), .shine)]
        case .lightbulb:
            let bulb = CGMutablePath()
            bulb.move(to: CGPoint(x: 17, y: 31))
            bulb.addCurve(to: CGPoint(x: 11, y: 20), control1: CGPoint(x: 13, y: 28), control2: CGPoint(x: 11, y: 24))
            bulb.addArc(center: CGPoint(x: 24, y: 20), radius: 13, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
            bulb.addCurve(to: CGPoint(x: 31, y: 31), control1: CGPoint(x: 37, y: 24), control2: CGPoint(x: 35, y: 28))
            bulb.addLine(to: CGPoint(x: 31, y: 35))
            bulb.addLine(to: CGPoint(x: 17, y: 35))
            bulb.closeSubpath()
            return [.shape(bulb, .main), .stroke(lines([((18, 40), (30, 40)), ((20, 44), (28, 44))]), .ink, width: ink)]
        case .new, .fixed:
            let pill = CGPath(roundedRect: CGRect(x: 3, y: 13, width: 42, height: 22), cornerWidth: 11, cornerHeight: 11, transform: nil)
            return [.shape(pill, .main), .label(sticker.name.localizedUppercase)]
        }
    }

    private static func thumb(flipped: Bool) -> [Part] {
        let hand = CGMutablePath()
        hand.move(to: CGPoint(x: 15, y: 22))
        hand.addLine(to: CGPoint(x: 22, y: 8))
        hand.addCurve(to: CGPoint(x: 26.5, y: 13), control1: CGPoint(x: 25, y: 8), control2: CGPoint(x: 27, y: 10))
        hand.addLine(to: CGPoint(x: 25, y: 20))
        hand.addLine(to: CGPoint(x: 36, y: 20))
        hand.addQuadCurve(to: CGPoint(x: 40, y: 24.6), control: CGPoint(x: 40, y: 20))
        hand.addLine(to: CGPoint(x: 38, y: 36.6))
        hand.addQuadCurve(to: CGPoint(x: 33, y: 41), control: CGPoint(x: 37.5, y: 41))
        hand.addLine(to: CGPoint(x: 15, y: 41))
        hand.closeSubpath()
        let cuff = CGPath(rect: CGRect(x: 8, y: 21, width: 7, height: 20), transform: nil)
        guard flipped else {
            return [.shape(cuff, .paper), .shape(hand, .main)]
        }
        var turn = CGAffineTransform(translationX: 48, y: 48).rotated(by: .pi)
        return [.shape(cuff.copy(using: &turn) ?? cuff, .paper), .shape(hand.copy(using: &turn) ?? hand, .main)]
    }

    private static func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2), transform: nil)
    }

    private static func polygon(_ points: [(CGFloat, CGFloat)]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    private static func polyline(_ points: [(CGFloat, CGFloat)]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        return path
    }

    private static func lines(_ segments: [((CGFloat, CGFloat), (CGFloat, CGFloat))]) -> CGPath {
        let path = CGMutablePath()
        for (from, to) in segments {
            path.move(to: CGPoint(x: from.0, y: from.1))
            path.addLine(to: CGPoint(x: to.0, y: to.1))
        }
        return path
    }
}
