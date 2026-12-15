import CoreGraphics
import Foundation

public enum EditorTool: String, CaseIterable, Identifiable, Sendable {
    case select, hand, arrow, line, shape, pen, text, note, callout, highlight, spotlight, redact, counter, crop

    public var id: String { rawValue }

    public var key: Character {
        switch self {
        case .select: "v"
        case .hand: "h"
        case .arrow: "a"
        case .line: "l"
        case .shape: "r"
        case .pen: "d"
        case .text: "t"
        case .note: "s"
        case .callout: "k"
        case .highlight: "m"
        case .spotlight: "f"
        case .redact: "b"
        case .counter: "n"
        case .crop: "c"
        }
    }

    public init?(key characters: String) {
        guard let tool = Self.allCases.first(where: { String($0.key) == characters.lowercased() }) else {
            return nil
        }
        self = tool
    }

    public var placesNotes: Bool { self == .note || self == .callout }

    public var isDrawing: Bool { self != .select && self != .hand && self != .crop }

    public var editsSelection: Bool {
        switch self {
        case .select, .text, .note, .callout: true
        case .hand, .arrow, .line, .shape, .pen, .highlight, .spotlight, .redact, .counter, .crop: false
        }
    }

    public var showsHoverHandles: Bool {
        switch self {
        case .arrow, .line, .shape, .spotlight, .redact: true
        case .select, .hand, .pen, .text, .note, .callout, .highlight, .counter, .crop: false
        }
    }

    public func showsHandles(of selection: Annotation, hoveredAt hover: CGPoint?, tolerance: CGFloat, revealed: Bool = false) -> Bool {
        if editsSelection || revealed {
            return true
        }
        guard showsHoverHandles, let hover else {
            return false
        }
        return selection.hitTest(hover, tolerance: tolerance) || selection.handle(at: hover, tolerance: tolerance) != nil
    }

    public func pressedHandle(
        of selection: Annotation, at point: CGPoint, hoveredAt hover: CGPoint?, tolerance: CGFloat, revealed: Bool = false
    ) -> AnnotationHandle? {
        guard showsHandles(of: selection, hoveredAt: hover, tolerance: tolerance, revealed: revealed), editsSelection || !selection.isLocked else {
            return nil
        }
        return selection.handle(at: point, tolerance: tolerance)
    }

    public var movesSelectionFromInside: Bool { self == .spotlight || self == .redact }

    public func pressMoves(
        _ selection: Annotation, at point: CGPoint, hoveredAt hover: CGPoint?, tolerance: CGFloat, revealed: Bool = false
    ) -> Bool {
        movesSelectionFromInside && !selection.isLocked
            && showsHandles(of: selection, hoveredAt: hover, tolerance: tolerance, revealed: revealed)
            && selection.hitTest(point, tolerance: 0)
    }

    public init(drawing annotation: Annotation) {
        self = switch annotation.kind {
        case .arrow: .arrow
        case .line: .line
        case .shape: .shape
        case .highlight, .marker: .highlight
        case .pixelate, .blur: .redact
        case .spotlight: .spotlight
        case .text: .text
        case .counter: .counter
        case .note: annotation.isCallout ? .callout : .note
        case .freehand: .pen
        case .image: .select
        }
    }

    public static func picking(_ layers: [Annotation]) -> EditorTool {
        guard layers.count == 1, let layer = layers.first, !layer.isLocked else {
            return .select
        }
        return EditorTool(drawing: layer)
    }

    public var takesColorAndWidth: Bool {
        switch self {
        case .arrow, .line, .shape, .pen, .text, .note, .callout, .highlight, .counter: true
        case .select, .hand, .spotlight, .redact, .crop: false
        }
    }

    public var sizesText: Bool {
        switch self {
        case .text, .note, .callout, .counter: true
        case .select, .hand, .arrow, .line, .shape, .pen, .highlight, .spotlight, .redact, .crop: false
        }
    }

    public var takesGlow: Bool {
        switch self {
        case .arrow, .line, .shape, .pen, .counter: true
        case .select, .hand, .text, .note, .callout, .highlight, .spotlight, .redact, .crop: false
        }
    }

    public var takesLineDash: Bool {
        switch self {
        case .arrow, .line: true
        case .select, .hand, .shape, .pen, .text, .note, .callout, .highlight, .spotlight, .redact, .counter, .crop: false
        }
    }
}

public struct EditorStyle: Equatable, Sendable {
    public static let widths: [CGFloat] = [1, 1.5, 2, 3, 4, 5, 6, 8, 10, 12, 16]
    public static let presetWidths: [CGFloat] = [2, 4, 8]
    public static let defaultWidth: CGFloat = 4

    public static func clampedWidth(_ points: CGFloat) -> CGFloat {
        min(max(points, widths[0]), widths[widths.count - 1])
    }

    public static func step(from points: CGFloat, up: Bool) -> CGFloat? {
        let tolerance: CGFloat = 0.01
        return up ? widths.first { $0 > points + tolerance } : widths.last { $0 < points - tolerance }
    }

