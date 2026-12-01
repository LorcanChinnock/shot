import CoreGraphics
import Foundation

public struct QuickAccessPreviewLayout: Equatable, Sendable {
    public static let screenWidth: CGFloat = 1440
    public static let menuBarHeight: CGFloat = 24
    public static let captureSize = CGSize(width: 1600, height: 1000)
    public static let windowSize = CGSize(width: 756, height: 476)
    public static let windowTop: CGFloat = 70
    public static let windowMargin: CGFloat = 12
    public static let realCardRadius: CGFloat = 14
    public static let heights: ClosedRange<CGFloat> = 200...340

    public let size: CGSize
    public let scale: CGFloat
    public let menuBar: CGRect
    public let window: CGRect
    public let card: CGRect
    public let cardRadius: CGFloat
    public let slide: CGFloat

    public static func height(forWidth width: CGFloat) -> CGFloat {
        min(max((width / 2).rounded(), heights.lowerBound), heights.upperBound)
    }

    public init(size: CGSize, position: QuickAccessPosition) {
        let scale = max(size.width, 0) / Self.screenWidth
        self.size = size
        self.scale = scale
        menuBar = CGRect(x: 0, y: 0, width: size.width, height: Self.menuBarHeight * scale)

        let windowTop = (Self.menuBarHeight + Self.windowTop) * scale
        let room = max(size.height - windowTop - Self.windowMargin, 0)
        let windowScale = min(scale, room / Self.windowSize.height)
        let windowWidth = Self.windowSize.width * windowScale
        let windowHeight = Self.windowSize.height * windowScale
        window = CGRect(x: (size.width - windowWidth) / 2, y: windowTop, width: windowWidth, height: windowHeight)

        let panel = QuickAccessLayout(cardHeights: [QuickAccessLayout.cardHeight(for: Self.captureSize)], fannedOut: false)
        let frame = panel.cardFrames[0]
        let inset = QuickAccessLayout.screenInset
        let panelX = position == .left ? inset : Self.screenWidth - inset - panel.size.width
        card = CGRect(
            x: (panelX + frame.minX) * scale,
            y: size.height - (inset + frame.maxY) * scale,
            width: frame.width * scale,
            height: frame.height * scale
        )
        cardRadius = Self.realCardRadius * scale
        let away = (panel.size.width + inset) * scale
        slide = position == .left ? -away : away
    }

    public static func secondsLeft(duration: Double, elapsed: Double) -> Int {
        guard duration > 0 else {
            return 0
        }
        return Int(max(duration - max(elapsed, 0), 0).rounded(.up))
    }
}
