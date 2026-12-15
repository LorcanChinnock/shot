import Foundation

public struct TextLayout {
    public let lines: [CoreTextLine]
    public let lineHeight: CGFloat
    public let ascent: CGFloat
    public let baselines: [CGFloat]
    public let size: CGSize

    public static func minWidth(fontSize: CGFloat) -> CGFloat { fontSize * 2 }

    public static func box(from start: CGPoint, to end: CGPoint, fontSize: CGFloat, threshold: CGFloat) -> CGRect? {
        guard hypot(end.x - start.x, end.y - start.y) >= threshold else {
            return nil
        }
        var rect = Geometry.normalized(from: start, to: end)
        rect.size.width = max(rect.width, minWidth(fontSize: fontSize))
        return rect
    }

    public static func boxSize(text: CGSize, minHeight: CGFloat?) -> CGSize {
        CGSize(width: text.width, height: max(text.height, minHeight ?? 0))
    }

    public static func resizedBox(
        _ frame: CGRect, handle: AnnotationHandle, to point: CGPoint, minWidth: CGFloat, textHeight: (CGFloat) -> CGFloat
    ) -> CGRect {
        var box = frame
        switch handle.dx {
        case -1:
            box.origin.x = min(point.x, frame.maxX - minWidth)
            box.size.width = frame.maxX - box.minX
        case 1:
            box.size.width = max(point.x - frame.minX, minWidth)
        default:
            break
        }
        guard handle.dy != 0 else {
            return box
        }
        let text = textHeight(box.width)
        if handle.dy < 0 {
            box.origin.y = min(point.y, frame.maxY - text)
            box.size.height = frame.maxY - box.minY
        } else {
            box.size.height = max(point.y - frame.minY, text)
        }
        return box
    }

    public static func lineHeight(fontSize: CGFloat) -> CGFloat {
        CoreTextShaper.metrics(of: TextFont(size: fontSize, bold: true)).lineHeight
    }

    public init(string: String, fontSize: CGFloat, color: RGBA, width: CGFloat? = nil, runs: TextRuns? = nil) {
        let font = TextFont(size: fontSize, bold: true)
        let sizes = Self.sizes(of: string, runs: runs, fontSize: fontSize)
        let laid: [LaidLine]
        if let width {
            let wrapWidth = max(width, Self.minWidth(fontSize: fontSize))
            laid = Self.wrapped(string, width: wrapWidth, sizes: sizes, fallback: fontSize, bold: true, color: color)
        } else if string.isEmpty {
            laid = [LaidLine(CoreTextShaper.line(" ", font: font, color: color), fonts: [font])]
        } else {
            laid = Self.paragraphs(of: string).map { paragraph in
                let fonts = Self.fonts(sizes.runs(in: paragraph.range), bold: true)
                guard !fonts.isEmpty else {
                    return Self.emptyLine(at: paragraph.range.lowerBound, sizes: sizes, fallback: fontSize, bold: true, color: color)
                }
                return LaidLine(CoreTextShaper.line(paragraph.text, fonts: fonts, color: color), fonts: fonts.map(\.font))
            }
        }
        lines = laid.map(\.line)
        let metrics = CoreTextShaper.metrics(of: font)
        ascent = metrics.ascent
        lineHeight = metrics.lineHeight
        let stacked = Self.stack(laid)
        baselines = stacked.baselines
        let lineWidth = width.map { max($0, Self.minWidth(fontSize: fontSize)) } ?? (lines.map(\.width).max() ?? 0)
        size = CGSize(width: lineWidth.rounded(.up), height: stacked.height)
    }

    struct LaidLine {
        let line: CoreTextLine
        let fonts: [TextFont]

        init(_ line: CoreTextLine, fonts: [TextFont]) {
            self.line = line
            self.fonts = fonts
        }
    }

    static func stack(_ lines: [LaidLine]) -> (baselines: [CGFloat], height: CGFloat) {
        var top: CGFloat = 0
        var baselines: [CGFloat] = []
        for line in lines {
            let metrics = line.fonts.map(CoreTextShaper.metrics(of:))
            let ascent = metrics.map(\.ascent).max() ?? 0
            let below = metrics.map { $0.descent + $0.leading }.max() ?? 0
            baselines.append(top + ascent)
            top += (ascent + below).rounded(.up)
        }
        return (baselines, top)
    }

    static func sizes(of string: String, runs: TextRuns?, fontSize: CGFloat) -> TextRuns {
        let length = string.utf16.count
        guard let runs, runs.length == length else {
            return TextRuns(length: length, size: fontSize)
        }
        return runs
    }

    static func emptyLine(at offset: Int, sizes: TextRuns, fallback: CGFloat, bold: Bool, color: RGBA) -> LaidLine {
        let font = TextFont(size: sizes.size(at: offset) ?? sizes.caretSize(at: offset) ?? fallback, bold: bold)
        return LaidLine(CoreTextShaper.line("", font: font, color: color), fonts: [font])
    }

    static func fonts(_ runs: [TextRun], bold: Bool) -> [(length: Int, font: TextFont)] {
        runs.map { ($0.length, TextFont(size: $0.size, bold: bold)) }
    }

    static func paragraphs(of string: String) -> [(text: String, range: Range<Int>)] {
        var start = 0
        return string.components(separatedBy: "\n").map { paragraph in
            let length = paragraph.utf16.count
            defer { start += length + 1 }
            return (paragraph, start..<(start + length))
        }
    }

