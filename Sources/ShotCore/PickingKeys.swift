import Foundation

public struct PickingKey: Equatable, Sendable {
    public let key: String
    public let label: String
}

extension PickingKey {
    public static var all: [PickingKey] {
        let targets = CaptureTarget.allCases.map(\.title).joined(separator: " · ")
        let delays = CaptureDelay.choices.filter { $0 > 0 }.map(String.init).joined(separator: ", ")
        let ratios = AspectRatio.allCases.filter { $0 != .free }.map(\.label).joined(separator: ", ")
        return [
            PickingKey(key: "Tab", label: targets),
            PickingKey(key: "V", label: String(localized: "Switch between screenshot and record")),
            PickingKey(key: "B", label: String(localized: "Leave out browser toolbars")),
            PickingKey(key: "W", label: String(localized: "Window shadow")),
            PickingKey(key: "D", label: String(localized: "Delay \(delays) s")),
            PickingKey(key: "S", label: String(localized: "Scrolling capture")),
            PickingKey(key: "R", label: String(localized: "Ratio \(ratios)")),
            PickingKey(key: "M", label: String(localized: "Magnifier")),
            PickingKey(key: "C", label: String(localized: "Crosshair")),
            PickingKey(key: "I", label: String(localized: "Size label")),
            PickingKey(key: "⌥", label: String(localized: "Adjust before recording")),
            PickingKey(key: "Esc", label: String(localized: "Cancel")),
        ]
    }
}

extension ShotAction {
    public var symbol: String {
        switch self {
        case .screenshot: "viewfinder"
        case .record: "record.circle"
        case .pickColor: "eyedropper"
        case .copyPath: "doc.on.clipboard"
        }
    }
}
