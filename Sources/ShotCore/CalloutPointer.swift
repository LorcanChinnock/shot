import CoreGraphics
import Foundation

public enum CalloutPointer {
    public struct Tail: Equatable, Sendable {
        public let baseStart: CGPoint
        public let baseEnd: CGPoint
        public let tip: CGPoint

        public var baseCentre: CGPoint { CGPoint(x: (baseStart.x + baseEnd.x) / 2, y: (baseStart.y + baseEnd.y) / 2) }
        public var baseWidth: CGFloat { hypot(baseEnd.x - baseStart.x, baseEnd.y - baseStart.y) }
    }

    public static let curveReach: CGFloat = 0.55
    public static let curvePinch: CGFloat = 0.3

    public static func tail(bubble: CGRect, cornerRadius: CGFloat, tip: CGPoint, preferredHalfWidth: CGFloat) -> Tail? {
        guard !bubble.isNull, !bubble.isEmpty else {
            return nil
        }
        let radius = min(max(cornerRadius, 0), bubble.width / 2, bubble.height / 2)
        guard !CGPath(roundedRect: bubble, cornerWidth: radius, cornerHeight: radius, transform: nil).contains(tip) else {
            return nil
        }
        let centre = CGPoint(x: bubble.midX, y: bubble.midY)
        let reach = CGVector(dx: tip.x - centre.x, dy: tip.y - centre.y)
        let length = hypot(reach.dx, reach.dy)
        guard length > 0 else {
            return nil
        }
        let direction = CGVector(dx: reach.dx / length, dy: reach.dy / length)
        let inset = max(radius, preferredHalfWidth)
        let insetX = min(inset, bubble.width / 2), insetY = min(inset, bubble.height / 2)
        let half = min(preferredHalfWidth, insetX, insetY)
        let innerHalfWidth = bubble.width / 2 - insetX, innerHalfHeight = bubble.height / 2 - insetY
        let toInnerX = direction.dx == 0 ? CGFloat.infinity : innerHalfWidth / abs(direction.dx)
        let toInnerY = direction.dy == 0 ? CGFloat.infinity : innerHalfHeight / abs(direction.dy)
        let along = min(toInnerX, toInnerY, length)
        let base = CGPoint(x: centre.x + direction.dx * along, y: centre.y + direction.dy * along)
        let normal = CGVector(dx: -direction.dy, dy: direction.dx)
        return Tail(
            baseStart: CGPoint(x: base.x + normal.dx * half, y: base.y + normal.dy * half),
            baseEnd: CGPoint(x: base.x - normal.dx * half, y: base.y - normal.dy * half),
            tip: tip
        )
    }

    public static func outline(bubble: CGRect, cornerRadius: CGFloat, tip: CGPoint?, preferredHalfWidth: CGFloat) -> CGPath {
        let radius = min(max(cornerRadius, 0), bubble.width / 2, bubble.height / 2)
        let rounded = CGPath(roundedRect: bubble, cornerWidth: radius, cornerHeight: radius, transform: nil)
        guard let tip, let tail = tail(bubble: bubble, cornerRadius: radius, tip: tip, preferredHalfWidth: preferredHalfWidth) else {
            return rounded
        }
        return rounded.union(path(of: tail))
    }

    static func path(of tail: Tail) -> CGPath {
        let base = tail.baseCentre
        let half = tail.baseWidth / 2
        let span = CGVector(dx: tail.tip.x - base.x, dy: tail.tip.y - base.y)
        let middle = CGPoint(x: base.x + span.dx * curveReach, y: base.y + span.dy * curveReach)
        let normal = half > 0
            ? CGVector(dx: (tail.baseStart.x - base.x) / half, dy: (tail.baseStart.y - base.y) / half)
            : .zero
        let pinch = half * curvePinch
        let path = CGMutablePath()
        path.move(to: tail.baseStart)
        path.addQuadCurve(to: tail.tip, control: CGPoint(x: middle.x + normal.dx * pinch, y: middle.y + normal.dy * pinch))
        path.addQuadCurve(to: tail.baseEnd, control: CGPoint(x: middle.x - normal.dx * pinch, y: middle.y - normal.dy * pinch))
        path.closeSubpath()
        return path
    }
}

extension Annotation {
    public static let calloutPointerHalfWidthPerFontSize: CGFloat = 0.7
    public static let calloutOutlineWidthPerFontSize: CGFloat = 1 / 8
    public static let clearCalloutOutlineWidthPerFontSize: CGFloat = 1 / 12

    public func calloutOutline(_ layout: NoteLayout) -> CGPath {
        CalloutPointer.outline(
            bubble: layout.frame, cornerRadius: layout.cornerRadius, tip: pointerTip,
            preferredHalfWidth: layout.fontSize * Self.calloutPointerHalfWidthPerFontSize
        )
    }

    public var calloutPath: CGPath? {
        noteLayout.map { calloutOutline($0) }
    }

    public func calloutStroke(_ layout: NoteLayout) -> (color: RGBA, width: CGFloat)? {
        guard isCallout else {
            return nil
        }
        if let calloutOutline {
            return (calloutOutline, max(1, layout.fontSize * Self.calloutOutlineWidthPerFontSize))
        }
        guard layout.fill.a == 0 else {
            return nil
        }
        return (layout.ink, max(1, layout.fontSize * Self.clearCalloutOutlineWidthPerFontSize))
    }

    public var boundsWithPointer: CGRect {
        pointerTip.map { bounds.union(CGRect(origin: $0, size: .zero)) } ?? bounds
    }

    func hitsPointer(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        guard isCallout, let outline = calloutPath else {
            return false
        }
        let reach = outline.copy(strokingWithWidth: tolerance * 2, lineCap: .round, lineJoin: .round, miterLimit: 10)
        return outline.contains(point) || reach.contains(point)
    }
}
