import CoreGraphics
import CoreText
import Foundation
import Testing
@testable import ShotCore

struct ScrollScene {
    var content = CGSize(width: 1400, height: 3000)
    var viewport = CGSize(width: 480, height: 320)
    var scale = 2
    var table = false
    var header: CGFloat = 0
    var footer: CGFloat = 0
    var column: CGFloat = 0
    var fab: CGRect?
    var video: CGRect?
    var blank = false
    var topMargin: CGFloat = 0
    var scrollBar = false
    var scrollBarFadedAt = Int.max
    var rows: CGFloat = 0
    var gutter: CGFloat = 0
    var listTop: CGFloat = 0
    var listRows = 0

    static let fabColor = (r: 255, g: 0, b: 255)

    private static let words = ["ticket", "order", "refund", "mug", "shipped", "customer", "support", "balance", "card", "address", "delivery", "invoice", "note", "reply", "assign", "priority", "open", "closed", "pending", "escalated"]

    func frame(at offset: CGPoint, index: Int = 0) -> Bitmap {
        let ctx = context(size: viewport)
        ctx.saveGState()
        ctx.translateBy(x: -offset.x, y: -offset.y)
        drawContent(ctx)
        ctx.restoreGState()
        if header > 0 {
            ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.95, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: viewport.width, height: header))
            ctx.setFillColor(CGColor(gray: 0.6, alpha: 1))
            ctx.fill(CGRect(x: 0, y: header - 1, width: viewport.width, height: 1))
            drawBandText(ctx, along: .horizontal, origin: offset.x, extent: viewport.width, cross: header / 2 + 5, label: "Header")
        }
        if footer > 0 {
            ctx.setFillColor(CGColor(srgbRed: 1, green: 0.96, blue: 0.9, alpha: 1))
            ctx.fill(CGRect(x: 0, y: viewport.height - footer, width: viewport.width, height: footer))
            drawBandText(ctx, along: .horizontal, origin: offset.x, extent: viewport.width, cross: viewport.height - footer / 2 + 5, label: "Footer")
        }
        if column > 0 {
            ctx.setFillColor(CGColor(srgbRed: 0.95, green: 0.95, blue: 0.95, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: column, height: viewport.height))
            ctx.setFillColor(CGColor(gray: 0.6, alpha: 1))
            ctx.fill(CGRect(x: column - 1, y: 0, width: 1, height: viewport.height))
            drawBandText(ctx, along: .vertical, origin: offset.y, extent: viewport.height, cross: 8, label: "Row")
            if header > 0 {
                ctx.setFillColor(CGColor(srgbRed: 0.85, green: 0.85, blue: 0.9, alpha: 1))
                ctx.fill(CGRect(x: 0, y: 0, width: column, height: header))
                draw(ctx, "Sheet", at: CGPoint(x: 8, y: header / 2 + 5), bold: true)
            }
        }
        for line in 0..<listRows {
            draw(ctx, "Item \(line)", at: CGPoint(x: 8, y: listTop + CGFloat(line) * 20 + 14), bold: line == 3)
        }
        if let fab {
            ctx.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 1, alpha: 1))
            ctx.fillEllipse(in: fab)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(CGRect(x: fab.midX - 8, y: fab.midY - 2, width: 16, height: 4))
            ctx.fill(CGRect(x: fab.midX - 2, y: fab.midY - 8, width: 4, height: 16))
        }
        if scrollBar, index > 0, index < scrollBarFadedAt {
            let travel = viewport.height - 70
            let top = min(max(0, offset.y / (content.height - viewport.height)), 1) * travel
            ctx.setFillColor(CGColor(gray: 0.3, alpha: 0.75))
            ctx.addPath(CGPath(roundedRect: CGRect(x: viewport.width - 10, y: top + 4, width: 7, height: 62), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil))
            ctx.fillPath()
        }
        if let video {
            var state = UInt64(index &+ 1) &* 0x9E37_79B9_7F4A_7C15
            let cell: CGFloat = 6
            var y = video.minY
            while y < video.maxY {
                var x = video.minX
                while x < video.maxX {
                    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                    let grey = CGFloat((state >> 40) & 0xFF) / 255
                    ctx.setFillColor(CGColor(gray: grey, alpha: 1))
                    ctx.fill(CGRect(x: x, y: y, width: cell, height: cell))
                    x += cell
                }
                y += cell
            }
        }
        return ctx.makeBitmap()!
    }

    func truth(from origin: CGPoint, size: CGSize) -> Bitmap {
        let ctx = context(size: size)
        ctx.translateBy(x: -origin.x, y: -origin.y)
        drawContent(ctx)
        return ctx.makeBitmap()!
    }

    func headerStrip(from origin: CGFloat, width: CGFloat) -> Bitmap {
        let ctx = context(size: CGSize(width: width, height: header))
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.95, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: header))
        ctx.setFillColor(CGColor(gray: 0.6, alpha: 1))
        ctx.fill(CGRect(x: 0, y: header - 1, width: width, height: 1))
        drawBandText(ctx, along: .horizontal, origin: origin, extent: width, cross: header / 2 + 5, label: "Header")
        return ctx.makeBitmap()!
    }

    private enum Axis { case horizontal, vertical }

    private func drawBandText(_ ctx: CGContext, along axis: Axis, origin: CGFloat, extent: CGFloat, cross: CGFloat, label: String) {
        var i = Int((origin / 100).rounded(.down))
        while CGFloat(i) * 100 < origin + extent {
            let along = CGFloat(i) * 100 - origin + 6
            if along > -60 {
                let text = "\(label) \(i)"
                switch axis {
                case .horizontal: draw(ctx, text, at: CGPoint(x: along, y: cross), bold: true)
                case .vertical: draw(ctx, text, at: CGPoint(x: cross, y: along + 14), bold: false)
                }
            }
            i += 1
        }
    }

    private static let rowTintHueStepDegrees = 37
    private static let rowTintChroma = 0.12
    private static let rowTintLightnessFloor = 0.84

    private static func rowTint(row: Int) -> CGColor {
        let hueSextant = Double((row * rowTintHueStepDegrees) % 360) / 60
        let chroma = rowTintChroma, base = rowTintLightnessFloor
        let secondary = chroma * (1 - abs(hueSextant.truncatingRemainder(dividingBy: 2) - 1))
        let (r, g, b): (Double, Double, Double) = switch Int(hueSextant) {
        case 0: (chroma, secondary, 0)
        case 1: (secondary, chroma, 0)
        case 2: (0, chroma, secondary)
        case 3: (0, secondary, chroma)
        case 4: (secondary, 0, chroma)
        default: (chroma, 0, secondary)
        }
        return CGColor(srgbRed: r + base, green: g + base, blue: b + base, alpha: 1)
    }

    private func drawContent(_ ctx: CGContext) {
        guard !blank else {
            return
        }
        if rows > 0 {
            var n = 0
            var y: CGFloat = 0
            while y < content.height {
                ctx.setFillColor(Self.rowTint(row: n))
                ctx.fill(CGRect(x: 0, y: y, width: content.width, height: rows))
                draw(ctx, "Row \(n) — the quick brown fox jumps over the lazy dog, line \(n).", at: CGPoint(x: 24, y: y + rows / 2 + 5), bold: false)
                y += rows
                n += 1
            }
            return
        }
        if table {
            let rowHeight: CGFloat = 24, columnWidth: CGFloat = 110
            ctx.setFillColor(CGColor(gray: 0.82, alpha: 1))
            var y: CGFloat = 0
            while y < content.height {
                ctx.fill(CGRect(x: 0, y: y, width: content.width, height: 1))
                y += rowHeight
            }
            var x: CGFloat = 0
            while x < content.width {
                ctx.fill(CGRect(x: x, y: 0, width: 1, height: content.height))
                x += columnWidth
            }
            var row = 0
            while CGFloat(row) * rowHeight < content.height {
                var col = 0
                while CGFloat(col) * columnWidth < content.width {
                    let value = (row * 7919 + col * 104_729) % 100_000
                    draw(ctx, String(format: "%d.%02d", value / 100, value % 100), at: CGPoint(x: CGFloat(col) * columnWidth + 10, y: CGFloat(row) * rowHeight + 16), bold: false)
                    col += 1
                }
                row += 1
            }
        } else {
            var y: CGFloat = max(18, topMargin)
            var n = 0
            while y < content.height {
                var x: CGFloat = 12
                while x < content.width - 80 {
                    let word = Self.words[(n * 31 + Int(y)) % Self.words.count]
                    draw(ctx, n % 7 == 0 ? word.capitalized : word, at: CGPoint(x: x, y: y), bold: n % 11 == 0)
                    x += CGFloat(word.count) * 7.5 + 9
                    n += 1
                }
                y += 22
            }
            if gutter > 0 {
                ctx.setFillColor(CGColor(gray: 1, alpha: 1))
                ctx.fill(CGRect(x: 0, y: 0, width: gutter, height: content.height))
            }
        }
    }

    private func draw(_ ctx: CGContext, _ text: String, at position: CGPoint, bold: Bool) {
        let font = CTFontCreateWithName((bold ? "Helvetica-Bold" : "Helvetica") as CFString, 13, nil)
        let attributed = NSAttributedString(string: text, attributes: [kCTFontAttributeName as NSAttributedString.Key: font, kCTForegroundColorAttributeName as NSAttributedString.Key: CGColor(gray: 0.1, alpha: 1)])
        let line = CTLineCreateWithAttributedString(attributed)
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = position
        CTLineDraw(line, ctx)
    }

    private func context(size: CGSize) -> CGContext {
        let width = Int((size.width * CGFloat(scale)).rounded()), height = Int((size.height * CGFloat(scale)).rounded())
        let ctx = CGContext.bitmap(width: width, height: height, format: .sRGB)!
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        ctx.setShouldSubpixelPositionFonts(true)
        ctx.setShouldSubpixelQuantizeFonts(false)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: size.width + 1, height: size.height + 1))
        return ctx
    }
}

