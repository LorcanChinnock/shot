import CoreGraphics
import Foundation

public struct PinPlacement: Equatable, Sendable {
    public static let whole = CGRect(x: 0, y: 0, width: 1, height: 1)

    public var frame: CGRect
    public var picture: CGRect

    public init(frame: CGRect, picture: CGRect = PinPlacement.whole) {
        self.frame = frame
        self.picture = picture
    }

    init(frame: CGRect, covering drawn: CGRect) {
        let grow = max(1, frame.width / drawn.width, frame.height / drawn.height)
        let scaled = drawn.scaled(by: grow, around: CGPoint(x: frame.midX, y: frame.midY))
        let x = max(min(scaled.minX, frame.minX), frame.maxX - scaled.width)
        let y = max(min(scaled.minY, frame.minY), frame.maxY - scaled.height)
        self.init(frame: frame, picture: CGRect(
            x: (x - frame.minX) / frame.width, y: (y - frame.minY) / frame.height,
            width: scaled.width / frame.width, height: scaled.height / frame.height
        ))
    }

    public init(frame: CGRect, image: CGSize) {
        self.init(frame: frame, showing: image, through: Viewport(scale: Self.fillScale(of: image, in: frame.size), origin: .zero))
    }

    public init(frame: CGRect, showing image: CGSize, through viewport: Viewport) {
        let drawn = viewport.viewRect(CGRect(origin: .zero, size: image))
        self.init(frame: frame, covering: CGRect(
            x: frame.minX + drawn.minX, y: frame.maxY - drawn.maxY, width: drawn.width, height: drawn.height
        ))
    }

    public var showsWholePicture: Bool {
        RegionHandle.allCases.allSatisfy { !hidesPicture(past: $0) }
    }

    public func hidesPicture(past side: RegionHandle) -> Bool {
        let hidden: CGFloat = switch side {
        case .left: frame.minX - drawn.minX
        case .right: drawn.maxX - frame.maxX
        case .bottom: frame.minY - drawn.minY
        case .top: drawn.maxY - frame.maxY
        case .topLeft, .topRight, .bottomRight, .bottomLeft, .move: 0
        }
        return hidden > 1
    }

    public func viewport(of image: CGSize) -> Viewport {
        Viewport(
            scale: picture.width * frame.width / image.width,
            origin: CGPoint(x: picture.minX * frame.width, y: (1 - picture.maxY) * frame.height)
        )
    }

    public static func fillScale(of image: CGSize, in size: CGSize) -> CGFloat {
        max(size.width / image.width, size.height / image.height)
    }

    var drawn: CGRect {
        CGRect(
            x: frame.minX + picture.minX * frame.width, y: frame.minY + picture.minY * frame.height,
            width: picture.width * frame.width, height: picture.height * frame.height
        )
    }
}

public struct PinResize: Equatable, Sendable {
    public static let edge: CGFloat = 8
    public static let corner: CGFloat = 20
    public static let step: CGFloat = 1.1

    private let image: CGSize
    private let opening: CGSize
    private let smallest: CGSize

    public init(image: CGSize, opening: CGSize) {
        self.image = image
        self.opening = opening
        smallest = CGSize(width: min(PinLayout.minSide, opening.width), height: min(50, opening.height))
    }

    public static func zones(of handle: RegionHandle, in size: CGSize) -> [CGRect] {
        let edge = min(edge, size.width / 3, size.height / 3)
        let across = min(corner, size.width / 3), up = min(corner, size.height / 3)
        let right = size.width - edge, top = size.height - edge
        let farX = size.width - across, farY = size.height - up
        return switch handle {
        case .bottomLeft: [CGRect(x: 0, y: 0, width: across, height: edge), CGRect(x: 0, y: edge, width: edge, height: up - edge)]
        case .bottomRight: [CGRect(x: farX, y: 0, width: across, height: edge), CGRect(x: right, y: edge, width: edge, height: up - edge)]
        case .topLeft: [CGRect(x: 0, y: top, width: across, height: edge), CGRect(x: 0, y: farY, width: edge, height: up - edge)]
        case .topRight: [CGRect(x: farX, y: top, width: across, height: edge), CGRect(x: right, y: farY, width: edge, height: up - edge)]
        case .bottom: [CGRect(x: across, y: 0, width: farX - across, height: edge)]
        case .top: [CGRect(x: across, y: top, width: farX - across, height: edge)]
        case .left: [CGRect(x: 0, y: up, width: edge, height: farY - up)]
        case .right: [CGRect(x: right, y: up, width: edge, height: farY - up)]
        case .move: [CGRect(x: edge, y: edge, width: right - edge, height: top - edge)]
        }
    }

