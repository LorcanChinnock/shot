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

    var drawn: CGRect {
        CGRect(
            x: frame.minX + picture.minX * frame.width, y: frame.minY + picture.minY * frame.height,
            width: picture.width * frame.width, height: picture.height * frame.height
        )
    }
}

public struct PinResize: Equatable, Sendable {
    public static let edge: CGFloat = 8
    public static let corner: CGFloat = 24
    public static let step: CGFloat = 1.1
    public static let maxZoom: CGFloat = 8

    private let ratio: CGFloat
    private let opening: CGSize
    private let smallest: CGSize

    public init(image: CGSize, opening: CGSize) {
        ratio = image.width > 0 && image.height > 0 ? image.width / image.height : 1
        self.opening = opening
        smallest = CGSize(width: min(PinLayout.minSide, opening.width), height: min(50, opening.height))
    }

    public static func zone(of handle: RegionHandle, in size: CGSize) -> CGRect {
        let corner = CGSize(width: min(corner, size.width / 3), height: min(corner, size.height / 3))
        let right = size.width - corner.width, top = size.height - corner.height
        let across = size.width - corner.width * 2, up = size.height - corner.height * 2
        return switch handle {
        case .bottomLeft: CGRect(origin: .zero, size: corner)
        case .bottomRight: CGRect(origin: CGPoint(x: right, y: 0), size: corner)
        case .topLeft: CGRect(origin: CGPoint(x: 0, y: top), size: corner)
        case .topRight: CGRect(origin: CGPoint(x: right, y: top), size: corner)
        case .bottom: CGRect(x: corner.width, y: 0, width: across, height: edge)
        case .top: CGRect(x: corner.width, y: size.height - edge, width: across, height: edge)
        case .left: CGRect(x: 0, y: corner.height, width: edge, height: up)
        case .right: CGRect(x: size.width - edge, y: corner.height, width: edge, height: up)
        case .move: CGRect(origin: .zero, size: size)
        }
    }

    public static func handle(at point: CGPoint, in size: CGSize) -> RegionHandle {
        RegionHandle.allCases.first { $0 != .move && zone(of: $0, in: size).contains(point) } ?? .move
    }

    public func dragged(_ start: PinPlacement, by delta: CGVector, handle: RegionHandle, in visible: CGRect) -> PinPlacement {
        let frame = start.frame
        switch handle {
        case .move:
            return PinPlacement(frame: frame.offsetBy(dx: delta.dx, dy: delta.dy), picture: start.picture)
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            let shape = frame.width / frame.height
            let widths = widths(of: frame, in: visible)
            let reach = frame.insetBy(dx: frame.width - widths.upperBound, dy: frame.height - widths.upperBound / shape)
            let resized = handle.adjust(frame, by: delta, in: reach, minSize: widths.lowerBound * min(1, 1 / shape), ratio: shape)
            return PinPlacement(frame: resized, picture: start.picture)
        case .top, .bottom, .left, .right:
            let sideways = handle == .left || handle == .right
            let reach = frame.insetBy(dx: min(0, frame.width - visible.width), dy: min(0, frame.height - visible.height))
            let least = sideways ? min(smallest.width, frame.width) : min(smallest.height, frame.height)
            return PinPlacement(frame: handle.adjust(frame, by: delta, in: reach, minSize: least), covering: start.drawn)
        }
    }

    public func scaled(_ start: PinPlacement, by factor: CGFloat, in visible: CGRect) -> PinPlacement {
        let widths = widths(of: start.frame, in: visible)
        let width = min(max(start.frame.width * factor, widths.lowerBound), widths.upperBound)
        let size = CGSize(width: width, height: width * start.frame.height / start.frame.width)
        return PinPlacement(frame: Self.centred(size, on: start.frame, in: visible), picture: start.picture)
    }

    public func zoomed(_ start: PinPlacement, by factor: CGFloat, around point: CGPoint) -> PinPlacement {
        guard factor.isFinite, factor > 0 else {
            return start
        }
        let drawn = start.drawn, frame = start.frame
        let least = max(frame.width, frame.height * ratio)
        let width = min(max(drawn.width * factor, least), max(least * Self.maxZoom, drawn.width))
        return PinPlacement(frame: frame, covering: drawn.scaled(by: width / drawn.width, around: point))
    }

    public func panned(_ start: PinPlacement, by delta: CGVector) -> PinPlacement {
        PinPlacement(frame: start.frame, covering: start.drawn.offsetBy(dx: delta.dx, dy: delta.dy))
    }

    public func reset(_ start: PinPlacement, in visible: CGRect) -> PinPlacement {
        PinPlacement(frame: Self.centred(opening, on: start.frame, in: visible))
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

private extension CGRect {
    func scaled(by factor: CGFloat, around point: CGPoint) -> CGRect {
        CGRect(
            x: point.x - (point.x - minX) * factor, y: point.y - (point.y - minY) * factor,
            width: width * factor, height: height * factor
        )
    }
}
