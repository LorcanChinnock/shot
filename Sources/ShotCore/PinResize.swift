import CoreGraphics
import Foundation

public struct PinResize: Equatable, Sendable {
    public static let edge: CGFloat = 8
    public static let corner: CGFloat = 24
    public static let step: CGFloat = 1.1
    public static let handleInset: CGFloat = 10

    private static let minWidth: CGFloat = PinLayout.minSide
    private static let minHeight: CGFloat = 50

    private let ratio: CGFloat
    private let opening: CGSize

    public init(image: CGSize, opening: CGSize) {
        ratio = image.width > 0 && image.height > 0 ? image.width / image.height : 1
        self.opening = opening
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

    public static func showsHandles(in size: CGSize, barHeight: CGFloat) -> Bool {
        size.height >= barHeight + PinLayout.barInset + handleInset * 2
    }

    public func frame(_ start: CGRect, dragging handle: RegionHandle, by delta: CGVector, in visible: CGRect) -> CGRect {
        let widest = widest(from: start, in: visible)
        let reach = start.insetBy(dx: start.width - widest, dy: start.height - widest / ratio)
        return handle.adjust(start, by: delta, in: reach, minSize: min(narrowest, widest) * min(1, 1 / ratio), ratio: ratio)
    }

    public func frame(_ start: CGRect, scaledBy factor: CGFloat, around point: CGPoint, in visible: CGRect) -> CGRect {
        guard start.width > 0, start.height > 0, factor.isFinite, factor > 0 else {
            return start
        }
        let widest = widest(from: start, in: visible)
        let width = min(max(start.width * factor, min(narrowest, widest)), widest)
        let height = width / ratio
        let across = (point.x - start.minX) / start.width, up = (point.y - start.minY) / start.height
        return CGRect(
            x: Self.kept(point.x - across * width, length: width, in: visible.minX...visible.maxX, from: start.minX...start.maxX),
            y: Self.kept(point.y - up * height, length: height, in: visible.minY...visible.maxY, from: start.minY...start.maxY),
            width: width, height: height
        )
    }

    private static func kept(_ origin: CGFloat, length: CGFloat, in visible: ClosedRange<CGFloat>, from start: ClosedRange<CGFloat>) -> CGFloat {
        let lowest = min(visible.lowerBound, start.lowerBound)
        let highest = max(visible.upperBound, start.upperBound)
        return max(min(origin, highest - length), lowest)
    }

    public func openingSize(_ start: CGRect, in visible: CGRect) -> CGRect {
        frame(start, scaledBy: opening.width / max(start.width, 1), around: CGPoint(x: start.midX, y: start.midY), in: visible)
    }

    private var narrowest: CGFloat {
        min(max(Self.minWidth, Self.minHeight * ratio), opening.width)
    }

    private func widest(from start: CGRect, in visible: CGRect) -> CGFloat {
        max(min(visible.width, visible.height * ratio), start.width)
    }
}
