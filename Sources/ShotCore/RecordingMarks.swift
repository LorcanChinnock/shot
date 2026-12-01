import CoreGraphics
import Foundation

public enum RecordingBorder {
    public static let lineWidth: CGFloat = 2
    public static let glowWidth: CGFloat = 4
    public static let glowOpacity: CGFloat = 0.22
    public static let contrastGlowOpacity: CGFloat = 0.4
    public static let pausedDash: [CGFloat] = [10, 6]

    public static var outset: CGFloat { lineWidth + glowWidth }

    public static func ring(in bounds: CGRect) -> (rect: CGRect, radius: CGFloat) {
        let inset = glowWidth + lineWidth / 2
        return (bounds.insetBy(dx: inset, dy: inset), lineWidth / 2)
    }

    public static func glow(in bounds: CGRect) -> (rect: CGRect, radius: CGFloat) {
        let inset = glowWidth / 2
        return (bounds.insetBy(dx: inset, dy: inset), lineWidth + glowWidth / 2)
    }
}

public enum ClickRing {
    public static let diameter: CGFloat = 34
    public static let ringWidth: CGFloat = 3
    public static let haloWidth: CGFloat = 6
    public static let ringOpacity: CGFloat = 0.95
    public static let haloOpacity: CGFloat = 0.3
    public static let contrastHaloOpacity: CGFloat = 0.45
    public static let contrastEdgeWidth: CGFloat = 1
    public static let hold: TimeInterval = 0.4

    public static var extent: CGFloat { diameter + 2 * (ringWidth + haloWidth) }

    public static func frame(at point: CGPoint) -> CGRect {
        CGRect(x: point.x - extent / 2, y: point.y - extent / 2, width: extent, height: extent)
    }

    public static var ringRadius: CGFloat { diameter / 2 + ringWidth / 2 }
    public static var haloRadius: CGFloat { diameter / 2 + ringWidth + haloWidth / 2 }

    public static func shows(at point: CGPoint, in region: CGRect) -> Bool {
        region.contains(point)
    }

    public static func drawnByShot(recordsWindow: Bool) -> Bool {
        !recordsWindow
    }

    public static func opacity(at elapsed: TimeInterval, reduceMotion: Bool) -> CGFloat {
        if elapsed < 0 {
            return 0
        }
        if elapsed < hold {
            return 1
        }
        let fade = Moment.clickRing.duration
        if reduceMotion || elapsed >= hold + fade {
            return 0
        }
        return CGFloat(1 - (elapsed - hold) / fade)
    }
}
