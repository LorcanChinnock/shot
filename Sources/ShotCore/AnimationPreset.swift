import Foundation

public enum AnimationPreset: String, CaseIterable, Sendable {
    case fadeIn, fadeOut, pop, slideIn, drawOn

    public var needsStroke: Bool { self == .drawOn }

    public var playsAtEnd: Bool { self == .fadeOut }
}

extension AnimationPreset {
    public var title: String {
        switch self {
        case .fadeIn: String(localized: "Fade In")
        case .fadeOut: String(localized: "Fade Out")
        case .pop: String(localized: "Pop")
        case .slideIn: String(localized: "Slide In")
        case .drawOn: String(localized: "Draw On")
        }
    }
}
