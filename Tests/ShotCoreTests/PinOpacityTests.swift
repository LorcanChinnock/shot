import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

@Test func pinOpacityStaysBetweenItsMinimumAndSolid() {
    #expect(PinOpacity.clamped(0) == 0.2)
    #expect(PinOpacity.clamped(1.5) == 1)
    #expect(PinOpacity.clamped(0.55) == 0.55)
    #expect(PinOpacity.clamped(.nan) == 1)
}

@Test func pinOpacityShowsAsAWholePercentage() {
    #expect(PinOpacity.percent(0.8) == 80)
    #expect(PinOpacity.percent(0.834) == 83)
    #expect(PinOpacity.percent(0.836) == 84)
    #expect(PinOpacity.percent(0.05) == 20)
}

@Test(arguments: [
    (0.83, true, 0.9), (0.83, false, 0.8), (0.8, true, 0.9), (0.8, false, 0.7), (0.7 + 0.1, false, 0.7),
    (1, true, 1), (0.2, false, 0.2), (0.25, false, 0.2),
] as [(Double, Bool, Double)])
func arrowKeysStepPinOpacityToTheNextTenthAndStopAtEachEnd(value: Double, up: Bool, expected: Double) {
    #expect(PinOpacity.stepped(value, up: up) == expected)
}

@Test func onlyTheBarTakesClicksOnAPinThatLetsThemThrough() {
    let frame = CGRect(x: 100, y: 200, width: 300, height: 400)
    let bar = PinLayout.barFrame(in: frame, bar: CGSize(width: 130, height: 38))
    #expect(bar.contains(CGPoint(x: 120, y: 580)))
    #expect(!bar.contains(CGPoint(x: 300, y: 580)))
    #expect(!bar.contains(CGPoint(x: 120, y: 500)))
}

@Test func thePinBarNeverTakesClicksOutsideThePin() {
    let frame = CGRect(x: 0, y: 0, width: 80, height: 30)
    #expect(frame.contains(PinLayout.barFrame(in: frame, bar: CGSize(width: 130, height: 38))))
}
