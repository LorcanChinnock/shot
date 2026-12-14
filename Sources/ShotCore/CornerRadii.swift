import CoreGraphics
import Foundation

public struct CornerRadii: Equatable, Sendable {
    public enum Corner: CaseIterable, Sendable {
        case topLeft, topRight, bottomLeft, bottomRight

        public var inward: CGVector {
            CGVector(dx: self == .topLeft || self == .bottomLeft ? 1 : -1, dy: self == .bottomLeft || self == .bottomRight ? 1 : -1)
        }

        public func point(in rect: CGRect) -> CGPoint {
            CGPoint(x: inward.dx > 0 ? rect.minX : rect.maxX, y: inward.dy > 0 ? rect.minY : rect.maxY)
        }
    }

    public static let square = CornerRadii()

    private static let screenRadiusPerNotchHeight: CGFloat = 0.5
    private static let longestArm: CGFloat = 28

    public var topLeft: CGFloat
    public var topRight: CGFloat
    public var bottomLeft: CGFloat
    public var bottomRight: CGFloat

    public init(topLeft: CGFloat = 0, topRight: CGFloat = 0, bottomLeft: CGFloat = 0, bottomRight: CGFloat = 0) {
        self.topLeft = topLeft
        self.topRight = topRight
        self.bottomLeft = bottomLeft
        self.bottomRight = bottomRight
    }

    public static func screen(notchHeight: CGFloat, includesMenuBar: Bool) -> CornerRadii {
        guard includesMenuBar, notchHeight > 0 else {
            return .square
        }
        let radius = notchHeight * screenRadiusPerNotchHeight
        return CornerRadii(topLeft: radius, topRight: radius)
    }

    public static func uniform(_ radius: CGFloat) -> CornerRadii {
        CornerRadii(topLeft: radius, topRight: radius, bottomLeft: radius, bottomRight: radius)
    }

    public subscript(corner: Corner) -> CGFloat {
        get {
            switch corner {
            case .topLeft: topLeft
            case .topRight: topRight
            case .bottomLeft: bottomLeft
            case .bottomRight: bottomRight
            }
        }
        set {
            switch corner {
            case .topLeft: topLeft = newValue
            case .topRight: topRight = newValue
            case .bottomLeft: bottomLeft = newValue
            case .bottomRight: bottomRight = newValue
            }
        }
    }

    public func clipped(from frame: CGRect, to visible: CGRect) -> CornerRadii {
        var clipped = self
        for corner in Corner.allCases {
            let whole = corner.point(in: frame), shown = corner.point(in: visible)
            if hypot(whole.x - shown.x, whole.y - shown.y) >= Self.smallestMeasured {
                clipped[corner] = 0
            }
        }
        return clipped
    }

    public func inset(by inset: CGFloat) -> CornerRadii {
        var radii = self
        for corner in Corner.allCases {
            radii[corner] = max(self[corner] - inset, 0)
        }
        return radii
    }

    public func outline(of rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        let clockwise: [Corner] = [.topRight, .bottomRight, .bottomLeft, .topLeft]
        for (index, corner) in clockwise.enumerated() {
            let next = clockwise[(index + 1) % clockwise.count]
            path.addArc(tangent1End: corner.point(in: rect), tangent2End: next.point(in: rect), radius: radius(of: corner, in: rect))
        }
        path.closeSubpath()
        return path
    }

    public func bracket(at corner: Corner, of rect: CGRect) -> CGPath {
        let shortSide = min(rect.width, rect.height)
        let squareArm = min(Self.longestArm, shortSide * 0.25)
        let radius = radius(of: corner, in: rect)
        let arm = min(max(squareArm, radius + squareArm / 2), shortSide / 2)
        let point = corner.point(in: rect), inward = corner.inward
        let end = CGPoint(x: point.x + inward.dx * arm, y: point.y)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: point.x, y: point.y + inward.dy * arm))
        path.addArc(tangent1End: point, tangent2End: end, radius: radius)
        path.addLine(to: end)
        return path
    }

    private func radius(of corner: Corner, in rect: CGRect) -> CGFloat {
        min(self[corner], min(rect.width, rect.height) / 2)
    }
}

extension CornerRadii {
    private static let largestMeasured: CGFloat = 64
    private static let smallestMeasured: CGFloat = 1
    private static let windowShareOfMiddleAlpha = 0.78
    private static let cutAwayShareOfSquaredRadius = 1 - CGFloat.pi / 4

    public static func measured(in image: CGImage, scale: CGFloat) -> CornerRadii {
        let hasAlpha = ![CGImageAlphaInfo.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
        guard hasAlpha, scale > 0,
              let row = bitmap(of: image, in: CGRect(x: 0, y: image.height / 2, width: image.width, height: 1)),
              let column = bitmap(of: image, in: CGRect(x: image.width / 2, y: 0, width: 1, height: image.height))
        else {
            return .square
        }
        let middle = Double(row[image.width / 2, 0].a)
        let threshold = middle * windowShareOfMiddleAlpha
        func isWindow(_ alpha: UInt8) -> Bool { Double(alpha) >= threshold }
        guard middle > 0,
              let left = (0..<row.width).first(where: { isWindow(row[$0, 0].a) }),
              let right = (0..<row.width).last(where: { isWindow(row[$0, 0].a) }),
              let top = (0..<column.height).first(where: { isWindow(column[0, $0].a) }),
              let bottom = (0..<column.height).last(where: { isWindow(column[0, $0].a) })
        else {
            return .square
        }
        let window = CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
        let side = min(Int(largestMeasured * scale), Int(window.width) / 2, Int(window.height) / 2)
        guard side > 0 else {
            return .square
        }
        var radii = CornerRadii()
        for corner in Corner.allCases {
            let fromLeft = corner.inward.dx > 0, isTop = corner.inward.dy < 0
            let patch = CGRect(
                x: fromLeft ? left : right + 1 - side, y: isTop ? top : bottom + 1 - side, width: side, height: side
            )
            guard let pixels = bitmap(of: image, in: patch) else {
                continue
            }
            let cutAway = (0..<side).reduce(0) { total, y in
                total + ((0..<side).first { isWindow(pixels[fromLeft ? $0 : side - 1 - $0, y].a) } ?? side)
            }
            let radius = (CGFloat(cutAway) / cutAwayShareOfSquaredRadius).squareRoot() / scale
            radii[corner] = radius < smallestMeasured ? 0 : min(radius, CGFloat(side) / scale)
        }
        return radii
    }

    private static func bitmap(of image: CGImage, in rect: CGRect) -> Bitmap? {
        guard let part = image.cropping(to: rect),
              let canvas = CGContext.bitmap(width: part.width, height: part.height, format: .sRGB)
        else {
            return nil
        }
        canvas.draw(part, in: CGRect(x: 0, y: 0, width: part.width, height: part.height))
        return canvas.makeBitmap()
    }
}