func stitch(_ scene: ScrollScene, offsets: [CGPoint], stitcher: ScrollStitcher? = nil) -> (stitcher: ScrollStitcher, image: Bitmap?, statuses: [ScrollCaptureStatus]) {
    let stitcher = stitcher ?? ScrollStitcher(width: Int(scene.viewport.width) * scene.scale, height: Int(scene.viewport.height) * scene.scale, scale: scene.scale, byteOrder: .rgba)
    var statuses: [ScrollCaptureStatus] = []
    for (index, offset) in offsets.enumerated() {
        let bitmap = scene.frame(at: offset, index: index)
        bitmap.pixels.withUnsafeBytes { bytes in
            let frame = ScrollFrame(width: bitmap.width, height: bitmap.height, bytesPerRow: bitmap.bytesPerRow, pixels: bytes)
            statuses.append(stitcher.process(frame).status)
        }
    }
    return (stitcher, stitcher.image().flatMap { Bitmap($0) }, statuses)
}

func path(from start: CGPoint = .zero, steps: [CGPoint]) -> [CGPoint] {
    var offsets = [start]
    for step in steps {
        offsets.append(CGPoint(x: offsets.last!.x + step.x, y: offsets.last!.y + step.y))
    }
    return offsets
}

func down(_ amounts: [CGFloat]) -> [CGPoint] { amounts.map { CGPoint(x: 0, y: $0) } }
func right(_ amounts: [CGFloat]) -> [CGPoint] { amounts.map { CGPoint(x: $0, y: 0) } }

