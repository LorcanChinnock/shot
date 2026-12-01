import Foundation

public enum AudioLevel {
    public static let floor: Float = -50

    public static func rms(_ samples: some Collection<Float>) -> Float {
        guard !samples.isEmpty else {
            return 0
        }
        return (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
    }

    public static func meter(rms: Float) -> Double {
        guard rms > 0 else {
            return 0
        }
        let decibels = 20 * log10(rms)
        return Double(min(max((decibels - floor) / -floor, 0), 1))
    }
}