    public static func width(forShownSize size: CGFloat, sizing kind: SizeKind) -> CGFloat {
        let lowest = shownSize(width: widths[0], sizing: kind), highest = shownSize(width: widths[widths.count - 1], sizing: kind)
        let rounded = (min(max(size, lowest), highest) * 2).rounded() / 2
        if let stepShownAtRoundedSize = widths.first(where: { shownSize(width: $0, sizing: kind) == rounded }) {
            return stepShownAtRoundedSize
        }
        let width = switch kind {
        case .line: rounded
        case .text: rounded / Annotation.textSizePerLineWidth
        case .note: (rounded - Annotation.noteTextSizeBase) / Annotation.noteTextSizePerLineWidth
        case .counter: (rounded / Annotation.counterNumberSizePerRadius - Annotation.counterRadiusBase) / Annotation.counterRadiusPerLineWidth
        }
        return clampedWidth(width)
    }

    public static func shownSize(width points: CGFloat, sizing kind: SizeKind) -> CGFloat {
        switch kind {
        case .line: points
        case .text: points * Annotation.textSizePerLineWidth
        case .note: points * Annotation.noteTextSizePerLineWidth + Annotation.noteTextSizeBase
        case .counter: ((points * Annotation.counterRadiusPerLineWidth + Annotation.counterRadiusBase) * Annotation.counterNumberSizePerRadius).rounded()
        }
    }

    public enum SizeKind: Equatable, Sendable {
        case line, text, note, counter
    }

    public var tool: EditorTool
    public var color: RGBA
    public var noteColor: RGBA
    public var highlightColor: RGBA
    public var fill: RGBA?
    public var width: CGFloat
    public var lineDash: LineDash
    public var customColors: [ColorSlot: RGBA]
    public var shape: BoxShape
    public var redaction: Redaction
    public var redactionAmount: CGFloat
    public var spotlight: SpotlightStyle
    public var alignment: TextAlign
    public var noteAlignment: TextAlign
    public var verticalAlignment: VerticalTextAlign
    public var penLine: PenLine
    public var calloutOutline: RGBA?
    public var objectStyles: [StyleKind: ObjectStyle]

    public var glow: Bool {
        get { objectStyles[.mark]?.shadow?.tint == .object }
        set {
            guard newValue != glow else {
                return
            }
            var mark = objectStyles[.mark] ?? ObjectStyle()
            mark.shadow = newValue ? ShadowPreset.glow.shadow(scale: 1) : nil
            objectStyles[.mark] = mark.isEmpty ? nil : mark
        }
    }

    public init(
        tool: EditorTool = .arrow, color: RGBA = RGBA.presets[0], noteColor: RGBA = RGBA.presets[2],
        highlightColor: RGBA = StyleBarSwatches.highlighters[0].color, fill: RGBA? = nil,
        width: CGFloat = EditorStyle.defaultWidth, lineDash: LineDash = .solid, customColors: [ColorSlot: RGBA] = [:],
        shape: BoxShape = .rectangle, redaction: Redaction = .blur, redactionAmount: CGFloat = Redaction.defaultAmount,
        spotlight: SpotlightStyle = SpotlightStyle(),
        alignment: TextAlign = .left, noteAlignment: TextAlign = .center, verticalAlignment: VerticalTextAlign = .middle, penLine: PenLine = .smooth,
        glow: Bool = false, calloutOutline: RGBA? = nil, objectStyles: [StyleKind: ObjectStyle] = [:]
    ) {
        self.tool = tool
        self.color = color
        self.noteColor = noteColor
        self.highlightColor = highlightColor
        self.fill = fill
        self.width = width
        self.lineDash = lineDash
        self.customColors = customColors
        self.shape = shape
        self.redaction = redaction
        self.redactionAmount = redactionAmount
        self.spotlight = spotlight
        self.alignment = alignment
        self.noteAlignment = noteAlignment
        self.verticalAlignment = verticalAlignment
        self.penLine = penLine
        self.calloutOutline = calloutOutline
        self.objectStyles = objectStyles
        if glow {
            self.glow = true
        }
    }

    public func objectStyle(for kind: StyleKind, scale: CGFloat) -> ObjectStyle {
        guard kind != .capture else {
            return ObjectStyle()
        }
        return (objectStyles[kind] ?? ObjectStyle()).scaled(by: scale)
    }

    public func editorObjectStyle(for kind: StyleKind, scale: CGFloat) -> ObjectStyle {
        guard kind != .capture else {
            return ObjectStyle()
        }
        return (objectStyles[kind] ?? kind.editorDefaultStyle).scaled(by: scale)
    }
}

public enum ColorSlot: String, Codable, CodingKeyRepresentable, Sendable {
    case stroke, fill, note, highlight, noteText

    public init(shown: Annotation?, tool: EditorTool?) {
        if let shown {
            switch shown.kind {
            case .note: self = .note
            case .marker: self = .highlight
            case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .text, .counter, .freehand, .image: self = .stroke
            }
        } else {
            switch tool {
            case .note, .callout: self = .note
            case .highlight: self = .highlight
            case .select, .hand, .arrow, .line, .shape, .pen, .text, .spotlight, .redact, .counter, .crop, nil: self = .stroke
            }
        }
    }
}

extension EditorTool {
    public var title: String {
        switch self {
        case .select: String(localized: "Select")
        case .hand: String(localized: "Hand")
        case .arrow: String(localized: "Arrow")
        case .line: String(localized: "Line")
        case .shape: String(localized: "Shape")
        case .pen: String(localized: "Pen")
        case .text: String(localized: "Text")
        case .note: String(localized: "Sticky note")
        case .callout: String(localized: "Callout")
        case .highlight: String(localized: "Highlight")
        case .spotlight: String(localized: "Spotlight")
        case .redact: String(localized: "Redact")
        case .counter: String(localized: "Counter")
        case .crop: String(localized: "Crop")
        }
    }
}
