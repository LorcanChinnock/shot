import CoreGraphics
import Foundation

extension CGPoint {
    func turned(around centre: CGPoint, by angle: CGFloat) -> CGPoint {
        guard angle != 0 else {
            return self
        }
        let dx = x - centre.x, dy = y - centre.y
        return CGPoint(x: centre.x + dx * cos(angle) - dy * sin(angle), y: centre.y + dx * sin(angle) + dy * cos(angle))
    }
}

extension CGRect {
    var centre: CGPoint { CGPoint(x: midX, y: midY) }

    func turnedBox(by angle: CGFloat) -> CGRect {
        turnedBox(by: angle, around: centre)
    }

    func turnedBox(by angle: CGFloat, around pivot: CGPoint) -> CGRect {
        guard angle != 0, !isNull else {
            return self
        }
        let corners = [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: maxX, y: maxY), CGPoint(x: minX, y: maxY)]
            .map { $0.turned(around: pivot, by: angle) }
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }
}

extension ObjectStyle {
    public func paintedRect(around rect: CGRect, turn: CGFloat) -> CGRect {
        paintedRect(around: rect, turn: turn, pivot: rect.centre)
    }

    func paintedRect(around rect: CGRect, turn: CGFloat, pivot: CGPoint) -> CGRect {
        guard turn != 0 else {
            return paintedRect(around: rect)
        }
        let outset = border.map { rect.insetBy(dx: -$0.width, dy: -$0.width) } ?? rect
        var unbordered = self
        unbordered.border = nil
        return unbordered.paintedRect(around: outset.turnedBox(by: turn, around: pivot))
    }
}

extension Annotation {
    public static let turnSnap: CGFloat = .pi / 12
    public static let turnStemPerTolerance: CGFloat = 4

    public var takesTurn: Bool { isSticker }

    public var isTurned: Bool { turn != 0 }

    public var turnedCorners: [CGPoint] {
        let rect = bounds
        return AnnotationHandle.corners.map { $0.point(in: rect).turned(around: rect.centre, by: turn) }
    }

    public func turnStem(tolerance: CGFloat) -> (from: CGPoint, to: CGPoint)? {
        guard takesTurn else {
            return nil
        }
        let rect = bounds
        let base = CGPoint(x: rect.midX, y: rect.minY)
        let knob = CGPoint(x: rect.midX, y: rect.minY - tolerance * Self.turnStemPerTolerance)
        return (base.turned(around: rect.centre, by: turn), knob.turned(around: rect.centre, by: turn))
    }

    public var shapeBounds: CGRect {
        isTurned ? boundsWithPointer.union(bounds.turnedBox(by: turn)) : boundsWithPointer
    }

    public func handleReach(tolerance: CGFloat) -> CGRect {
        let shown = shapeBounds
        guard let knob = turnStem(tolerance: tolerance)?.to else {
            return shown
        }
        return shown.union(CGRect(origin: knob, size: .zero).insetBy(dx: -tolerance, dy: -tolerance))
    }

    func unturned(_ point: CGPoint) -> CGPoint {
        point.turned(around: bounds.centre, by: -turn)
    }

    mutating func turn(towards point: CGPoint, snaps: Bool) {
        let centre = bounds.centre
        let angle = atan2(point.y - centre.y, point.x - centre.x) + .pi / 2
        turn = snaps ? (angle / Self.turnSnap).rounded() * Self.turnSnap : angle
    }

    func reanchored(_ resized: CGRect, from rect: CGRect, handle: AnnotationHandle, fromCenter: Bool) -> CGRect {
        guard isTurned, !fromCenter else {
            return resized
        }
        let anchor = handle.opposite.point(in: rect)
        let world = anchor.turned(around: rect.centre, by: turn)
        let reach = CGPoint(x: anchor.x - resized.midX, y: anchor.y - resized.midY).turned(around: .zero, by: turn)
        return CGRect(x: world.x - reach.x - resized.width / 2, y: world.y - reach.y - resized.height / 2, width: resized.width, height: resized.height)
    }
}

extension AnnotationClip {
    public func shown(atTimeline time: Double) -> Annotation {
        guard annotation.takesTurn else {
            return annotation
        }
        var shown = annotation
        shown.turn = annotation.turn + CGFloat(values(atTimeline: time).rotation)
        return shown
    }

    public func storing(_ shown: Annotation) -> Annotation {
        var stored = shown
        stored.turn = annotation.turn
        return stored
    }

    public func rotation(for shown: Annotation) -> Double {
        Double(remainder(shown.turn - annotation.turn, 2 * .pi))
    }
}
