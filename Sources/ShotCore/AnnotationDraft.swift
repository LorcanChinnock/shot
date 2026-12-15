import CoreGraphics
import Foundation

public enum AnnotationDraft {
    public struct Style: Equatable, Sendable {
        public var color: RGBA
        public var fill: RGBA?
        public var noteColor: RGBA
        public var lineWidth: CGFloat
        public var lineDash: LineDash
        public var shape: BoxShape
        public var redaction: Redaction
        public var redactionAmount: CGFloat
        public var spotlight: SpotlightStyle
        public var alignment: TextAlign
        public var noteAlignment: TextAlign
        public var verticalAlignment: VerticalTextAlign
        public var penLine: PenLine
        public var glow: Shadow?
        public var calloutOutline: RGBA?

        public init(
            color: RGBA, fill: RGBA?, noteColor: RGBA, lineWidth: CGFloat, shape: BoxShape,
            redaction: Redaction, redactionAmount: CGFloat, spotlight: SpotlightStyle, alignment: TextAlign, noteAlignment: TextAlign,
            verticalAlignment: VerticalTextAlign, lineDash: LineDash = .solid, penLine: PenLine = .smooth,
            glow: Shadow? = nil, calloutOutline: RGBA? = nil
        ) {
            self.color = color
            self.fill = fill
            self.noteColor = noteColor
            self.lineWidth = lineWidth
            self.lineDash = lineDash
            self.shape = shape
            self.redaction = redaction
            self.redactionAmount = redactionAmount
            self.spotlight = spotlight
            self.alignment = alignment
            self.noteAlignment = noteAlignment
            self.verticalAlignment = verticalAlignment
            self.penLine = penLine
            self.glow = glow
            self.calloutOutline = calloutOutline
        }
    }

    public static let steadyTolerance: CGFloat = 2

    public static func finished(_ draft: Annotation, style: Style, tolerance: CGFloat) -> Annotation {
        guard style.penLine == .smooth, case let .freehand(points) = draft.kind else {
            return draft
        }
        var smoothed = draft
        smoothed.kind = .freehand(Freehand.steadied(points, tolerance: tolerance))
        return smoothed
    }

    public static func annotation(
        tool: EditorTool, from start: CGPoint, to point: CGPoint, previous: Annotation?,
        constrain: Bool, fromCenter: Bool, minDistance: CGFloat, style: Style
    ) -> Annotation? {
        let id = previous?.id ?? UUID()
        let kind: Annotation.Kind
        switch tool {
        case .select, .hand, .crop, .counter, .text:
            return nil
        case .arrow:
            kind = .arrow(from: start, to: constrain ? Geometry.snapped(from: start, to: point) : point)
        case .line:
            kind = .line(from: start, to: constrain ? Geometry.snapped(from: start, to: point) : point)
        case .shape:
            kind = .shape(style.shape, rect: box(from: start, to: point, constrain: constrain, fromCenter: fromCenter))
        case .redact:
            kind = .redaction(style.redaction, rect: box(from: start, to: point, constrain: constrain, fromCenter: fromCenter), amount: style.redactionAmount)
        case .spotlight:
            kind = .spotlight(box(from: start, to: point, constrain: constrain, fromCenter: fromCenter), style: style.spotlight)
        case .highlight:
            if constrain {
                kind = .marker([start, Geometry.snapped(from: start, to: point)])
            } else if let previous, case let .marker(drawn) = previous.kind {
                kind = .marker(Freehand.adding(point, to: drawn, minDistance: minDistance))
            } else {
                kind = .marker([start, point])
            }
        case .pen:
            let points: [CGPoint]
            if let previous, case let .freehand(drawn) = previous.kind {
                points = drawn
            } else {
                points = [start]
            }
            kind = .freehand(Freehand.adding(point, to: points, minDistance: minDistance))
        case .note:
            return note(id: id, from: start, to: point, style: style)
        case .callout:
            return callout(id: id, pointingAt: start, bubbleAt: point, style: style)
        }
        var shape = Annotation(id: id, kind: kind, color: style.color, lineWidth: style.lineWidth)
        if shape.supportsFill {
            shape.fill = style.fill == nil ? nil : style.color
        }
        shape.lineDash = style.lineDash
        if shape.takesGlow, let glow = style.glow {
            shape.style.shadow = glow
        }
        return shape
    }

    public static func note(id: UUID, from start: CGPoint, to end: CGPoint, style: Style) -> Annotation {
        var note = Annotation(id: id, kind: .note("", rect: .zero), color: style.noteColor, lineWidth: style.lineWidth)
        note.alignment = style.noteAlignment
        note.verticalAlignment = style.verticalAlignment
        note.kind = .note("", rect: NoteLayout.placementRect(from: start, to: end, fontSize: note.noteFontSize))
        return note
    }

    private static let shortPointerPerFontSize: CGFloat = 1.6
    private static let clickSlack: CGFloat = 0.5

    public static func callout(id: UUID, pointingAt tip: CGPoint, bubbleAt point: CGPoint, clickPlacesIn canvas: CGRect? = nil, style: Style) -> Annotation {
        var callout = note(id: id, from: point, to: point, style: style)
        callout.pointerTip = tip
        callout.calloutOutline = style.calloutOutline
        let size = callout.bounds.size, fontSize = callout.noteFontSize
        let gap = fontSize * shortPointerPerFontSize
        let drag = CGVector(dx: point.x - tip.x, dy: point.y - tip.y)
        let length = hypot(drag.dx, drag.dy)
        let centre = if length < clickSlack {
            centreForClick(at: tip, size: size, gap: gap, canvas: canvas)
        } else {
            centreForDrag(from: tip, along: CGVector(dx: drag.dx / length, dy: drag.dy / length), length: length, size: size, gap: gap)
        }
        callout.kind = .note("", rect: CGRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: 0))
        return callout
    }

    private static func centreForDrag(from tip: CGPoint, along direction: CGVector, length: CGFloat, size: CGSize, gap: CGFloat) -> CGPoint {
        let toEdgeX = direction.dx == 0 ? CGFloat.infinity : size.width / 2 / abs(direction.dx)
        let toEdgeY = direction.dy == 0 ? CGFloat.infinity : size.height / 2 / abs(direction.dy)
        let reach = max(length, gap + min(toEdgeX, toEdgeY))
        return CGPoint(x: tip.x + direction.dx * reach, y: tip.y + direction.dy * reach)
    }

    private static func centreForClick(at tip: CGPoint, size: CGSize, gap: CGFloat, canvas: CGRect?) -> CGPoint {
        let reach = size.height / 2 + gap
        var centre = CGPoint(x: tip.x, y: tip.y + reach)
        guard let canvas else {
            return centre
        }
        if centre.y + size.height / 2 > canvas.maxY {
            centre.y = tip.y - reach
        }
        if size.width <= canvas.width {
            centre.x = min(max(centre.x, canvas.minX + size.width / 2), canvas.maxX - size.width / 2)
        }
        return centre
    }

    static func box(from start: CGPoint, to point: CGPoint, constrain: Bool, fromCenter: Bool) -> CGRect {
        var rect = constrain ? Geometry.square(from: start, to: point) : Geometry.normalized(from: start, to: point)
        if fromCenter {
            let corner = constrain ? CGPoint(x: rect.minX == start.x ? rect.maxX : rect.minX, y: rect.minY == start.y ? rect.maxY : rect.minY) : point
            rect = Geometry.normalized(from: CGPoint(x: 2 * start.x - corner.x, y: 2 * start.y - corner.y), to: corner)
        }
        return rect
    }
}
