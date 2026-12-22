import Foundation
import Testing
@testable import ShotCore

struct SliderSnapCase: Sendable {
    var value: Double
    var target: Double?
    var range: ClosedRange<Double>
    var expected: Double
}

struct SliderSnapStepCase: Sendable {
    var from: Double
    var to: Double
    var target: Double?
    var expected: Double
}

@Test(arguments: [
    SliderSnapCase(value: 0.53, target: 0.5, range: 0...1, expected: 0.5),
    SliderSnapCase(value: 0.47, target: 0.5, range: 0...1, expected: 0.5),
    SliderSnapCase(value: 190, target: 190, range: 120...320, expected: 190),
    SliderSnapCase(value: 0.55, target: 0.5, range: 0...1, expected: 0.55),
    SliderSnapCase(value: 0.45, target: 0.5, range: 0...1, expected: 0.45),
    SliderSnapCase(value: 197, target: 190, range: 120...320, expected: 190),
    SliderSnapCase(value: 199, target: 190, range: 120...320, expected: 199),
    SliderSnapCase(value: 2, target: 0, range: 0...120, expected: 0),
    SliderSnapCase(value: 10, target: 0, range: 0...120, expected: 10),
    SliderSnapCase(value: 0.51, target: nil, range: 0...1, expected: 0.51),
    SliderSnapCase(value: 1, target: 1, range: 1...1, expected: 1),
])
func sliderSnapTakesAValueWithinTheThresholdOfTheRangeToTheDefault(_ snap: SliderSnapCase) {
    #expect(SliderSnap.value(snap.value, default: snap.target, in: snap.range, threshold: 0.04) == snap.expected)
}

@Test(arguments: [
    SliderSnapStepCase(from: 0.004, to: 0.01, target: 0.008, expected: 0.008),
    SliderSnapStepCase(from: 0.012, to: 0.0, target: 0.008, expected: 0.008),
    SliderSnapStepCase(from: 0.5, to: 0.6, target: 0.5, expected: 0.6),
    SliderSnapStepCase(from: 0.5, to: 0.4, target: 0.5, expected: 0.4),
    SliderSnapStepCase(from: 0.2, to: 0.3, target: 0.5, expected: 0.3),
    SliderSnapStepCase(from: 0.4, to: 0.5, target: 0.5, expected: 0.5),
    SliderSnapStepCase(from: 0.2, to: 0.3, target: nil, expected: 0.3),
])
func sliderSnapStepStopsOnlyOnADefaultItWouldPass(_ step: SliderSnapStepCase) {
    #expect(SliderSnap.stepping(from: step.from, to: step.to, default: step.target) == step.expected)
}
