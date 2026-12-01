import CoreGraphics
import Foundation

public struct QuickAccessLayout: Equatable, Sendable {
    public static let cardWidth: CGFloat = 280
    public static let cardMinHeight: CGFloat = 158
    public static let cardMaxHeight: CGFloat = 210
    public static let spacing: CGFloat = 14
    public static let padding: CGFloat = 10
    public static let screenInset: CGFloat = 20
    public static let peek: CGFloat = 14
    public static let behindScale: CGFloat = 0.94
    public static let exitDuration: TimeInterval = 0.4

    public struct Placement: Equatable, Sendable {
        public let height: CGFloat
        public let scale: CGFloat
        public let frame: CGRect

        public var isBehind: Bool { scale < 1 }
    }

    public let size: CGSize
    public let placements: [Placement]

    public var cardFrames: [CGRect] { placements.map(\.frame) }

    public static func cardHeight(for size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else {
            return cardMaxHeight
        }
        return min(cardMaxHeight, max(cardMinHeight, (cardWidth * size.height / size.width).rounded()))
    }

    public init(cardHeights heights: [CGFloat], fannedOut: Bool) {
        let width = Self.cardWidth + Self.padding * 2
        guard let front = heights.last else {
            placements = []
            size = CGSize(width: width, height: Self.padding * 2)
            return
        }
        if fannedOut {
            var placements: [Placement] = []
            var y = Self.padding
            for height in heights.reversed() {
                placements.append(Placement(height: height, scale: 1, frame: CGRect(x: Self.padding, y: y, width: Self.cardWidth, height: height)))
                y += height + Self.spacing
            }
            self.placements = placements.reversed()
            size = CGSize(width: width, height: y - Self.spacing + Self.padding)
            return
        }
        let frontPlacement = Placement(height: front, scale: 1, frame: CGRect(x: Self.padding, y: Self.padding, width: Self.cardWidth, height: front))
        let behindWidth = (Self.cardWidth * Self.behindScale).rounded()
        let behindHeight = (front * Self.behindScale).rounded()
        let top = Self.padding + front + Self.peek
        let behind = Placement(
            height: front,
            scale: Self.behindScale,
            frame: CGRect(x: Self.padding + ((Self.cardWidth - behindWidth) / 2).rounded(), y: top - behindHeight, width: behindWidth, height: behindHeight)
        )
        placements = Array(repeating: behind, count: heights.count - 1) + [frontPlacement]
        size = CGSize(width: width, height: front + (heights.count > 1 ? Self.peek : 0) + Self.padding * 2)
    }

    public static let fanStagger: TimeInterval = 0.03
    public static let foldStagger: TimeInterval = 0.025
    public static let coverDelay: TimeInterval = 0.1

    public static func moveDelay(forCardAt index: Int, of count: Int, fanningOut: Bool) -> TimeInterval {
        let depth = count - 1 - index
        guard depth > 0 else {
            return 0
        }
        return fanningOut ? Double(depth - 1) * fanStagger : Double(count - 1 - depth) * foldStagger
    }

    public func card(at point: CGPoint) -> Int? {
        placements.indices.reversed().first { placements[$0].frame.contains(point) }
    }
}