func difference(_ image: Bitmap, _ truth: Bitmap, excluding: [CGRect] = []) -> (mean: Double, worstBand: Double, worstBandAt: Int, unseen: Double, unseenBox: CGRect) {
    precondition(image.width == truth.width && image.height == truth.height, "\(image.width)×\(image.height) vs \(truth.width)×\(truth.height)")
    var total = 0.0, count = 0.0, unseen = 0.0, considered = 0.0
    var box = CGRect.null
    var worst = 0.0, worstAt = 0
    let band = 32
    var y = 0
    while y < image.height {
        var bandSum = 0.0, bandCount = 0.0
        for row in y..<min(y + band, image.height) {
            for x in 0..<image.width {
                if excluding.contains(where: { $0.contains(CGPoint(x: x, y: row)) }) {
                    continue
                }
                considered += 1
                let a = image[x, row], b = truth[x, row]
                if a.a == 0 {
                    unseen += 1
                    box = box.union(CGRect(x: x, y: row, width: 1, height: 1))
                    continue
                }
                bandSum += (abs(Double(a.r) - Double(b.r)) + abs(Double(a.g) - Double(b.g)) + abs(Double(a.b) - Double(b.b))) / 3
                bandCount += 1
            }
        }
        if bandCount > 0, bandSum / bandCount > worst {
            worst = bandSum / bandCount
            worstAt = y
        }
        total += bandSum
        count += bandCount
        y += band
    }
    return (count > 0 ? total / count : 0, worst, worstAt, considered > 0 ? unseen / considered : 0, box)
}

func expectedUnseen(_ scene: ScrollScene, offsets: [CGPoint], stitcher: ScrollStitcher) -> Double {
    let seen = stitcher.canvas.seen!
    let scale = scene.scale
    let width = Int(scene.viewport.width) * scale, height = Int(scene.viewport.height) * scale
    let header = Int(scene.header) * scale, footer = Int(scene.footer) * scale, column = Int(scene.column) * scale
    var covered = [Bool](repeating: false, count: seen.width * seen.height)
    func cover(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
        for y in max(0, y0)..<min(seen.height, y1) {
            for x in max(0, x0)..<min(seen.width, x1) {
                covered[y * seen.width + x] = true
            }
        }
    }
    let origins = offsets.map { (x: Int((($0.x - offsets[0].x) * CGFloat(scale)).rounded()) - seen.x0, y: Int((($0.y - offsets[0].y) * CGFloat(scale)).rounded()) - seen.y0) }
    let minX = origins.map(\.x).min()!, minY = origins.map(\.y).min()!, maxY = origins.map(\.y).max()!
    for origin in origins {
        cover(origin.x + column, origin.y + header, origin.x + width, origin.y + height - footer)
        cover(origin.x, minY, origin.x + width, minY + header)
        cover(origin.x, maxY + height - footer, origin.x + width, maxY + height)
        cover(minX, origin.y, minX + column, origin.y + height)
    }
    return 1 - Double(covered.filter { $0 }.count) / Double(covered.count)
}

func expectedTruth(_ scene: ScrollScene, start: CGPoint, stitcher: ScrollStitcher) -> Bitmap {
    let seen = stitcher.canvas.seen!
    let scale = CGFloat(scene.scale)
    return scene.truth(from: CGPoint(x: start.x + CGFloat(seen.x0) / scale, y: start.y + CGFloat(seen.y0) / scale), size: CGSize(width: CGFloat(seen.width) / scale, height: CGFloat(seen.height) / scale))
}

func fabPixels(in image: Bitmap) -> Int {
    var n = 0
    for y in 0..<image.height {
        for x in 0..<image.width {
            let p = image[x, y]
            if p.r > 200, p.g < 60, p.b > 200 {
                n += 1
            }
        }
    }
    return n
}

