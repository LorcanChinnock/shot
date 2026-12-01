import CoreGraphics

public enum ToastLayout {
    public static let gap: CGFloat = 22

    public static let minimumWithAction: Duration = .seconds(5)

    public static func duration(_ requested: Duration?, hasAction: Bool) -> Duration? {
        guard let requested, hasAction else {
            return requested
        }
        return max(requested, minimumWithAction)
    }

    public static func frame(size: CGSize, in visible: CGRect, side: QuickAccessPosition, edgeInset: CGFloat, cardsTop: CGFloat?) -> CGRect {
        let left = side == .left ? visible.minX + edgeInset : visible.maxX - edgeInset - size.width
        let x = max(visible.minX, min(left, visible.maxX - size.width))
        let resting = cardsTop.map { $0 + gap } ?? visible.minY + edgeInset
        let y = max(visible.minY, min(resting, visible.maxY - size.height))
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    public static func resized(_ frame: CGRect, to size: CGSize, side: QuickAccessPosition) -> CGRect {
        let x = side == .left ? frame.minX : frame.maxX - size.width
        return CGRect(x: x, y: frame.minY, width: size.width, height: size.height)
    }
}
