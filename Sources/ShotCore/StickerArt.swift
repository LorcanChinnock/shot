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
        case let .mine(id): library?.picture(for: id) != nil
        }
    }

    public static var library: StickerLibrary? {
        get { activeLibrary.withLock { $0 } }
        set { activeLibrary.withLock { $0 = newValue } }
    }

    static func animation(of sticker: Sticker) -> AnimatedPicture? {
        guard case let .mine(id) = sticker.source else {
            return nil
        }
        return library?.animation(for: id)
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
            drawShot(shot, label: sticker.label, fill: sticker.tint ?? accent, in: square, ctx: ctx)
            return true
        case let .mine(id):
            switch library?.picture(for: id) {
            case let .bitmap(image): drawPicture(image, in: square, ctx: ctx)
            case let .vector(data): return VectorSticker.draw(data, in: square, ctx: ctx)
            case nil: return false
            }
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
            if CTFontCopyPostScriptName(unsafeDowncast(object, to: CTFont.self)) as String == "LastResort" {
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

    private static func drawShot(_ sticker: ShotSticker, label: String?, fill: RGBA, in square: CGRect, ctx: CGContext) {
        let unit = square.width / grid
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: square.minX, y: square.minY)
        ctx.scaleBy(x: unit, y: unit)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        let palette = StickerPalette(fill: fill)
        for part in ShotStickerArt.parts(of: sticker) {
            switch part {
            case let .shape(data, paint):
                guard let path = try? SVGPath.path(data) else {
                    continue
                }
                ctx.setFillColor(palette.color(paint).cgColor)
                ctx.fill(path)
                ctx.setStrokeColor(ink.cgColor)
                ctx.setLineWidth(outlineWidth)
                ctx.stroke(path)
            case let .fill(data, paint):
                guard let path = try? SVGPath.path(data) else {
                    continue
                }
                ctx.setFillColor(palette.color(paint).cgColor)
                ctx.fill(path)
            case let .stroke(data, paint, width):
                guard let path = try? SVGPath.path(data) else {
                    continue
                }
                ctx.setStrokeColor(palette.color(paint).cgColor)
                ctx.setLineWidth(width)
                ctx.stroke(path)
            case .label:
                drawLabel(label ?? sticker.defaultLabel, on: sticker, color: palette.mark, unit: unit, ctx: ctx)
            }
        }
    }

    private static let labelWanted: CGFloat = 13

    private static func fittedLabelSize(_ text: String, room: CGFloat, unit: CGFloat) -> CGFloat? {
        let wanted = labelWanted * unit
        guard let first = TextLayout(string: text, fontSize: wanted, color: ink).lines.first, first.width > 0 else {
            return nil
        }
        return min(wanted, wanted * room * unit / first.width)
    }

    public static func label(of sticker: Sticker, showing typed: String? = nil, in rect: CGRect) -> StickerLabel? {
        guard case let .shot(shot) = sticker.source, shot.hasLabel, let shown = typed.flatMap({ $0.isEmpty ? nil : $0 }) ?? sticker.label else {
            return nil
        }
        let side = min(rect.width, rect.height)
        let unit = side / grid
        let room = ShotStickerArt.labelRoom(of: shot)
        guard side > 0, let size = fittedLabelSize(shown, room: room, unit: unit) else {
            return nil
        }
        let layout = TextLayout(string: shown, fontSize: size, color: ink)
        guard let line = layout.lines.first else {
            return nil
        }
        let spot = ShotStickerArt.labelCenter(of: shot)
        let center = CGPoint(x: rect.midX - side / 2 + spot.x * unit, y: rect.midY - side / 2 + spot.y * unit)
        let box = CGRect(x: center.x - room * unit / 2, y: center.y - (line.ascent + line.descent) / 2, width: room * unit, height: layout.size.height)
        let palette = StickerPalette(fill: sticker.tint ?? accent)
        return StickerLabel(text: shown, fontSize: size, box: box, fill: palette.color(.main), ink: palette.mark)
    }

    private static func drawLabel(_ text: String, on sticker: ShotSticker, color: RGBA, unit: CGFloat, ctx: CGContext) {
        guard let fitted = fittedLabelSize(text, room: ShotStickerArt.labelRoom(of: sticker), unit: unit) else {
            return
        }
        let layout = TextLayout(string: text, fontSize: fitted, color: color)
        guard let line = layout.lines.first else {
            return
        }
        ctx.saveGState()
        ctx.scaleBy(x: 1 / unit, y: 1 / unit)
        let spot = ShotStickerArt.labelCenter(of: sticker)
        let center = CGPoint(x: spot.x * unit, y: spot.y * unit)
        ctx.draw(line, at: CGPoint(x: center.x - line.width / 2, y: center.y + (line.ascent - line.descent) / 2), outlined: false)
        ctx.restoreGState()
    }
}

public struct StickerLabel: Equatable, Sendable {
    public let text: String
    public let fontSize: CGFloat
    public let box: CGRect
    public let fill: RGBA
    public let ink: RGBA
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
