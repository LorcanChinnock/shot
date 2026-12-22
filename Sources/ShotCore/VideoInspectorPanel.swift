import Foundation

public enum VideoSidePanel: String, Equatable, Sendable {
    case inspector, export

    public static func toggling(_ panel: VideoSidePanel, from current: VideoSidePanel?) -> VideoSidePanel? {
        current == panel ? nil : panel
    }
}

public enum VideoInspectorPanel {
    public enum Selection: Equatable, Sendable {
        case clip
        case annotation
        case sound
    }

    public enum Section: Hashable, Sendable {
        case frame
        case properties
        case keyframes
        case animations
        case style
        case crop
    }

    public static func sections(selection: Selection?, hasKeyframes: Bool, animates: Bool, canStyle: Bool) -> [Section] {
        guard let selection else {
            return [.frame]
        }
        var sections: [Section] = [.properties]
        if hasKeyframes {
            sections.append(.keyframes)
        }
        guard selection != .sound else {
            return sections
        }
        if animates {
            sections.append(.animations)
        }
        if canStyle {
            sections.append(.style)
        }
        if selection == .clip {
            sections.append(.crop)
        }
        return sections
    }

    public static func sliderRange(_ property: AnimatedProperty) -> ClosedRange<Double>? {
        switch property {
        case .position: nil
        case .scale: PropertyValues.scaleDoublings
        case .rotation: -180...180
        case .opacity, .reveal: 0...1
        case .volume: 0...2
        }
    }

    public static func sliderValue(_ property: AnimatedProperty, of values: PropertyValues) -> Double {
        guard let range = sliderRange(property) else {
            return 0
        }
        let raw: Double = switch property {
        case .position: 0
        case .scale: log2(max(values.scale, .leastNonzeroMagnitude))
        case .rotation: values.rotation * 180 / .pi
        case .opacity: values.opacity
        case .volume: values.volume
        case .reveal: values.reveal
        }
        return min(max(raw, range.lowerBound), range.upperBound)
    }

    public static func sliderDefault(_ property: AnimatedProperty) -> Double {
        sliderValue(property, of: PropertyValues())
    }

    public static func setting(_ property: AnimatedProperty, slider: Double, in values: PropertyValues) -> PropertyValues {
        var changed = values
        switch property {
        case .position: break
        case .scale: changed.scale = exp2(slider)
        case .rotation: changed.rotation = slider * .pi / 180
        case .opacity: changed.opacity = slider
        case .volume: changed.volume = slider
        case .reveal: changed.reveal = slider
        }
        return changed
    }

    public static func label(_ property: AnimatedProperty, of values: PropertyValues) -> String {
        switch property {
        case .position: "\(whole(values.position.width)), \(whole(values.position.height))"
        case .scale: String(format: "%.2f×", values.scale)
        case .rotation: "\(whole(values.rotation * 180 / .pi))°"
        case .opacity: percent(values.opacity)
        case .volume: percent(values.volume)
        case .reveal: percent(values.reveal)
        }
    }

    public static func lengthLabel(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .narrow, fractionalPart: .show(length: 1)))
    }

    public static func dropLabel(_ drop: Double) -> String {
        percent(drop)
    }

    private static func percent(_ value: Double) -> String {
        "\(whole(value * 100))%"
    }

    private static func whole(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        return rounded < 0 ? "−\(-rounded)" : "\(rounded)"
    }
}
