import Foundation

public enum CountdownRing {
    public static func fraction(remaining: Int, of total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(max(Double(remaining) / Double(total), 0), 1)
    }

    public static func target(remaining: Int, of total: Int) -> Double {
        fraction(remaining: remaining - 1, of: total)
    }
}
