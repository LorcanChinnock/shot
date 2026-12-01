import Foundation

public enum PinOpacity {
    public static let full = 1.0
    public static let minimum = 0.2
    public static let step = 0.1

    private static let stepRoundingTolerance = 1e-6

    public static var range: ClosedRange<Double> { minimum...full }

    public static func clamped(_ value: Double) -> Double {
        guard value.isFinite else {
            return full
        }
        return min(max(value, minimum), full)
    }

    public static func percent(_ value: Double) -> Int {
        Int((clamped(value) * 100).rounded())
    }

    public static func stepped(_ value: Double, up: Bool) -> Double {
        let steps = clamped(value) / step
        let next = up ? (steps + stepRoundingTolerance).rounded(.down) + 1 : (steps - stepRoundingTolerance).rounded(.up) - 1
        return clamped((next * step * 100).rounded() / 100)
    }
}
