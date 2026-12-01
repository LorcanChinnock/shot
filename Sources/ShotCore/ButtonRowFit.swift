import CoreGraphics

public enum ButtonRowFit {
    public static func widths(width: CGFloat, gap: CGFloat, shares: [CGFloat]) -> [CGFloat] {
        let total = shares.reduce(0, +)
        guard total > 0 else {
            return shares.map { _ in 0 }
        }
        let room = max(0, width - gap * CGFloat(max(0, shares.count - 1)))
        return shares.map { (room * $0 / total).rounded(.down) }
    }

    public static func fits(natural: [CGFloat], widths: [CGFloat]) -> Bool {
        natural.count == widths.count && zip(natural, widths).allSatisfy { $0 <= $1 }
    }
}
