import CoreGraphics
import Foundation

public enum CalloutPointer {
    public enum Side: Equatable, Sendable {
        case left, right, top, bottom
    }

    public struct Wedge: Equatable, Sendable {
        public let side: Side
        public let baseStart: CGPoint
        public let baseEnd: CGPoint
        public let tip: CGPoint

        public var baseWidth: CGFloat { hypot(baseEnd.x - baseStart.x, baseEnd.y - baseStart.y) }
    }

    public static let narrowestShareOfPreferredWidth: CGFloat = 0.6

    public static func side(of bubble: CGRect, closestTo tip: CGPoint) -> Side? {
        guard !bubble.isNull, !bubble.isEmpty, !bubble.contains(tip) else {
            return nil
        }
        let beyondLeft = bubble.minX - tip.x, beyondRight = tip.x - bubble.maxX
        let beyondTop = bubble.minY - tip.y, beyondBottom = tip.y - bubble.maxY
        let horizontal = max(beyondLeft, beyondRight), vertical = max(beyondTop, beyondBottom)
        if horizontal >= vertical {
            return beyondLeft >= beyondRight ? .left : .right
        }
        return beyondTop >= beyondBottom ? .top : .bottom
    }

    public static func wedge(bubble: CGRect, cornerRadius: CGFloat, tip: CGPoint, preferredHalfWidth: CGFloat) -> Wedge? {
        guard let side = side(of: bubble, closestTo: tip) else {
            return nil
        }
        let alongX = side == .top || side == .bottom
        let low = alongX ? bubble.minX : bubble.minY
        let high = alongX ? bubble.maxX : bubble.maxY
        let radius = min(max(cornerRadius, 0), (high - low) / 2)
        let straightLow = low + radius, straightHigh = high - radius
        let wanted = alongX ? tip.x : tip.y
        let narrowest = preferredHalfWidth * narrowestShareOfPreferredWidth
        let clearOfCorner = min(narrowest, (straightHigh - straightLow) / 2)
        let centre = min(max(wanted, straightLow + clearOfCorner), straightHigh - clearOfCorner)
        let roomToCorner = min(centre - low, high - centre)
        let half = max(min(preferredHalfWidth, roomToCorner - radius, (high - low) / 4), min(narrowest, roomToCorner))
        let inset = min(radius, (alongX ? bubble.height : bubble.width) / 2)
        let edge: CGFloat = switch side {
        case .left: bubble.minX + inset
        case .right: bubble.maxX - inset
        case .top: bubble.minY + inset
        case .bottom: bubble.maxY - inset
        }
        let first = alongX ? CGPoint(x: centre - half, y: edge) : CGPoint(x: edge, y: centre - half)
        let second = alongX ? CGPoint(x: centre + half, y: edge) : CGPoint(x: edge, y: centre + half)
        return Wedge(side: side, baseStart: first, baseEnd: second, tip: tip)
    }

    public static func outline(bubble: CGRect, cornerRadius: CGFloat, tip: CGPoint?, preferredHalfWidth: CGFloat) -> CGPath {
        let radius = min(max(cornerRadius, 0), bubble.width / 2, bubble.height / 2)
        let rounded = CGPath(roundedRect: bubble, cornerWidth: radius, cornerHeight: radius, transform: nil)
        guard let tip, let wedge = wedge(bubble: bubble, cornerRadius: radius, tip: tip, preferredHalfWidth: preferredHalfWidth) else {
            return rounded
        }
        let pointer = CGMutablePath()
        pointer.move(to: wedge.baseStart)
        pointer.addLine(to: wedge.tip)
        pointer.addLine(to: wedge.baseEnd)
        pointer.closeSubpath()
        return rounded.union(pointer)
    }
}

extension Annotation {
    public static let calloutPointerHalfWidthPerFontSize: CGFloat = 0.7
    public static let calloutOutlineWidthPerFontSize: CGFloat = 1 / 12

    public func calloutOutline(_ layout: NoteLayout) -> CGPath {
        CalloutPointer.outline(
            bubble: layout.frame, cornerRadius: layout.cornerRadius, tip: pointerTip,
            preferredHalfWidth: layout.fontSize * Self.calloutPointerHalfWidthPerFontSize
        )
    }

    public var calloutPath: CGPath? {
        noteLayout.map { calloutOutline($0) }
    }

    public func calloutOutlineWidth(_ layout: NoteLayout) -> CGFloat? {
        guard isCallout, layout.fill.a == 0 else {
            return nil
        }
        return max(1, layout.fontSize * Self.calloutOutlineWidthPerFontSize)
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
