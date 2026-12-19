import Foundation
import Testing
@testable import ShotCore

struct SliderStepCase: Sendable {
    var value: Double
    var up: Bool
    var fraction: Double
    var range: ClosedRange<Double>
    var expected: Double
}

@Test(arguments: [
    SliderStepCase(value: 0.44, up: true, fraction: 0.01, range: 0...1, expected: 0.45),
    SliderStepCase(value: 0.44, up: false, fraction: 0.01, range: 0...1, expected: 0.43),
    SliderStepCase(value: 0.437, up: true, fraction: 0.01, range: 0...1, expected: 0.44),
    SliderStepCase(value: 0.437, up: false, fraction: 0.01, range: 0...1, expected: 0.43),
    SliderStepCase(value: 4, up: true, fraction: 0.1, range: 2...22, expected: 6),
    SliderStepCase(value: 5, up: false, fraction: 0.1, range: 2...22, expected: 4),
    SliderStepCase(value: 1, up: true, fraction: 0.01, range: 0...1, expected: 1),
    SliderStepCase(value: 0.995, up: true, fraction: 0.01, range: 0...1, expected: 1),
    SliderStepCase(value: 0, up: false, fraction: 0.1, range: 0...1, expected: 0),
    SliderStepCase(value: -3, up: true, fraction: 0.1, range: 0...1, expected: 0.1),
])
func sliderStepMovesToTheNextMarkOfTheRangeAndStopsAtTheEnds(_ step: SliderStepCase) {
    #expect(abs(SliderStep.value(step.value, up: step.up, fraction: step.fraction, in: step.range) - step.expected) < 1e-9)
}

@Test func sliderStepRepeatedStaysOnWholePercentages() {
    var value = 0.0
    for _ in 0..<37 {
        value = SliderStep.value(value, up: true, fraction: 0.01, in: 0...1)
    }
    #expect(abs(value - 0.37) < 1e-9)
    for _ in 0..<200 {
        value = SliderStep.value(value, up: true, fraction: 0.01, in: 0...1)
    }
    #expect(value == 1)
}
