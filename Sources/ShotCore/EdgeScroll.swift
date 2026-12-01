import Foundation

public enum EdgeScroll {
    public static func speed(at position: CGFloat, length: CGFloat, zone: CGFloat) -> CGFloat {
        guard length > 0, zone > 0 else {
            return 0
        }
        let zone = min(zone, length / 2)
        if position < zone {
            return -min((zone - position) / zone, 1)
        }
        if position > length - zone {
            return min((position - (length - zone)) / zone, 1)
        }
        return 0
    }

    public static func offset(_ offset: CGFloat, by step: CGFloat, content: CGFloat, viewport: CGFloat) -> CGFloat {
        min(max(offset + step, 0), max(content - viewport, 0))
    }
}