    static func wrapped(_ string: String, width: CGFloat, sizes: TextRuns, fallback: CGFloat, bold: Bool, color: RGBA) -> [LaidLine] {
        var lines: [LaidLine] = []
        for (paragraph, range) in paragraphs(of: string) {
            let fonts = fonts(sizes.runs(in: range), bold: bold)
            guard !fonts.isEmpty else {
                lines.append(emptyLine(at: range.lowerBound, sizes: sizes, fallback: fallback, bold: bold, color: color))
                continue
            }
            let text = CoreTextShaper.paragraph(paragraph, fonts: fonts, color: color)
            var start = 0
            while start < text.length {
                var count = text.lineBreak(from: start, width: width)
                var line = text.line(from: start, count: count)
                if line.width - line.trailingWhitespaceWidth > width {
                    count = max(1, text.clusterBreak(from: start, width: width))
                    line = text.line(from: start, count: count)
                }
                let inLine = sizes.runs(in: (range.lowerBound + start)..<(range.lowerBound + start + max(1, count)))
                lines.append(LaidLine(line, fonts: Self.fonts(inLine, bold: bold).map(\.font)))
                start += max(1, count)
            }
        }
        return lines
    }
}

public struct NoteLayout {
    public let fontSize: CGFloat
    public let padding: CGFloat
    public let cornerRadius: CGFloat
    public let shadowOffset: CGFloat
    public let shadowBlur: CGFloat
    public let fill: RGBA
    public let ink: RGBA
    public let lines: [CoreTextLine]
    public let lineHeight: CGFloat
    public let ascent: CGFloat
    public let baselines: [CGFloat]
    public let textHeight: CGFloat
    public let frame: CGRect
    public let verticalAlignment: VerticalTextAlign
    public let isBubble: Bool

    public static let paperRadiusPerFontSize: CGFloat = 0.35
    public static let bubbleRadiusPerFontSize: CGFloat = 0.6

    public var textRect: CGRect { frame.insetBy(dx: padding, dy: padding) }

    public var alignedTextRect: CGRect {
        let text = textRect
        let spare = max(0, text.height - textHeight)
        return CGRect(x: text.minX, y: text.minY + spare * verticalAlignment.fraction, width: text.width, height: text.height - spare * verticalAlignment.fraction)
    }

    public static func padding(fontSize: CGFloat) -> CGFloat { fontSize * 0.6 }
    public static func minWidth(fontSize: CGFloat) -> CGFloat { fontSize * 3 + padding(fontSize: fontSize) * 2 }
    public static func defaultWidth(fontSize: CGFloat) -> CGFloat { fontSize * 10 }

    public static func placementRect(from start: CGPoint, to end: CGPoint, fontSize: CGFloat) -> CGRect {
        guard abs(end.x - start.x) >= 4 || abs(end.y - start.y) >= 4 else {
            return CGRect(origin: start, size: CGSize(width: defaultWidth(fontSize: fontSize), height: 0))
        }
        let rect = Geometry.normalized(from: start, to: end)
        return CGRect(x: rect.minX, y: rect.minY, width: max(rect.width, minWidth(fontSize: fontSize)), height: rect.height)
    }

    public init(
        string: String, rect: CGRect, fontSize: CGFloat, color: RGBA, textColor: RGBA? = nil, verticalAlignment: VerticalTextAlign = .top,
        runs: TextRuns? = nil, bubble: Bool = false
    ) {
        self.fontSize = fontSize
        self.verticalAlignment = verticalAlignment
        isBubble = bubble
        padding = Self.padding(fontSize: fontSize)
        cornerRadius = fontSize * (bubble ? Self.bubbleRadiusPerFontSize : Self.paperRadiusPerFontSize)
        shadowOffset = fontSize * (bubble ? 0.12 : 0.15)
        shadowBlur = fontSize * (bubble ? 0.4 : 0.5)
        fill = bubble && color.a > 0 ? color : color.noteFill
        ink = textColor ?? fill.contrastingInk

        let width = max(rect.width, Self.minWidth(fontSize: fontSize))
        let wrapWidth = width - padding * 2
        let font = TextFont(size: fontSize, bold: bubble)
        let sizes = TextLayout.sizes(of: string, runs: runs, fontSize: fontSize)
        let laid = TextLayout.wrapped(string, width: wrapWidth, sizes: sizes, fallback: fontSize, bold: bubble, color: ink)
        lines = laid.map(\.line)
        let metrics = CoreTextShaper.metrics(of: font)
        ascent = metrics.ascent
        lineHeight = metrics.lineHeight
        let stacked = TextLayout.stack(laid)
        baselines = stacked.baselines
        textHeight = stacked.height
        frame = CGRect(x: rect.minX, y: rect.minY, width: width, height: max(rect.height, textHeight + padding * 2))
    }
}

extension TextLayout {
    public static let borderlessFieldInset: CGFloat = 2

    public static func borderlessFieldFrame(around textRect: CGRect) -> CGRect {
        textRect.insetBy(dx: -borderlessFieldInset, dy: 0)
    }

    public static func fieldFrame(unwrapping box: CGRect, isEmpty: Bool, alignment: TextAlign, minWidth: CGFloat) -> CGRect {
        let fitted = isEmpty ? 0 : box.width
        let width = max(minWidth, fitted + 20)
        return CGRect(x: box.minX - (width - fitted) * alignment.fraction, y: box.minY, width: width, height: box.height)
    }
}