    public static func handle(at point: CGPoint, in size: CGSize) -> RegionHandle {
        let inside = CGPoint(x: min(max(point.x, 0), size.width.nextDown), y: min(max(point.y, 0), size.height.nextDown))
        return RegionHandle.allCases.first { handle in
            handle != .move && zones(of: handle, in: size).contains { $0.contains(inside) }
        } ?? .move
    }

    public func dragged(
        _ start: PinPlacement, by delta: CGVector, handle: RegionHandle, scalingPicture: Bool = false, in visible: CGRect
    ) -> PinPlacement {
        let frame = start.frame
        let grown = start.showsWholePicture ? handle.growth(of: frame, by: delta) : nil
        if handle.isCorner, let delta = scalingPicture ? delta : grown {
            let shape = frame.width / frame.height
            let widths = widths(of: frame, in: visible)
            let reach = frame.insetBy(dx: frame.width - widths.upperBound, dy: frame.height - widths.upperBound / shape)
            let resized = handle.adjust(frame, by: delta, in: reach, minSize: widths.lowerBound * min(1, 1 / shape), ratio: shape)
            return PinPlacement(frame: resized, picture: start.picture)
        }
        let reach = frame.insetBy(dx: min(0, frame.width - visible.width), dy: min(0, frame.height - visible.height))
            .intersection(start.drawn.union(frame))
        let resized = handle.sides.reduce(frame) { rect, side in
            let sideways = side == .left || side == .right
            let least = sideways ? min(smallest.width, frame.width) : min(smallest.height, frame.height)
            return side.adjust(rect, by: delta, in: reach, minSize: least)
        }
        return PinPlacement(frame: resized, covering: start.drawn)
    }

    public func scaled(_ start: PinPlacement, by factor: CGFloat, in visible: CGRect) -> PinPlacement {
        let widths = widths(of: start.frame, in: visible)
        let width = min(max(start.frame.width * factor, widths.lowerBound), widths.upperBound)
        let size = CGSize(width: width, height: width * start.frame.height / start.frame.width)
        return PinPlacement(frame: Self.centred(size, on: start.frame, in: visible), picture: start.picture)
    }

    public func reset(_ start: PinPlacement, in visible: CGRect) -> PinPlacement {
        PinPlacement(frame: Self.centred(opening, on: start.frame, in: visible), image: image)
    }

    private func widths(of frame: CGRect, in visible: CGRect) -> ClosedRange<CGFloat> {
        let shape = frame.width / frame.height
        let least = min(max(smallest.width, smallest.height * shape), frame.width)
        return least...max(min(visible.width, visible.height * shape), frame.width)
    }

    private static func centred(_ size: CGSize, on start: CGRect, in visible: CGRect) -> CGRect {
        let bounds = visible.union(start)
        return CGRect(
            x: max(min(start.midX - size.width / 2, bounds.maxX - size.width), bounds.minX),
            y: max(min(start.midY - size.height / 2, bounds.maxY - size.height), bounds.minY),
            width: size.width, height: size.height
        )
    }
}

private extension RegionHandle {
    var isCorner: Bool { sides.count == 2 }

    func growth(of frame: CGRect, by delta: CGVector) -> CGVector? {
        let diagonal = CGVector(
            dx: sides.contains(.left) ? -frame.width : frame.width,
            dy: sides.contains(.bottom) ? -frame.height : frame.height
        )
        let along = (delta.dx * diagonal.dx + delta.dy * diagonal.dy) / (diagonal.dx * diagonal.dx + diagonal.dy * diagonal.dy)
        return along > 0 ? CGVector(dx: diagonal.dx * along, dy: diagonal.dy * along) : nil
    }

    var sides: [RegionHandle] {
        switch self {
        case .move: []
        case .topLeft: [.top, .left]
        case .topRight: [.top, .right]
        case .bottomRight: [.bottom, .right]
        case .bottomLeft: [.bottom, .left]
        case .top, .right, .bottom, .left: [self]
        }
    }
}

private extension CGRect {
    func scaled(by factor: CGFloat, around point: CGPoint) -> CGRect {
        CGRect(
            x: point.x - (point.x - minX) * factor, y: point.y - (point.y - minY) * factor,
            width: width * factor, height: height * factor
        )
    }
}
