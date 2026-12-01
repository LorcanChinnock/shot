import CoreGraphics
import Foundation

public enum TransformHandles {
    public static let knobDistance: CGFloat = 22

    public static func rotateHandle(center: CGPoint, topMiddle: CGVector, rotation: CGFloat, video: CGSize, inset: CGSize, margin: CGFloat = 10) -> (point: CGPoint, flipped: Bool) {
        let outside = point(center: center, offset: CGVector(dx: topMiddle.dx, dy: topMiddle.dy - knobDistance), rotation: rotation)
        let well = CGRect(x: -inset.width, y: -inset.height, width: video.width + inset.width * 2, height: video.height + inset.height * 2)
        if well.insetBy(dx: margin, dy: margin).contains(outside) {
            return (outside, false)
        }
        return (point(center: center, offset: CGVector(dx: topMiddle.dx, dy: topMiddle.dy + knobDistance), rotation: rotation), true)
    }

    private static func point(center: CGPoint, offset: CGVector, rotation: CGFloat) -> CGPoint {
        CGPoint(x: center.x + offset.dx * cos(rotation) - offset.dy * sin(rotation), y: center.y + offset.dx * sin(rotation) + offset.dy * cos(rotation))
    }
}
