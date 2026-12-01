import CoreGraphics
import Foundation

public struct Viewport: Equatable, Sendable {
    public var scale: CGFloat
    public var origin: CGPoint

    public static let inset: CGFloat = 20
    public static let zoomSteps: [CGFloat] = [0.1, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 6, 8]
    public static var minZoom: CGFloat { zoomSteps[0] }
    public static var maxZoom: CGFloat { zoomSteps[zoomSteps.count - 1] }

    public init(scale: CGFloat, origin: CGPoint) {
        self.scale = scale
        self.origin = origin
    }

    public func viewPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }

    public func imagePoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale)
    }

    public func viewRect(_ rect: CGRect) -> CGRect {
        CGRect(origin: viewPoint(rect.origin), size: CGSize(width: rect.width * scale, height: rect.height * scale))
    }

    public static func fit(_ canvas: CGRect, in size: CGSize, maxScale: CGFloat, top: CGFloat = 0) -> Viewport {
        let fit = min((size.width - 2 * inset) / canvas.width, (size.height - 2 * inset - max(0, top)) / canvas.height)
        return Viewport(scale: max(0.01, min(fit, maxScale)), origin: .zero).clamped(to: canvas, in: size, top: top)
    }

    public func zoomed(to scale: CGFloat, about point: CGPoint) -> Viewport {
        let anchor = imagePoint(point)
        return Viewport(scale: scale, origin: CGPoint(x: point.x - anchor.x * scale, y: point.y - anchor.y * scale))
    }

    public func panned(by offset: CGVector) -> Viewport {
        Viewport(scale: scale, origin: CGPoint(x: origin.x + offset.dx, y: origin.y + offset.dy))
    }

    public func clamped(to canvas: CGRect, in size: CGSize, bottom: CGFloat = 0, top: CGFloat = 0) -> Viewport {
        func axis(origin: CGFloat, canvasMin: CGFloat, canvasLength: CGFloat, viewLength: CGFloat, start head: CGFloat, end: CGFloat) -> CGFloat {
            let length = canvasLength * scale
            let start: CGFloat
            if length <= viewLength - 2 * Self.inset - head {
                start = max(((viewLength - length) / 2).rounded(), Self.inset + head)
            } else {
                start = min(max(origin + canvasMin * scale, viewLength - Self.inset - end - length), Self.inset + head)
            }
            return start - canvasMin * scale
        }
        return Viewport(scale: scale, origin: CGPoint(
            x: axis(origin: origin.x, canvasMin: canvas.minX, canvasLength: canvas.width, viewLength: size.width, start: 0, end: 0),
            y: axis(origin: origin.y, canvasMin: canvas.minY, canvasLength: canvas.height, viewLength: size.height, start: max(0, top), end: max(0, bottom))
        ))
    }

    public func zoom(pixelsPerPoint: CGFloat) -> CGFloat {
        scale * pixelsPerPoint
    }

    public static func scale(forZoom zoom: CGFloat, pixelsPerPoint: CGFloat) -> CGFloat {
        zoom / pixelsPerPoint
    }

    public static func zoom(after zoom: CGFloat) -> CGFloat {
        zoomSteps.first { $0 > zoom + 0.001 } ?? zoom
    }

    public static func zoom(before zoom: CGFloat) -> CGFloat {
        zoomSteps.last { $0 < zoom - 0.001 } ?? zoom
    }

    public static func clampedZoom(_ zoom: CGFloat, fit: CGFloat) -> CGFloat {
        min(max(zoom, min(minZoom, fit)), maxZoom)
    }
}
