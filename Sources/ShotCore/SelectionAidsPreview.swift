import CoreGraphics
import Foundation

public struct SelectionAidsPreviewLayout: Equatable, Sendable {
    public static let anchor = CGPoint(x: 40, y: 30)
    public static let restingPointer = CGPoint(x: 210, y: 110)
    public static let minimumSide: CGFloat = 24
    public static let margin: CGFloat = 6
    public static let magnification: CGFloat = 6
    public static let cells = 11
    public static let loupeGap: CGFloat = 12
    public static let pixelScale: CGFloat = 2

    public static var loupeSide: CGFloat { magnification * CGFloat(cells) }

    public let pointer: CGPoint
    public let size: CGSize

    public init(size: CGSize, pointer: CGPoint?) {
        let wanted = pointer ?? Self.restingPointer
        let minX = Self.anchor.x + Self.minimumSide
        let minY = Self.anchor.y + Self.minimumSide
        self.size = size
        self.pointer = CGPoint(
            x: min(max(wanted.x, minX), max(size.width - Self.margin, minX)),
            y: min(max(wanted.y, minY), max(size.height - Self.margin, minY))
        )
    }

    public var area: CGRect {
        CGRect(x: Self.anchor.x, y: Self.anchor.y, width: pointer.x - Self.anchor.x, height: pointer.y - Self.anchor.y)
    }

    public var pixelSize: (width: Int, height: Int) {
        (Int((area.width * Self.pixelScale).rounded()), Int((area.height * Self.pixelScale).rounded()))
    }

    public var pixel: (x: Int, y: Int) {
        (Int((pointer.x * Self.pixelScale).rounded(.down)), Int((pointer.y * Self.pixelScale).rounded(.down)))
    }

    public var loupe: CGRect {
        let side = Self.loupeSide
        let right = pointer.x + Self.loupeGap
        let below = pointer.y + Self.loupeGap
        let x = right + side + Self.margin <= size.width ? right : pointer.x - Self.loupeGap - side
        let y = below + side + Self.margin <= size.height ? below : pointer.y - Self.loupeGap - side
        return CGRect(x: x, y: max(y, Self.margin), width: side, height: side)
    }

    public var loupeCentre: CGPoint {
        CGPoint(x: pointer.x.rounded(.down) + 0.5, y: pointer.y.rounded(.down) + 0.5)
    }
}
