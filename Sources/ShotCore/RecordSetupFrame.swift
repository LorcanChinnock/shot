import CoreGraphics
import Foundation

public enum RecordSetupFrame {
    public static func dimRects(around hole: CGRect, in bounds: CGRect) -> [CGRect] {
        let hole = hole.intersection(bounds)
        guard !hole.isNull, hole.width > 0, hole.height > 0 else {
            return [bounds]
        }
        let rects = [
            CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: hole.minY - bounds.minY),
            CGRect(x: bounds.minX, y: hole.maxY, width: bounds.width, height: bounds.maxY - hole.maxY),
            CGRect(x: bounds.minX, y: hole.minY, width: hole.minX - bounds.minX, height: hole.height),
            CGRect(x: hole.maxX, y: hole.minY, width: bounds.maxX - hole.maxX, height: hole.height),
        ]
        return rects.filter { $0.width > 0 && $0.height > 0 }
    }

    public static func label(pixels: CGSize, ratio: CGFloat?) -> String {
        let size = "\(Int(pixels.width)) × \(Int(pixels.height))"
        guard let name = ratioName(ratio, portrait: pixels.height > pixels.width) else {
            return size
        }
        return "\(size) · \(name)"
    }

    static func ratioName(_ ratio: CGFloat?, portrait: Bool) -> String? {
        guard let ratio, ratio > 0 else {
            return nil
        }
        let long = max(ratio, 1 / ratio)
        let match = AspectRatio.allCases.first { candidate in
            guard let value = candidate.value else { return false }
            return abs(value - long) < 0.01
        }
        return match?.label(portrait: portrait)
    }
}

public enum LevelBars {
    public static let count = 10
    public static let loudFrom = loudFrom(of: count)

    public static func loudFrom(of count: Int) -> Int {
        max(count - 2, 0)
    }

    public static func lit(_ level: Double, of count: Int = count) -> Int {
        guard level > 0 else {
            return 0
        }
        return min(max(Int((level * Double(count)).rounded(.up)), 1), count)
    }
}
