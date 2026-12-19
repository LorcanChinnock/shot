import Foundation
import Testing
@testable import ShotCore

@Test(arguments: [
    (150, 0), (30, 0), (270, 0),
    (15, -0.5), (0, -1), (285, 0.5), (300, 1),
    (-40, -1), (340, 1),
] as [(CGFloat, CGFloat)])
func edgeScrollIsStillInTheMiddleAndSpeedsUpToFullTowardsAndPastEachEdge(position: CGFloat, speed: CGFloat) {
    #expect(EdgeScroll.speed(at: position, length: 300, zone: 30) == speed)
}

@Test func edgeScrollZonesNeverOverlapInAShortViewport() {
    #expect(EdgeScroll.speed(at: 20, length: 40, zone: 30) == 0)
    #expect(EdgeScroll.speed(at: 10, length: 40, zone: 30) == -0.5)
}

@Test func edgeScrollIsStillWithoutAViewport() {
    #expect(EdgeScroll.speed(at: 0, length: 0, zone: 30) == 0)
}

@Test func edgeScrollOffsetStopsAtTheEndsOfTheContent() {
    #expect(EdgeScroll.offset(100, by: 10, content: 600, viewport: 300) == 110)
    #expect(EdgeScroll.offset(5, by: -10, content: 600, viewport: 300) == 0)
    #expect(EdgeScroll.offset(295, by: 10, content: 600, viewport: 300) == 300)
    #expect(EdgeScroll.offset(0, by: 10, content: 200, viewport: 300) == 0)
}
