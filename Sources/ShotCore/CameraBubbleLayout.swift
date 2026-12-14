import CoreGraphics
import Foundation

public enum CameraBubbleSize: String, CaseIterable, Sendable {
    case small, medium, large

    public var diameter: CGFloat {
        switch self {
        case .small: 160
        case .medium: 220
        case .large: 300
        }
    }

    public var next: CameraBubbleSize {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    public func stepped(by step: Int) -> CameraBubbleSize? {
        let all = Self.allCases
        let index = all.firstIndex(of: self)! + step
        return all.indices.contains(index) ? all[index] : nil
    }

    public static func nearest(toDiameter diameter: CGFloat) -> CameraBubbleSize {
        allCases.min { abs($0.diameter - diameter) < abs($1.diameter - diameter) }!
    }

    public static func fitting(_ preferred: CameraBubbleSize, in region: CGRect, inset: CGFloat) -> CameraBubbleSize? {
        let room = min(region.width, region.height) - inset * 2
        return allCases.reversed().first { $0.diameter <= preferred.diameter && $0.diameter <= room }
    }
}

public enum CameraBubbleStyle {
    public static let inset: CGFloat = 18
    public static let ringWidth: CGFloat = 3
    public static let contrastEdgeWidth: CGFloat = 1
    public static let handleDiameter: CGFloat = 16
    public static let handleEdgeWidth: CGFloat = 1.5
    public static let handleHitSize: CGFloat = 28

    public static var margin: CGFloat { ringWidth + contrastEdgeWidth }
}

public struct CameraBubblePlace: Equatable, Sendable {
    public static let bottomLeft = CameraBubblePlace(x: 0, y: 0)

    public let x: CGFloat
    public let y: CGFloat

    public init(x: CGFloat, y: CGFloat) {
        self.x = min(max(x, 0), 1)
        self.y = min(max(y, 0), 1)
    }

    public func moved(to circle: CGRect, in region: CGRect, inset: CGFloat) -> CameraBubblePlace {
        let room = region.insetBy(dx: inset, dy: inset)
        let freeWidth = room.width - circle.width
        let freeHeight = room.height - circle.height
        return CameraBubblePlace(
            x: freeWidth > 0 ? (circle.minX - room.minX) / freeWidth : x,
            y: freeHeight > 0 ? (circle.minY - room.minY) / freeHeight : y
        )
    }

    public func circle(diameter: CGFloat, in region: CGRect, inset: CGFloat) -> CGRect {
        let freeWidth = max(region.width - inset * 2 - diameter, 0)
        let freeHeight = max(region.height - inset * 2 - diameter, 0)
        return CGRect(x: region.minX + inset + freeWidth * x, y: region.minY + inset + freeHeight * y, width: diameter, height: diameter)
    }
}

public enum CameraBubbleLayout {
    public static func handleCenter(for circle: CGRect, in region: CGRect) -> CGPoint {
        let offset = circle.width / 2 / 2.squareRoot()
        let towardRight = circle.midX <= region.midX
        return CGPoint(x: circle.midX + (towardRight ? offset : -offset), y: circle.midY - offset)
    }

    public static func resizeTarget(pointer: CGPoint, circle: CGRect, region: CGRect, inset: CGFloat) -> CameraBubbleSize? {
        let distance = hypot(pointer.x - circle.midX, pointer.y - circle.midY)
        return CameraBubbleSize.fitting(.nearest(toDiameter: distance * 2), in: region, inset: inset)
    }

    public static func resized(_ frame: CGRect, to diameter: CGFloat) -> CGRect {
        CGRect(x: frame.midX - diameter / 2, y: frame.midY - diameter / 2, width: diameter, height: diameter)
    }

    public static func clamped(_ frame: CGRect, in region: CGRect, inset: CGFloat) -> CGRect {
        let x = max(min(frame.minX, region.maxX - inset - frame.width), region.minX + inset)
        let y = max(min(frame.minY, region.maxY - inset - frame.height), region.minY + inset)
        return CGRect(origin: CGPoint(x: x, y: y), size: frame.size)
    }
}
