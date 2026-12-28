import CoreGraphics
import Foundation

public enum PinLayout {
    public static let fraction: CGFloat = 0.5
    public static let cascade: CGFloat = 28
    public static let minSide: CGFloat = 100

    public static func size(for image: CGSize, in visible: CGRect) -> CGSize {
        guard image.width > 0, image.height > 0 else {
            return CGSize(width: minSide, height: minSide)
        }
        let fit = min(1, visible.width * fraction / image.width, visible.height * fraction / image.height)
        let grow = max(1, minSide / (min(image.width, image.height) * fit))
        let cap = min(visible.width / (image.width * fit * grow), visible.height / (image.height * fit * grow), 1)
        let scale = fit * grow * cap
        return CGSize(width: (image.width * scale).rounded(), height: (image.height * scale).rounded())
    }

    public static let barInset: CGFloat = 6

    public static func barStrip(in frame: CGRect, barHeight: CGFloat) -> CGRect {
        let height = min(frame.height, max(0, barHeight) + barInset * 2)
        return CGRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height)
    }

    public static func initialFrame(for image: CGSize, in visible: CGRect, index: Int) -> CGRect {
        let size = size(for: image, in: visible)
        let centred = CGPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2)
        let room = max(0, min(visible.maxX - (centred.x + size.width), centred.y - visible.minY))
        let steps = max(1, Int(room / cascade) + 1)
        let offset = CGFloat(max(0, index) % steps) * cascade
        return CGRect(x: (centred.x + offset).rounded(), y: (centred.y - offset).rounded(), width: size.width, height: size.height)
    }

    public static func launchFrame(for pin: CGRect, from card: CGRect) -> CGRect {
        guard pin.width > 0, pin.height > 0, card.width > 0, card.height > 0 else {
            return card
        }
        let scale = min(card.width / pin.width, card.height / pin.height)
        let size = CGSize(width: (pin.width * scale).rounded(), height: (pin.height * scale).rounded())
        return CGRect(x: (card.midX - size.width / 2).rounded(), y: (card.midY - size.height / 2).rounded(), width: size.width, height: size.height)
    }
}
