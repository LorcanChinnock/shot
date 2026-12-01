import Foundation

public enum SliderSnap {
    public static func value(_ value: Double, default target: Double?, in range: ClosedRange<Double>, threshold: Double) -> Double {
        let span = range.upperBound - range.lowerBound
        guard let target, span > 0, abs(value - target) <= threshold * span else {
            return value
        }
        return target
    }

    public static func stepping(from: Double, to: Double, default target: Double?) -> Double {
        guard let target, min(from, to) < target, target < max(from, to) else {
            return to
        }
        return target
    }
}
