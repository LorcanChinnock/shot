import Foundation

public enum SliderStep {
    private static let markRoundingTolerance = 1e-9

    public static func value(_ value: Double, up: Bool, fraction: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0, fraction > 0 else {
            return range.lowerBound
        }
        let position = (min(max(value, range.lowerBound), range.upperBound) - range.lowerBound) / span / fraction
        let mark = up ? (position + markRoundingTolerance).rounded(.down) + 1 : (position - markRoundingTolerance).rounded(.up) - 1
        return min(max(range.lowerBound + mark * fraction * span, range.lowerBound), range.upperBound)
    }
}
