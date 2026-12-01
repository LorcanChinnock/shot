import Foundation

public struct ImageCrop: Equatable, Hashable, Sendable, Codable {
    public var left: CGFloat
    public var top: CGFloat
    public var right: CGFloat
    public var bottom: CGFloat

    public static let none = ImageCrop(left: 0, top: 0, right: 0, bottom: 0)

    public init(left: CGFloat, top: CGFloat, right: CGFloat, bottom: CGFloat) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }

    public init(visible: CGRect, within full: CGRect) {
        guard full.width > 0, full.height > 0 else {
            self = .none
            return
        }
        let kept = visible.intersection(full)
        guard !kept.isNull else {
            self = .none
            return
        }
        left = (kept.minX - full.minX) / full.width
        top = (kept.minY - full.minY) / full.height
        right = (full.maxX - kept.maxX) / full.width
        bottom = (full.maxY - kept.maxY) / full.height
    }

    public var isEmpty: Bool {
        [left, top, right, bottom].allSatisfy { abs($0) < 1e-6 }
    }

    private var keptWidth: CGFloat { max(1 - left - right, 1e-6) }
    private var keptHeight: CGFloat { max(1 - top - bottom, 1e-6) }

    public func fullRect(forVisible visible: CGRect) -> CGRect {
        let width = visible.width / keptWidth
        let height = visible.height / keptHeight
        return CGRect(x: visible.minX - left * width, y: visible.minY - top * height, width: width, height: height)
    }

    public func sourceRect(width: Int, height: Int) -> CGRect {
        let w = CGFloat(width), h = CGFloat(height)
        let minX = min(max((left * w).rounded(), 0), w - 1)
        let minY = min(max((top * h).rounded(), 0), h - 1)
        let maxX = max(min((w - right * w).rounded(), w), minX + 1)
        let maxY = max(min((h - bottom * h).rounded(), h), minY + 1)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
