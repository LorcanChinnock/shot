import CoreGraphics
import Foundation

public struct CanvasReach: Equatable {
    public var shape: CGRect
    public var painted: CGRect
}

extension Annotation {
    public var visibleImageRect: CGRect? {
        guard case let .image(image, rect) = kind, let visible = image.visiblePixels else {
            return nil
        }
        let source = (imageCrop ?? .none).sourceRect(width: image.image.width, height: image.image.height)
        let shown = visible.intersection(source)
        guard !shown.isNull, source.width > 0, source.height > 0 else {
            return nil
        }
        let toRectX = rect.width / source.width, toRectY = rect.height / source.height
        return CGRect(
            x: rect.minX + (shown.minX - source.minX) * toRectX,
            y: rect.minY + (shown.minY - source.minY) * toRectY,
            width: shown.width * toRectX,
            height: shown.height * toRectY
        )
    }

    private var bordersFollowTheArt: Bool {
        style.border.map { $0.kind == .outline } ?? true
    }

    public func canvasReach(visiblePixelsOnly: Bool) -> CanvasReach {
        guard visiblePixelsOnly, bordersFollowTheArt, let visible = visibleImageRect else {
            return CanvasReach(shape: shapeBounds, painted: paintedBounds)
        }
        let pivot = bounds.centre
        return CanvasReach(
            shape: visible.turnedBox(by: turn, around: pivot),
            painted: style.paintedRect(around: visible, turn: turn, pivot: pivot)
        )
    }
}
