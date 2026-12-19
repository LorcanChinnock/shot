import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

@Test func fannedOutQuickAccessCardsStackUpFromTheBottomWithTheNewestLowest() {
    let layout = QuickAccessLayout(cardHeights: [210, 158], fannedOut: true)
    let frames = layout.cardFrames
    #expect(frames.map(\.height) == [210, 158])
    #expect(frames[1].minY < frames[0].minY)
    #expect(!frames[0].intersects(frames[1]))
    let panel = CGRect(origin: .zero, size: layout.size)
    #expect(frames.allSatisfy { panel.contains($0) && $0.minX > 0 && $0.maxX < panel.maxX })
    #expect(layout.placements.allSatisfy { !$0.isBehind })
}

@Test func atRestTheNewestQuickAccessCardIsInFrontWhereItIsWhenFannedOut() {
    let resting = QuickAccessLayout(cardHeights: [210, 158], fannedOut: false)
    let fanned = QuickAccessLayout(cardHeights: [210, 158], fannedOut: true)
    #expect(resting.placements[1] == fanned.placements[1])
    #expect(resting.placements[1].scale == 1)
}

@Test func atRestOlderQuickAccessCardsShrinkBehindTheFrontOneAndShowTheirTopEdge() {
    let layout = QuickAccessLayout(cardHeights: [210, 158], fannedOut: false)
    let behind = layout.placements[0], front = layout.placements[1]
    #expect(behind.isBehind)
    #expect(behind.scale < 1)
    #expect(behind.height == front.height)
    #expect(behind.frame.width < front.frame.width && behind.frame.height < front.frame.height)
    #expect(abs(behind.frame.midX - front.frame.midX) <= 1)
    #expect(behind.frame.maxY > front.frame.maxY)
    #expect(CGRect(origin: .zero, size: layout.size).contains(behind.frame.union(front.frame)))
}

@Test func atRestEveryOlderQuickAccessCardSitsInTheSamePlaceBehind() {
    let layout = QuickAccessLayout(cardHeights: [175, 210, 190, 158], fannedOut: false)
    #expect(layout.placements[0] == layout.placements[2])
    #expect(layout.placements[1] == layout.placements[2])
    #expect(layout.placements[3].isBehind == false)
}

@Test func aSingleQuickAccessCardHasNothingShowingAboveIt() {
    let layout = QuickAccessLayout(cardHeights: [175], fannedOut: false)
    #expect(layout.size == CGSize(width: 300, height: 195))
    #expect(layout == QuickAccessLayout(cardHeights: [175], fannedOut: true))
}

@Test func anEmptyQuickAccessPanelIsJustItsPadding() {
    let layout = QuickAccessLayout(cardHeights: [], fannedOut: false)
    #expect(layout.size == CGSize(width: 300, height: 20))
    #expect(layout.cardFrames.isEmpty)
}

@Test func aPointOnTheStripAboveTheFrontCardFindsTheCardBehind() {
    let layout = QuickAccessLayout(cardHeights: [210, 158], fannedOut: false)
    #expect(layout.card(at: CGPoint(x: 150, y: 175)) == 0)
}

@Test func aPointWhereCardsOverlapFindsTheFrontOne() {
    let layout = QuickAccessLayout(cardHeights: [210, 158], fannedOut: false)
    #expect(layout.card(at: CGPoint(x: 150, y: 100)) == 1)
}

@Test func aPointBetweenFannedOutCardsFindsNoCard() {
    let layout = QuickAccessLayout(cardHeights: [210, 158], fannedOut: true)
    #expect(layout.card(at: CGPoint(x: 150, y: 175)) == nil)
    #expect(layout.card(at: CGPoint(x: 150, y: 200)) == 0)
}

@Test(arguments: [CGSize(width: 1440, height: 900), CGSize(width: 1000, height: 650)])
func aCaptureCardKeepsThePicturesShape(size: CGSize) {
    let height = QuickAccessLayout.cardHeight(for: size)
    #expect(abs(height / QuickAccessLayout.cardWidth - size.height / size.width) < 0.01)
}

@Test func aCaptureTooTallOrTooWideIsCroppedToTheCardLimits() {
    #expect(QuickAccessLayout.cardHeight(for: CGSize(width: 400, height: 1200)) == QuickAccessLayout.cardMaxHeight)
    #expect(QuickAccessLayout.cardHeight(for: CGSize(width: 3000, height: 400)) == QuickAccessLayout.cardMinHeight)
    #expect(QuickAccessLayout.cardHeight(for: .zero) == QuickAccessLayout.cardMaxHeight)
}

@Test func fanningOutDealsTheOlderCardsUpFromTheFront() {
    let delays = (0..<5).map { QuickAccessLayout.moveDelay(forCardAt: $0, of: 5, fanningOut: true) }
    #expect(delays[4] == 0)
    #expect(delays[0] > delays[1] && delays[1] > delays[2] && delays[2] >= delays[3])
}

@Test func foldingDropsTheTopCardFirst() {
    let delays = (0..<5).map { QuickAccessLayout.moveDelay(forCardAt: $0, of: 5, fanningOut: false) }
    #expect(delays[0] == 0)
    #expect(delays[0] < delays[1] && delays[1] < delays[2] && delays[2] < delays[3])
    #expect(delays[4] == 0)
}

@Test func theWholeStackFinishesMovingBeforeThePanelShrinks() {
    let lastFold = QuickAccessLayout.moveDelay(forCardAt: 3, of: 5, fanningOut: false) + Moment.stackFold.duration
    let lastFan = QuickAccessLayout.moveDelay(forCardAt: 0, of: 5, fanningOut: true) + Moment.stackFan.duration
    #expect(lastFold < QuickAccessLayout.exitDuration)
    #expect(lastFan < QuickAccessLayout.exitDuration)
}
