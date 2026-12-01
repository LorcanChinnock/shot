import Foundation

public enum Geometry {
    public static func flip(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - (rect.minY + rect.height), width: rect.width, height: rect.height)
    }

    public static func flip(_ point: CGPoint, primaryHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }

    public static func normalized(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }

    public static func square(from anchor: CGPoint, to point: CGPoint) -> CGRect {
        let side = min(abs(point.x - anchor.x), abs(point.y - anchor.y))
        let corner = CGPoint(
            x: anchor.x + (point.x >= anchor.x ? side : -side),
            y: anchor.y + (point.y >= anchor.y ? side : -side)
        )
        return normalized(from: anchor, to: corner)
    }

    public static func fitted(from anchor: CGPoint, to point: CGPoint, ratio: CGFloat, in bounds: CGRect) -> CGRect {
        let right = point.x >= anchor.x, up = point.y >= anchor.y
        let size = fitted(CGSize(width: abs(point.x - anchor.x), height: abs(point.y - anchor.y)), ratio: ratio)
        let room = CGSize(width: right ? bounds.maxX - anchor.x : anchor.x - bounds.minX, height: up ? bounds.maxY - anchor.y : anchor.y - bounds.minY)
        let scale = min(1, room.width / max(size.width, .ulpOfOne), room.height / max(size.height, .ulpOfOne))
        let corner = CGPoint(x: anchor.x + (right ? 1 : -1) * size.width * scale, y: anchor.y + (up ? 1 : -1) * size.height * scale)
        return normalized(from: anchor, to: corner)
    }

    public static func fitted(_ size: CGSize, ratio: CGFloat) -> CGSize {
        let height = (size.width * ratio + size.height) / (ratio * ratio + 1)
        return CGSize(width: height * ratio, height: height)
    }

    public static func snapped(from anchor: CGPoint, to point: CGPoint) -> CGPoint {
        let dx = point.x - anchor.x, dy = point.y - anchor.y
        let step = CGFloat.pi / 4
        let angle = (atan2(dy, dx) / step).rounded() * step
        let length = hypot(dx, dy)
        return CGPoint(x: anchor.x + length * cos(angle), y: anchor.y + length * sin(angle))
    }

    public static func displayLocalTopLeft(_ rect: CGRect, screenFrame: CGRect) -> CGRect {
        CGRect(x: rect.minX - screenFrame.minX, y: screenFrame.maxY - rect.maxY, width: rect.width, height: rect.height)
    }

    public static func pixelRect(forViewRect rect: CGRect, viewHeight: CGFloat, scale: CGFloat) -> CGRect {
        CGRect(
            x: (rect.minX * scale).rounded(),
            y: ((viewHeight - rect.maxY) * scale).rounded(),
            width: (rect.width * scale).rounded(),
            height: (rect.height * scale).rounded()
        )
    }

    public static func evenFloor(_ value: CGFloat) -> Int {
        let integer = Int(value.rounded(.down))
        return integer - integer % 2
    }
}

public struct WindowInfo: Equatable, Sendable {
    public let windowID: UInt32
    public let frame: CGRect
    public let ownerPID: pid_t
    public let ownerName: String?
    public let title: String?

    public init(windowID: UInt32, frame: CGRect, ownerPID: pid_t, ownerName: String? = nil, title: String? = nil) {
        self.windowID = windowID
        self.frame = frame
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.title = title
    }

    public static func topmost(at point: CGPoint, in windows: [WindowInfo]) -> WindowInfo? {
        windows.first { $0.frame.contains(point) }
    }
}