@Test func phaseCorrelationFindsTheMoveAndItsWrapAround() {
    let scene = ScrollScene(viewport: CGSize(width: 128, height: 96), scale: 1)
    func grey(_ bitmap: Bitmap) -> [Float] {
        (0..<bitmap.height).flatMap { y in (0..<bitmap.width).map { x in let p = bitmap[x, y]; return (Float(p.r) + Float(p.g) + Float(p.b)) / 3 } }
    }
    let correlator = PhaseCorrelator(width: 128, height: 96)
    let peaks = correlator.peaks(from: grey(scene.frame(at: CGPoint(x: 100, y: 200))), to: grey(scene.frame(at: CGPoint(x: 107, y: 229))), count: 3)
    #expect(peaks.contains { $0.dx == 7 && $0.dy == 29 })
    #expect(peaks.first.map { ($0.dx, $0.dy) == (7, 29) || ($0.dx, $0.dy) == (7 - 128, 29 - 128) || ($0.dx, $0.dy) == (7, 29 - 128) || ($0.dx, $0.dy) == (7 - 128, 29) } == true)
}

@Test func aLongPageScrolledAtASteadyThenAVariablePaceIsOneImage() throws {
    let scene = ScrollScene()
    let offsets = path(steps: down([20, 20, 20, 20, 20, 20, 37, 5, 90, 12, 61, 3.5, 44.25, 70, 18]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let total = offsets.last!.y
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + total) * 2) <= 2)
    #expect(result.width == Int(scene.viewport.width) * 2)
    let truth = expectedTruth(scene, start: .zero, stitcher: stitcher)
    let d = difference(result, truth)
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
}

@Test func aWideTableScrolledSidewaysIsOneImage() throws {
    let scene = ScrollScene(table: true)
    let offsets = path(steps: right([30, 30, 55, 12, 80, 33.3, 47, 60, 25]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.width) - (scene.viewport.width + offsets.last!.x) * 2) <= 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher))
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func aSpreadsheetKeepsItsHeaderRowOnceAtTheTopAndItsFirstColumnOnceAtTheLeft() throws {
    let scene = ScrollScene(table: true, header: 28, column: 90)
    let offsets = path(steps: down([24, 36, 48, 30, 20]) + right([40, 55, 60, 35]) + [CGPoint(x: 30, y: 40), CGPoint(x: 45, y: 25), CGPoint(x: 20, y: 50)])
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let last = offsets.last!
    #expect(abs(CGFloat(result.width) - (scene.viewport.width + last.x) * 2) <= 2)
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + last.y) * 2) <= 2)
    let headerBand = CGRect(x: 0, y: 0, width: CGFloat(result.width), height: scene.header * 2)
    let columnBand = CGRect(x: 0, y: 0, width: scene.column * 2, height: CGFloat(result.height))
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [headerBand, columnBand])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    let unseen = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher)).unseen
    let expected = expectedUnseen(scene, offsets: offsets, stitcher: stitcher)
    #expect(abs(unseen - expected) < 0.01, "unseen \(unseen) expected \(expected)")
    let strip = scene.headerStrip(from: 0, width: CGFloat(result.width) / 2)
    var stripDiff = 0.0
    for y in 0..<strip.height {
        for x in 0..<(strip.width - Int(scene.column) * 2) {
            let a = result[x + Int(scene.column) * 2, y], b = strip[x + Int(scene.column) * 2, y]
            stripDiff += (abs(Double(a.r) - Double(b.r)) + abs(Double(a.g) - Double(b.g)) + abs(Double(a.b) - Double(b.b))) / 3
        }
    }
    #expect(stripDiff / Double(strip.width * strip.height) < 8)
}

@Test func aFlickThatDecaysAndADroppedFrameStillLineUp() throws {
    let scene = ScrollScene()
    let offsets = path(steps: down([180, 150, 110, 70, 40, 20, 8, 3, 1, 0.5, 0.25, 200, 160]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + offsets.last!.y) * 2) <= 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher))
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func scrollingBackOverCapturedContentLeavesTheImageAlone() throws {
    let scene = ScrollScene()
    let there = path(steps: down([40, 40, 40, 40, 40, 40]))
    let (stitcher, first, _) = stitch(scene, offsets: there)
    let before = try #require(first)
    let back = path(from: there.last!, steps: down([-30, -50, -70, -20, 45, 60, 65]))
    let (_, second, statuses) = stitch(scene, offsets: Array(back.dropFirst()), stitcher: stitcher)
    let after = try #require(second)
    #expect(statuses.allSatisfy { $0 == .live }, "\(statuses)")
    #expect(after.width == before.width && after.height == before.height)
    let d = difference(after, before)
    #expect(d.mean < 2, "mean \(d.mean)")
    #expect(d.worstBand < 8, "worst band \(d.worstBand) at \(d.worstBandAt)")
}

