import CoreGraphics
import ShotCore
import Testing

@Suite struct QuickAccessPreviewTests {
    private let size = CGSize(width: 720, height: 340)

    @Test func heightIsHalfTheWidthWithinLimits() {
        #expect(QuickAccessPreviewLayout.height(forWidth: 520) == 260)
        #expect(QuickAccessPreviewLayout.height(forWidth: 300) == 200)
        #expect(QuickAccessPreviewLayout.height(forWidth: 900) == 340)
    }

    @Test func theCardSitsInTheBottomCornerItsPositionNamesAndSlidesOutThatWay() {
        let left = QuickAccessPreviewLayout(size: size, position: .left)
        let right = QuickAccessPreviewLayout(size: size, position: .right)
        for layout in [left, right] {
            #expect(CGRect(origin: .zero, size: size).contains(layout.card))
            #expect(layout.card.maxY > size.height * 0.6)
        }
        #expect(left.card.maxX < size.width / 2 && right.card.minX > size.width / 2)
        #expect(abs(left.card.minX - (size.width - right.card.maxX)) < 1e-9)
        #expect(left.card.minY == right.card.minY && left.card.size == right.card.size)
        #expect(left.slide < 0 && right.slide == -left.slide)
    }

    @Test func theWindowIsCentredBelowTheMenuBarAndClearOfTheCard() {
        let layout = QuickAccessPreviewLayout(size: size, position: .left)
        #expect(layout.menuBar.minY == 0 && layout.menuBar.width == size.width)
        #expect(layout.window.minY > layout.menuBar.maxY)
        #expect(abs(layout.window.midX - size.width / 2) < 1e-9)
        #expect(!layout.window.intersects(layout.card))
    }

    @Test func shortensTheWindowInAShortPreviewKeepingItsShape() {
        let short = CGSize(width: 720, height: 200)
        let layout = QuickAccessPreviewLayout(size: short, position: .right)
        let full = QuickAccessPreviewLayout(size: size, position: .right)
        #expect(layout.window.height < full.window.height)
        #expect(layout.window.maxY <= short.height - QuickAccessPreviewLayout.windowMargin + 1e-9)
        let shape = QuickAccessPreviewLayout.windowSize.width / QuickAccessPreviewLayout.windowSize.height
        #expect(abs(layout.window.width / layout.window.height - shape) < 1e-9)
        #expect(abs(layout.window.midX - short.width / 2) < 1e-9)
        #expect(layout.card.maxY <= short.height)
    }

    @Test func countsWholeSecondsDown() {
        #expect(QuickAccessPreviewLayout.secondsLeft(duration: 8, elapsed: 0) == 8)
        #expect(QuickAccessPreviewLayout.secondsLeft(duration: 8, elapsed: 0.25) == 8)
        #expect(QuickAccessPreviewLayout.secondsLeft(duration: 8, elapsed: 1) == 7)
        #expect(QuickAccessPreviewLayout.secondsLeft(duration: 8, elapsed: 7.5) == 1)
        #expect(QuickAccessPreviewLayout.secondsLeft(duration: 8, elapsed: 9) == 0)
        #expect(QuickAccessPreviewLayout.secondsLeft(duration: 0, elapsed: 0) == 0)
    }
}
