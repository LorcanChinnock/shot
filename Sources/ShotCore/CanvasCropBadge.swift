import CoreGraphics

public enum CanvasCropBadge {
    public static let diameter: CGFloat = 18
    public static let handleClearance: CGFloat = 12
    public static let hitSlop: CGFloat = 2

    public static func shows(on annotation: Annotation, selected: Bool, hovered: Bool) -> Bool {
        annotation.imageFullRect != nil && annotation.imageCrop != nil && !annotation.isHidden && !annotation.isLocked
            && (selected || hovered)
    }

    public static func center(of imageRect: CGRect, clearOfHandle: Bool, in view: CGRect = .infinite) -> CGPoint {
        let out = clearOfHandle ? handleClearance : 0
        var center = CGPoint(x: imageRect.maxX + out, y: imageRect.minY - out)
        let room = view.insetBy(dx: diameter / 2, dy: diameter / 2)
        if !view.isInfinite, !room.isNull {
            center.x = min(max(center.x, room.minX), room.maxX)
            center.y = min(max(center.y, room.minY), room.maxY)
        }
        return center
    }

    public static func contains(_ point: CGPoint, center: CGPoint) -> Bool {
        hypot(point.x - center.x, point.y - center.y) <= diameter / 2 + hitSlop
    }
}