@Test func startingInTheMiddleAndScrollingUpExtendsTheImageUpwards() throws {
    let scene = ScrollScene()
    let start = CGPoint(x: 0, y: 1000)
    let offsets = path(from: start, steps: down([-30, -45, -60, -25, -40.5]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + 200.5) * 2) <= 2)
    let d = difference(result, expectedTruth(scene, start: start, stitcher: stitcher))
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func aJumpTooBigToFollowWarnsAndScrollingBackRecovers() throws {
    let scene = ScrollScene()
    let offsets = path(steps: down([30, 30, 300, -150, 40]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses == [.ready, .live, .live, .tooFar, .live, .live], "\(statuses)")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + 60 + 150 + 40) * 2) <= 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher))
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func aVideoThatFillsTheAreaWarnsThatSomethingKeepsChanging() {
    let scene = ScrollScene(video: CGRect(x: 10, y: 10, width: 460, height: 300))
    let (_, _, statuses) = stitch(scene, offsets: path(steps: down([0, 0, 0, 20, 20])))
    #expect(statuses.last == .changing, "\(statuses)")
}

@Test func aSmallVideoInTheAreaDoesNotStopTheCapture() throws {
    let scene = ScrollScene(video: CGRect(x: 300, y: 100, width: 120, height: 80))
    let offsets = path(steps: down([25, 30, 35, 20, 40]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let videoAtEnd = CGRect(x: 600, y: CGFloat(result.height) - 640 + 200, width: 240, height: 160)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [videoAtEnd])
    #expect(d.mean < 8, "mean \(d.mean)")
}

@Test func aBlankAreaSaysThereIsNotEnoughToLineUp() {
    let scene = ScrollScene(blank: true)
    let (stitcher, _, statuses) = stitch(scene, offsets: path(steps: down([20, 20])))
    #expect(statuses.last == .notEnough, "\(statuses)")
    #expect(stitcher.size == CGSize(width: 960, height: 640))
}

@Test func aStickyHeaderFooterAndFloatingButtonAppearOnce() throws {
    let fab = CGRect(x: 420, y: 250, width: 44, height: 44)
    let scene = ScrollScene(header: 36, footer: 30, fab: fab)
    let offsets = path(steps: down([20, 30, 45, 25, 60, 35, 50, 40, 15, 70]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let height = CGFloat(result.height)
    let headerBand = CGRect(x: 0, y: 0, width: CGFloat(result.width), height: scene.header * 2)
    let footerBand = CGRect(x: 0, y: height - scene.footer * 2, width: CGFloat(result.width), height: scene.footer * 2)
    let fabAtEnd = CGRect(x: fab.minX * 2, y: height - (scene.viewport.height - fab.minY) * 2, width: fab.width * 2, height: fab.height * 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [headerBand, footerBand, fabAtEnd])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
    let disc = Double.pi * Double(fab.width * fab.height) / 4 * 4
    let magenta = Double(fabPixels(in: result))
    #expect(magenta > disc * 0.5 && magenta < disc * 1.3, "\(magenta) of \(disc)")
}

@Test func tinyFractionalScrollsNeverSmearAStickyHeader() throws {
    let scene = ScrollScene(header: 36)
    let offsets = path(steps: down(Array(repeating: 0.5, count: 12) + Array(repeating: 1.25, count: 10) + [4, 4, 6]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let headerBand = CGRect(x: 0, y: 0, width: CGFloat(result.width), height: scene.header * 2 + 4)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [headerBand])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func theSizeLimitStopsGrowthAndKeepsWhatWasCaptured() throws {
    let limits = ScrollCaptureLimits(maxSide: 1200, maxPixels: 2_000_000)
    let scene = ScrollScene(viewport: CGSize(width: 240, height: 160), scale: 2)
    let stitcher = ScrollStitcher(width: 480, height: 320, scale: 2, byteOrder: .rgba, limits: limits)
    let (_, image, statuses) = stitch(scene, offsets: path(steps: down(Array(repeating: 60, count: 10))), stitcher: stitcher)
    let result = try #require(image)
    #expect(statuses.last == .sizeLimit, "\(statuses)")
    #expect(result.height <= 1200)
    #expect(result.height > 1000)
    #expect(stitcher.size.height <= 1200)
}

@Test func theCanvasTrimsOnlyWhatItAdds() {
    let both = ScrollCanvas.clamp(old: (0, 800), wanted: (-400, 1200), to: 1000)
    #expect(both.1 - both.0 == 1000 && both.0 <= 0 && both.1 >= 800 && both.0 % 8 == 0 && both.1 % 8 == 0, "\(both)")
    #expect(ScrollCanvas.clamp(old: (0, 800), wanted: (0, 1600), to: 1000) == (0, 1000))
    #expect(ScrollCanvas.clamp(old: (0, 800), wanted: (-800, 800), to: 1000) == (-200, 800))
    #expect(ScrollCanvas.clamp(old: (0, 800), wanted: (0, 800), to: 400) == (0, 800))
}

@Test func everyStatusHasAHeadingAndWarningsHaveACard() {
    for status in [ScrollCaptureStatus.ready, .live, .tooFar, .changing, .notEnough, .sizeLimit] {
        #expect(!status.heading.isEmpty)
        #expect(!status.detail.isEmpty)
        #expect((status.warning != nil) == status.isWarning)
    }
    #expect(ScrollCaptureStatus.live.heading == "Keep scrolling")
    #expect(ScrollCaptureStatus.ready.heading == "Start scrolling")
    #expect(ScrollCaptureStatus.tooFar.warning?.title == "Scrolled too far")
    #expect(ScrollCaptureStatus.tooFar.warning?.advice == "Scroll back a little and carry on.")
    #expect(ScrollCaptureStatus.changing.warning?.title == "Can't line up")
    #expect(ScrollCaptureStatus.notEnough.warning?.title == "Nothing to line up")
    #expect(ScrollCaptureStatus.sizeLimit.detail == "The image is as big as Shot can stitch. Press Return to save it.")
    #expect([ScrollCaptureStatus.tooFar, .changing, .notEnough].allSatisfy { $0.isWarning })
    #expect(![ScrollCaptureStatus.ready, .live, .sizeLimit].contains { $0.isWarning })
}

@Test func thePanelCountsFramesKeptAndSaysWhetherAStickyHeaderWasFound() {
    let offsets = path(steps: down([20, 30, 45, 25, 60, 35, 50, 40, 15, 70]))
    let (plain, _, _) = stitch(ScrollScene(), offsets: offsets)
    #expect(!plain.hasStickyHeader)
    #expect(plain.framesKept >= 2 && plain.framesKept <= offsets.count, "\(plain.framesKept)")
    let (headed, _, _) = stitch(ScrollScene(header: 36), offsets: offsets)
    #expect(headed.hasStickyHeader)
    let painted = ScrollStitcher(width: 960, height: 640, scale: 2, byteOrder: .rgba)
    painted.composes = false
    let (canvasOnly, _, _) = stitch(ScrollScene(), offsets: offsets, stitcher: painted)
    #expect(canvasOnly.framesKept == offsets.count)
}

@Test func thePanelGoesBesideTheAreaAndNeverOverIt() {
    let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
    let size = CGSize(width: 260, height: 300)
    #expect(ScrollCapturePanelPlacement.origin(for: size, region: CGRect(x: 100, y: 200, width: 600, height: 400), visible: visible) == CGPoint(x: 714, y: 300))
    #expect(ScrollCapturePanelPlacement.origin(for: size, region: CGRect(x: 600, y: 200, width: 800, height: 400), visible: visible) == CGPoint(x: 326, y: 300))
    #expect(ScrollCapturePanelPlacement.origin(for: size, region: CGRect(x: 50, y: 400, width: 1340, height: 400), visible: visible) == CGPoint(x: 50, y: 86))
    #expect(ScrollCapturePanelPlacement.origin(for: size, region: CGRect(x: 50, y: 0, width: 1340, height: 400), visible: visible) == CGPoint(x: 50, y: 414))
    let inside = ScrollCapturePanelPlacement.origin(for: size, region: visible, visible: visible)
    #expect(inside == CGPoint(x: 1166, y: 14))
    let clamped = ScrollCapturePanelPlacement.origin(for: size, region: CGRect(x: 100, y: 700, width: 300, height: 300), visible: visible)
    #expect(clamped == CGPoint(x: 414, y: 567))
}

@Test func stickyPartsArePaintedAsStickyAndTheRestAsContent() throws {
    let scene = ScrollScene(header: 36, footer: 30)
    let (stitcher, _, _) = stitch(scene, offsets: path(steps: down([20, 30, 45, 25, 60])))
    let owners = try #require(stitcher.canvas.ownerImage().flatMap { Bitmap($0) })
    #expect(owners[480, 20].r > 200 && owners[480, 20].g < 100, "header")
    #expect(owners[480, owners.height - 20].r > 200 && owners[480, owners.height - 20].g > 150, "footer")
    #expect(owners[480, owners.height / 2] == (255, 255, 255, 255), "content")
}

@Test func aBlankMarginUnderAStickyBarIsKeptAfterTheBarsEdgeSettles() throws {
    let scene = ScrollScene(header: 36, topMargin: 100)
    let offsets = path(steps: down(Array(repeating: 12, count: 14) + [30, 30]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let headerBand = CGRect(x: 0, y: 0, width: CGFloat(result.width), height: scene.header * 2 + 4)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [headerBand])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func aWideFloatingButtonNearTheBottomIsNotTakenForABarAcrossTheArea() throws {
    let fab = CGRect(x: 290, y: 276, width: 170, height: 30)
    let scene = ScrollScene(viewport: CGSize(width: 480, height: 320), fab: fab)
    let offsets = path(steps: down(Array(repeating: 0, count: 8) + [50, 100] + Array(repeating: 0, count: 6)))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live || $0 == .ready }, "\(statuses)")
    let height = CGFloat(result.height)
    let fabAtEnd = CGRect(x: fab.minX * 2, y: height - (scene.viewport.height - fab.minY) * 2, width: fab.width * 2, height: fab.height * 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [fabAtEnd])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func thePanelsPreviewShowsAFloatingButtonOnceAsTheImageDoes() throws {
    let fab = CGRect(x: 290, y: 276, width: 170, height: 30)
    let scene = ScrollScene(viewport: CGSize(width: 480, height: 320), fab: fab)
    let offsets = path(steps: down(Array(repeating: 0, count: 8) + [50, 100] + Array(repeating: 0, count: 6)))
    let (stitcher, _, _) = stitch(scene, offsets: offsets)
    let preview = try #require(stitcher.preview().flatMap { Bitmap($0) })
    let ellipse = Double.pi * Double(fab.width * fab.height) / 4 * 4
    #expect(stitcher.canvas.outOfDatePreviewCells() == 0)
    let cells = Double(fabPixels(in: preview))
    #expect(cells > ellipse / 64 * 0.4 && cells < ellipse / 64 * 1.2, "\(cells) cells of \(ellipse / 64)")
}

@Test func theSmallMovesAtTheEndOfAWheelNotchLineUpBesideAStrongPinnedPeak() throws {
    let scene = ScrollScene(header: 36, footer: 30)
    let notch: [CGFloat] = [60, 46, 35, 25, 17, 10, 5.2, 1.9, 0, 0]
    let offsets = path(steps: down(notch + notch + notch))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let total = offsets.last!.y
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + total) * 2) <= 2, "\(result.height) vs \((scene.viewport.height + total) * 2)")
    let headerBand = CGRect(x: 0, y: 0, width: CGFloat(result.width), height: scene.header * 2)
    let footerBand = CGRect(x: 0, y: CGFloat(result.height) - scene.footer * 2, width: CGFloat(result.width), height: scene.footer * 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [headerBand, footerBand])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
}

@Test func rowsThatLookAlikeAreNotMistakenForTheOnesNextToThemWhenAFrameMovesAboutARow() throws {
    let scene = ScrollScene(content: CGSize(width: 640, height: 4000), viewport: CGSize(width: 640, height: 440), rows: 60.8)
    let offsets = path(steps: down([70, 65, 65, 65, 66, 64, 65, 65, 70, 62, 65, 65, 65, 65, 68, 64, 65]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + offsets.last!.y) * 2) <= 2, "\(result.height) vs \((scene.viewport.height + offsets.last!.y) * 2)")
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher))
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
}

