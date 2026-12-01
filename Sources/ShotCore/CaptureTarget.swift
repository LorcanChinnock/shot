import Foundation

public enum CaptureTarget: String, CaseIterable, Sendable {
    case area, window, screen

    public func next(backward: Bool = false) -> CaptureTarget {
        let all = Self.allCases
        let index = all.firstIndex(of: self)! + (backward ? all.count - 1 : 1)
        return all[index % all.count]
    }

    public var title: String {
        switch self {
        case .area: String(localized: "Area")
        case .window: String(localized: "Window")
        case .screen: String(localized: "Full Screen")
        }
    }
}

public enum CaptureDelay {
    public static let choices = [0] + ScreenshotTimer.delays

    public static func next(after seconds: Int) -> Int {
        let index = choices.firstIndex(of: seconds) ?? 0
        return choices[(index + 1) % choices.count]
    }

    public static func label(_ seconds: Int) -> String {
        seconds == 0 ? String(localized: "Off") : String(localized: "\(seconds) s")
    }
}
