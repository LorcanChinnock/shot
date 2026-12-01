import CoreGraphics

public enum ScrollFrontier: Equatable, Sendable {
    case top, bottom, left, right

    public var isVertical: Bool { self == .top || self == .bottom }

    public static func after(_ previous: ScrollFrontier, oldSize: CGSize, newSize: CGSize, viewport: CGRect) -> ScrollFrontier {
        if newSize.height > oldSize.height {
            return viewport.minY < 0.5 && viewport.maxY < newSize.height - 0.5 ? .top : .bottom
        }
        if newSize.width > oldSize.width {
            return viewport.minX < 0.5 && viewport.maxX < newSize.width - 0.5 ? .left : .right
        }
        return previous
    }
}

public struct ScrollPreviewLayout: Equatable, Sendable {
    public var image: CGRect
    public var notYet: CGRect?
    public var edge: CGRect?

    public init(size: CGSize, viewport: CGRect, frontier: ScrollFrontier, box: CGSize, reserve: CGFloat, growing: Bool, edgeWidth: CGFloat = 2) {
        guard size.width > 0, size.height > 0, box.width > 0, box.height > 0 else {
            image = .zero
            notYet = growing ? CGRect(origin: .zero, size: box) : nil
            edge = nil
            return
        }
        let vertical = frontier.isVertical
        let kept = growing ? reserve : 0
        let room = CGSize(width: max(1, box.width - (vertical ? 0 : kept)), height: max(1, box.height - (vertical ? kept : 0)))
        let scale = min(room.width / size.width, room.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        var origin = CGPoint(x: (box.width - fitted.width) / 2, y: (box.height - fitted.height) / 2)
        switch frontier {
        case .bottom: origin.y = 0
        case .top: origin.y = box.height - fitted.height
        case .right: origin.x = 0
        case .left: origin.x = box.width - fitted.width
        }
        image = CGRect(origin: origin, size: fitted)

        let spare: CGRect = switch frontier {
        case .bottom: CGRect(x: 0, y: image.maxY, width: box.width, height: box.height - image.maxY)
        case .top: CGRect(x: 0, y: 0, width: box.width, height: image.minY)
        case .right: CGRect(x: image.maxX, y: 0, width: box.width - image.maxX, height: box.height)
        case .left: CGRect(x: 0, y: 0, width: image.minX, height: box.height)
        }
        notYet = growing && spare.width >= 1 && spare.height >= 1 ? spare : nil

        let area = CGRect(x: origin.x + viewport.minX * scale, y: origin.y + viewport.minY * scale, width: viewport.width * scale, height: viewport.height * scale)
        let half = edgeWidth / 2
        let line: CGRect = switch frontier {
        case .bottom: CGRect(x: area.minX, y: area.maxY - half, width: area.width, height: edgeWidth)
        case .top: CGRect(x: area.minX, y: area.minY - half, width: area.width, height: edgeWidth)
        case .right: CGRect(x: area.maxX - half, y: area.minY, width: edgeWidth, height: area.height)
        case .left: CGRect(x: area.minX - half, y: area.minY, width: edgeWidth, height: area.height)
        }
        edge = CGRect(
            x: min(max(line.minX, 0), box.width - line.width),
            y: min(max(line.minY, 0), box.height - line.height),
            width: min(line.width, box.width),
            height: min(line.height, box.height)
        )
    }
}