@Test func aPinnedListInsideAMarginLeavesNothingBehindWhenEachStepIsWholeLinesTall() throws {
    let scene = ScrollScene(viewport: CGSize(width: 480, height: 600), gutter: 100, listTop: 10, listRows: 28)
    let offsets = path(steps: down(Array(repeating: 160, count: 8)))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let list = CGRect(x: 0, y: 0, width: scene.gutter * 2, height: (scene.listTop + 20 * CGFloat(scene.listRows)) * 2 + 8)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [list])
    #expect(d.mean < 3, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func aBarWithMoreBlankPaddingUnderItsTextThanAGapIsStillOneBand() throws {
    let scene = ScrollScene(content: CGSize(width: 480, height: 3000), header: 70, rows: 61)
    let offsets = path(steps: down(Array(repeating: 12, count: 20) + [30, 30]))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let headerBand = CGRect(x: 0, y: 0, width: CGFloat(result.width), height: scene.header * 2)
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher), excluding: [headerBand])
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.worstBand < 20, "worst band \(d.worstBand) at \(d.worstBandAt)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
    let rule = Int(scene.header) * 2 - 2
    #expect(result[600, rule].r < 180, "the bar's rule is missing at row \(rule)")
}

@Test func reversingDirectionNeverWarnsOnTheWay() throws {
    let scene = ScrollScene(header: 36, footer: 30)
    let offsets = path(steps: down([14, 14, 14, 14, 14, -7.8, -7.8, -7.8, -11, -11, 23.3, 23.3, 23.3, 11, 7.8, -23.3, -23.3, 14, 14, 14]))
    let (_, _, statuses) = stitch(scene, offsets: offsets)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
}

