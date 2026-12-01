import CoreGraphics
import Foundation

public enum StyleBarContent: Equatable, Sendable {
    case colorAndWidth
    case redaction
    case spotlight

    public static func content(showsStyle: Bool, tool: EditorTool, showsRedaction: Bool, showsSpotlight: Bool) -> StyleBarContent? {
        if tool == .crop {
            return nil
        }
        if showsStyle {
            return .colorAndWidth
        }
        if showsRedaction {
            return .redaction
        }
        if showsSpotlight {
            return .spotlight
        }
        return nil
    }
}

public enum StyleBarSwatches {
    public static let colors: [RGBA] = RGBA.presets

    public static func contains(_ color: RGBA) -> Bool { colors.contains(color) }
}

public enum StyleBarPlacement {
    public static let gap: CGFloat = 10
    public static let inset: CGFloat = 12
    public static let markPadding: CGFloat = 8

    public static func origin(bar: CGSize, mark: CGRect?, in canvas: CGSize, bottom: CGFloat = 0) -> CGPoint {
        let centredX = clamp((canvas.width - bar.width) / 2, size: bar.width, within: canvas.width)
        guard let mark, !mark.isNull, !mark.isInfinite else {
            return CGPoint(x: centredX, y: inset)
        }
        let x = clamp(mark.midX - bar.width / 2, size: bar.width, within: canvas.width)
        let floor = max(inset, bottom)
        let y = max(inset, min(mark.midY - bar.height / 2, canvas.height - floor - bar.height))
        let candidates = [
            CGPoint(x: x, y: mark.minY - gap - bar.height),
            CGPoint(x: x, y: mark.maxY + gap),
            CGPoint(x: mark.maxX + gap, y: y),
            CGPoint(x: mark.minX - gap - bar.width, y: y),
        ]
        let side = min(inset, max(0, (canvas.width - bar.width) / 2))
        let room = CGRect(x: side, y: inset, width: canvas.width - side * 2, height: canvas.height - inset - floor)
        for origin in candidates {
            let frame = CGRect(origin: origin, size: bar)
            if room.contains(frame), !frame.intersects(mark) {
                return origin
            }
        }
        return CGPoint(x: x, y: inset)
    }

    private static func clamp(_ value: CGFloat, size: CGFloat, within length: CGFloat) -> CGFloat {
        if size > length - inset * 2, size <= length {
            return (length - size) / 2
        }
        return max(inset, min(value, length - inset - size))
    }
}

public enum StyleBarColorRow: Equatable, Sendable {
    case line
    case outline
    case fill
    case text
    case noteText
    case paper
    case counter

    public static func rows(for kind: Annotation.Kind) -> [StyleBarColorRow] {
        switch kind {
        case .shape: [.outline, .fill]
        case .text: [.text]
        case .note: [.noteText, .paper]
        case .counter: [.counter]
        case .arrow, .line, .freehand, .marker, .highlight: [.line]
        case .pixelate, .blur, .spotlight, .image: []
        }
    }

    public static func rows(for tool: EditorTool) -> [StyleBarColorRow] {
        switch tool {
        case .shape: [.outline, .fill]
        case .text: [.text]
        case .note: [.noteText, .paper]
        case .counter: [.counter]
        case .arrow, .line, .pen, .highlight: [.line]
        case .select, .hand, .spotlight, .redact, .crop: []
        }
    }

    public static func colorRow(for tool: EditorTool) -> StyleBarColorRow? {
        switch tool {
        case .shape: .outline
        case .note: .paper
        default: rows(for: tool).first
        }
    }

    public var offersTransparent: Bool {
        switch self {
        case .outline, .fill, .paper: true
        case .line, .text, .noteText, .counter: false
        }
    }

    public var clearsToNone: Bool { self == .fill }
}

public enum StyleBarControl: Equatable, Sendable {
    case width
    case lineDash
    case outline
    case alignment
    case verticalAlignment
    case penLine
    case glow
}

public enum SizeInput {
    public static func parse(_ text: String) -> CGFloat? {
        var trimmed = text.trimmingCharacters(in: .whitespaces).lowercased()
        if trimmed.hasSuffix("pt") {
            trimmed = String(trimmed.dropLast(2)).trimmingCharacters(in: .whitespaces)
        }
        guard let number = Double(trimmed.replacingOccurrences(of: ",", with: ".")), number.isFinite, number > 0 else {
            return nil
        }
        return CGFloat(number)
    }
}
