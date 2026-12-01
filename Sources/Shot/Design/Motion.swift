import AppKit
import QuartzCore
import ShotCore
import SwiftUI

@MainActor
enum Motion {
    static var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    static func animation(_ moment: Moment, reduceMotion: Bool = reduced) -> Animation? {
        if reduceMotion {
            return moment.reduced == .fade ? fade : nil
        }
        return switch moment {
        case .press, .countdownRing: .linear(duration: moment.duration)
        case .panelArrive: .spring(duration: moment.duration, bounce: 0.25)
        case .recordingPulse: .easeOut(duration: moment.duration).repeatForever(autoreverses: false)
        case .viewfinderSnap, .tick, .markLand, .countdownFlip, .clickRing, .stackCover: .easeOut(duration: moment.duration)
        case .stackFan: .spring(duration: moment.duration, bounce: 0.32)
        case .stackFold: .spring(duration: moment.duration, bounce: 0.15)
        case .gridShuffle: .spring(duration: moment.duration, bounce: 0.3)
        case .selectionSlide: .spring(duration: moment.duration, bounce: 0.15)
        }
    }

    static let fade = Animation.easeOut(duration: Moment.reducedFade)

    static var arrive: Animation { animation(.panelArrive) ?? fade }
    static var leave: Animation { reduced ? fade : .spring(duration: Moment.panelArrive.duration, bounce: 0) }

    static let arriveCurve = CAMediaTimingFunction(controlPoints: 0.34, 1.4, 0.64, 1)
}