@Test func aScrollBarOverTheEdgeLeavesNoFragmentsInTheImage() throws {
    let scene = ScrollScene(content: CGSize(width: 480, height: 3000), scrollBar: true)
    let offsets = path(steps: down(Array(repeating: 9, count: 60)))
    let (stitcher, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let truth = expectedTruth(scene, start: .zero, stitcher: stitcher)
    var differing = 0, total = 0
    var badRows = Set<Int>()
    for y in 0..<min(result.height, truth.height) {
        for x in (result.width - 22)..<(result.width - 4) {
            total += 1
            let i = (y * result.width + x) * 4
            if abs(Int(result.pixels[i]) - Int(truth.pixels[i])) > 40 { differing += 1; badRows.insert(y / 40 * 40) }
        }
    }
    #expect(Double(differing) / Double(total) < 0.01, "\(differing) of \(total) pixels in the bar's strip differ from the page, in rows \(badRows.sorted()) of \(result.height)")
}

@Test func aScrollBarThatFadesOnceTheScrollingStopsLeavesNothingAtTheEndOfThePage() throws {
    let moving = 48
    var scene = ScrollScene(content: CGSize(width: 480, height: 800), scrollBar: true)
    scene.scrollBarFadedAt = moving + 3
    let offsets = path(steps: down(Array(repeating: 9, count: moving - 2) + [66])) + Array(repeating: CGPoint(x: 0, y: 480), count: 8)
    let (stitcher, image, _) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    let truth = expectedTruth(scene, start: .zero, stitcher: stitcher)
    var differing = 0, total = 0
    var badRows = Set<Int>()
    for y in 0..<min(result.height, truth.height) {
        for x in (result.width - 22)..<(result.width - 4) {
            total += 1
            let i = (y * result.width + x) * 4
            if abs(Int(result.pixels[i]) - Int(truth.pixels[i])) > 40 { differing += 1; badRows.insert(y / 40 * 40) }
        }
    }
    #expect(differing == 0, "\(differing) of \(total) pixels in the bar's strip differ from the page, in rows \(badRows.sorted()) of \(result.height)")
}

@Test func aBounceAtTheEndOfThePageIsNotPartOfTheImage() throws {
    let scene = ScrollScene(content: CGSize(width: 1400, height: 1000))
    let end = scene.content.height - scene.viewport.height
    let offsets = path(steps: down([60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, end - 660, 8, 9, 7, 4, 2, -3, -8, -10, -9, 0, 0, 0]))
    let (_, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - scene.content.height * 2) <= 2, "\(result.height) pixels tall, not \(scene.content.height * 2)")
}

