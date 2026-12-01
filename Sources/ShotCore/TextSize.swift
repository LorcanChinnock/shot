import Foundation

public enum TextSize: String, CaseIterable, Sendable {
    case standard, large, larger

    public var scale: Double {
        switch self {
        case .standard: 1
        case .large: 1.15
        case .larger: 1.3
        }
    }

    public func points(_ size: Double) -> Double {
        (size * scale * 2).rounded() / 2
    }
}
