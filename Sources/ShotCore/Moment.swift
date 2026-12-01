import Foundation

public enum Moment: CaseIterable, Sendable {
    case press
    case viewfinderSnap
    case tick
    case markLand
    case panelArrive
    case countdownFlip
    case countdownRing
    case recordingPulse
    case clickRing
    case stackFan
    case stackFold
    case stackCover
    case gridShuffle
    case selectionSlide

    public enum Reduced: Sendable {
        case fade
        case none
    }

    public static let reducedFade: TimeInterval = 0.12

    public var duration: TimeInterval {
        switch self {
        case .press: 0.08
        case .viewfinderSnap: 0.18
        case .tick: 0.24
        case .markLand: 0.2
        case .panelArrive: 0.24
        case .countdownFlip: 0.16
        case .countdownRing: 1
        case .recordingPulse: 1.6
        case .clickRing: 0.24
        case .stackFan: 0.28
        case .stackFold: 0.22
        case .stackCover: 0.12
        case .gridShuffle: 0.26
        case .selectionSlide: 0.2
        }
    }

    public var isAmbient: Bool {
        switch self {
        case .countdownRing, .recordingPulse: true
        case .press, .viewfinderSnap, .tick, .markLand, .panelArrive, .countdownFlip, .clickRing, .stackFan, .stackFold, .stackCover, .gridShuffle, .selectionSlide: false
        }
    }

    public var reduced: Reduced {
        switch self {
        case .viewfinderSnap, .tick, .panelArrive, .stackCover: .fade
        case .press, .markLand, .countdownFlip, .countdownRing, .recordingPulse, .clickRing, .stackFan, .stackFold, .gridShuffle, .selectionSlide: .none
        }
    }

    public static func popScale(_ progress: Double) -> Double {
        let t = min(max(progress, 0), 1)
        let peak = 1.22
        let turn = 0.6
        let startScale = 0.05
        if t < turn {
            let u = t / turn
            return startScale + (peak - startScale) * (1 - (1 - u) * (1 - u))
        }
        let u = (t - turn) / (1 - turn)
        return peak - (peak - 1) * (u * u * (3 - 2 * u))
    }

    public static func slide(_ progress: Double) -> Double {
        guard progress > 0 else {
            return 0
        }
        guard progress < 1 else {
            return 1
        }
        let back = 0.6
        let u = progress - 1
        return 1 + (back + 1) * u * u * u + back * u * u
    }

    public static func flip(_ progress: Double) -> (showsPrevious: Bool, height: Double) {
        let t = min(max(progress, 0), 1)
        return t < 0.5 ? (true, 1 - t * 2) : (false, t * 2 - 1)
    }

    public static func pulse(_ phase: Double) -> (spread: Double, opacity: Double) {
        let t = phase - phase.rounded(.down)
        guard t < 0.6 else {
            return (1, 0)
        }
        let u = t / 0.6
        return (1 - (1 - u) * (1 - u), 0.5 * (1 - u))
    }
}