@Test func aBounceAtTheTopOfThePageIsNotPartOfTheImage() throws {
    let scene = ScrollScene(content: CGSize(width: 1400, height: 1000))
    let offsets = path(from: CGPoint(x: 0, y: 300), steps: down([-60, -60, -60, -60, -60, -9, -8, -7, -4, -2, 3, 8, 10, 9, 0, 0, 0]))
    let (_, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + 300) * 2) <= 2, "\(result.height) pixels tall, not \((scene.viewport.height + 300) * 2)")
}

@Test func scrollingOnPastABounceKeepsWhatWasPulledIn() throws {
    let scene = ScrollScene(content: CGSize(width: 1400, height: 1000))
    let end = scene.content.height - scene.viewport.height
    let offsets = path(steps: down([60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, end - 660, 8, 9, 7, 4, 2, -3, -3, -3, -3, 0, 0, 0, 9, 10, 10]))
    let (_, image, _) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(abs(CGFloat(result.height) - (scene.content.height + 47) * 2) <= 2, "\(result.height) pixels tall, not \((scene.content.height + 47) * 2)")
}

@Test func aBigJumpPastAPinnedHeaderAndFooterStillLinesUp() throws {
    let scene = ScrollScene(header: 36, footer: 30)
    let offsets = path(steps: down([200, 40, 40]))
    let (_, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + 280) * 2) <= 2)
}

@Test func aDiagonalMoveAcrossAPinnedColumnAndHeaderLinesUpFromTheFirstFrame() throws {
    let scene = ScrollScene(table: true, header: 28, column: 90)
    let offsets = path(steps: Array(repeating: CGPoint(x: 9, y: 11), count: 14))
    let (_, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let last = offsets.last!
    #expect(abs(CGFloat(result.width) - (scene.viewport.width + last.x) * 2) <= 2, "\(result.width) wide")
    #expect(abs(CGFloat(result.height) - (scene.viewport.height + last.y) * 2) <= 2, "\(result.height) tall")
}

@Test func keepingFewerFramesThanThePageNeedsNeverLeavesAGap() throws {
    let scene = ScrollScene()
    let stitcher = ScrollStitcher(width: Int(scene.viewport.width) * scene.scale, height: Int(scene.viewport.height) * scene.scale, scale: scene.scale, byteOrder: .rgba)
    stitcher.keyBudget = 4 * stitcher.frameBytes
    let offsets = path(steps: Array(repeating: CGPoint(x: 0, y: 14), count: 80))
    let (_, image, statuses) = stitch(scene, offsets: offsets, stitcher: stitcher)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    let d = difference(result, expectedTruth(scene, start: .zero, stitcher: stitcher))
    #expect(d.mean < 6, "mean \(d.mean)")
    #expect(d.unseen == 0, "unseen \(d.unseen) in \(d.unseenBox)")
}

@Test func aBounceFollowedByMoreScrollingStillHasTheFrameItRestedOn() throws {
    let scene = ScrollScene(content: CGSize(width: 1400, height: 1000))
    let end = scene.content.height - scene.viewport.height
    let offsets = path(steps: down([60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, end - 660, 8, 9, 7, 4, 2, -3, -8, -10, -9, 0, 0, 0, -30, -30, -30]))
    let (_, image, statuses) = stitch(scene, offsets: offsets)
    let result = try #require(image)
    #expect(statuses.dropFirst().allSatisfy { $0 == .live }, "\(statuses)")
    #expect(abs(CGFloat(result.height) - scene.content.height * 2) <= 2, "\(result.height) pixels tall, not \(scene.content.height * 2)")
    var transparent = 0
    for y in 0..<result.height where y >= result.height - 80 {
        for x in stride(from: 0, to: result.width, by: 7) where result.pixels[(y * result.width + x) * 4 + 3] == 0 {
            transparent += 1
        }
    }
    #expect(transparent == 0, "\(transparent) transparent pixels in the last rows")
}
