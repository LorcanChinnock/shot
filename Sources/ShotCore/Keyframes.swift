import CoreGraphics
import Foundation

public enum Easing: String, Codable, CaseIterable, Sendable {
    case linear, easeIn, easeOut, easeInOut, spring

    public func progress(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        switch self {
        case .linear:
            return t
        case .easeIn:
            return t * t
        case .easeOut:
            return 1 - (1 - t) * (1 - t)
        case .easeInOut:
            return t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
        case .spring:
            let raw = { (x: Double) in 1 - exp(-6 * x) * cos(3 * .pi * x) }
            return raw(t) / raw(1)
        }
    }
}

public protocol Interpolatable {
    static func interpolate(_ from: Self, _ to: Self, _ fraction: Double) -> Self
}

extension Double: Interpolatable {
    public static func interpolate(_ from: Double, _ to: Double, _ fraction: Double) -> Double {
        from + (to - from) * fraction
    }
}

extension CGSize: Interpolatable {
    public static func interpolate(_ from: CGSize, _ to: CGSize, _ fraction: Double) -> CGSize {
        CGSize(width: Double.interpolate(from.width, to.width, fraction), height: Double.interpolate(from.height, to.height, fraction))
    }
}

public struct Keyframe<Value: Interpolatable & Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var time: Double
    public var value: Value
    public var easing: Easing

    public init(time: Double, value: Value, easing: Easing = .linear) {
        self.time = time
        self.value = value
        self.easing = easing
    }
}

public enum Keyframes {
    public static let tolerance = 1.0 / 600

    public static func value<V>(_ keyframes: [Keyframe<V>], at time: Double, base: V) -> V {
        guard let first = keyframes.first, let last = keyframes.last else {
            return base
        }
        if time <= first.time {
            return first.value
        }
        if time >= last.time {
            return last.value
        }
        let index = keyframes.lastIndex { $0.time <= time } ?? 0
        let from = keyframes[index], to = keyframes[index + 1]
        let fraction = (time - from.time) / (to.time - from.time)
        return V.interpolate(from.value, to.value, from.easing.progress(fraction))
    }

    public static func index<V>(of keyframes: [Keyframe<V>], at time: Double) -> Int? {
        keyframes.firstIndex { abs($0.time - time) <= tolerance }
    }

    public static func setting<V>(_ keyframes: [Keyframe<V>], at time: Double, to value: V) -> [Keyframe<V>] {
        var result = keyframes
        if let existing = index(of: result, at: time) {
            result[existing].value = value
        } else {
            result.append(Keyframe(time: time, value: value))
            result.sort { $0.time < $1.time }
        }
        return result
    }

    public static func removing<V>(_ keyframes: [Keyframe<V>], at time: Double) -> [Keyframe<V>] {
        keyframes.filter { abs($0.time - time) > tolerance }
    }

    public static func shifted<V>(_ keyframes: [Keyframe<V>], by delta: Double) -> [Keyframe<V>] {
        keyframes.map { Keyframe(time: $0.time + delta, value: $0.value, easing: $0.easing) }
    }

    public static func scaled<V>(_ keyframes: [Keyframe<V>], by factor: Double) -> [Keyframe<V>] {
        keyframes.map { Keyframe(time: $0.time * factor, value: $0.value, easing: $0.easing) }
    }

    public static func remapped<V>(_ keyframes: [Keyframe<V>], _ transform: (Double) -> Double) -> [Keyframe<V>] {
        keyframes.map { Keyframe(time: transform($0.time), value: $0.value, easing: $0.easing) }
    }

    public static func splitting<V>(_ keyframes: [Keyframe<V>], at time: Double) -> (before: [Keyframe<V>], after: [Keyframe<V>]) {
        guard !keyframes.isEmpty else {
            return ([], [])
        }
        let held = value(keyframes, at: time, base: keyframes[0].value)
        let easing = keyframes.last { $0.time < time }?.easing ?? .linear
        var before = keyframes.filter { $0.time < time - tolerance }
        var after = keyframes.filter { $0.time > time + tolerance }.map { Keyframe(time: $0.time - time, value: $0.value, easing: $0.easing) }
        before.append(Keyframe(time: time, value: held, easing: easing))
        after.insert(Keyframe(time: 0, value: held, easing: easing), at: 0)
        return (before, after)
    }

    public static func cuttingOut<V>(_ keyframes: [Keyframe<V>], _ range: Range<Double>) -> [Keyframe<V>] {
        guard !keyframes.isEmpty else {
            return []
        }
        let before = splitting(keyframes, at: range.lowerBound).before.dropLast()
        let after = splitting(keyframes, at: range.upperBound).after
        return before + shifted(after, by: range.lowerBound)
    }

    public static func settingEasing<V>(_ keyframes: [Keyframe<V>], _ easing: Easing, at time: Double) -> [Keyframe<V>] {
        var result = keyframes
        if let index = index(of: result, at: time) {
            result[index].easing = easing
        }
        return result
    }

    public static func moving<V>(_ keyframes: [Keyframe<V>], from time: Double, to new: Double) -> [Keyframe<V>] {
        guard let index = index(of: keyframes, at: time) else {
            return keyframes
        }
        var result = keyframes
        var moved = result.remove(at: index)
        result = removing(result, at: new)
        moved.time = new
        result.append(moved)
        result.sort { $0.time < $1.time }
        return result
    }
}

public enum AnimatedProperty: String, Codable, CaseIterable, Sendable {
    case position, scale, rotation, opacity, volume
    case reveal
}

public struct PropertyValues: Equatable, Sendable {
    public var position: CGSize
    public var scale: Double
    public var rotation: Double
    public var opacity: Double
    public var volume: Double
    public var reveal: Double

    public static let scaleRange = 0.05...20
    public static let scaleDoublings = log2(scaleRange.lowerBound)...log2(scaleRange.upperBound)

    public init(position: CGSize = .zero, scale: Double = 1, rotation: Double = 0, opacity: Double = 1, volume: Double = 1, reveal: Double = 1) {
        self.position = position
        self.scale = scale
        self.rotation = rotation
        self.opacity = opacity
        self.volume = volume
        self.reveal = reveal
    }

    public var isDefault: Bool {
        let plain = PropertyValues()
        return AnimatedProperty.allCases.allSatisfy { !self[$0].differs(from: plain[$0]) }
    }
}

public enum PropertyValue: Equatable, Sendable {
    case size(CGSize)
    case number(Double)

    public func differs(from other: PropertyValue) -> Bool {
        switch (self, other) {
        case let (.size(a), .size(b)): abs(a.width - b.width) > 1e-9 || abs(a.height - b.height) > 1e-9
        case let (.number(a), .number(b)): abs(a - b) > 1e-9
        case (.size, .number), (.number, .size): true
        }
    }
}

extension PropertyValues {
    public subscript(property: AnimatedProperty) -> PropertyValue {
        get {
            switch property {
            case .position: .size(position)
            case .scale: .number(scale)
            case .rotation: .number(rotation)
            case .opacity: .number(opacity)
            case .volume: .number(volume)
            case .reveal: .number(reveal)
            }
        }
        set {
            switch (property, newValue) {
            case let (.position, .size(value)): position = value
            case let (.scale, .number(value)): scale = value
            case let (.rotation, .number(value)): rotation = value
            case let (.opacity, .number(value)): opacity = value
            case let (.volume, .number(value)): volume = value
            case let (.reveal, .number(value)): reveal = value
            case (.position, .number), (.scale, .size), (.rotation, .size), (.opacity, .size), (.volume, .size), (.reveal, .size):
                assertionFailure("\(property) can't hold \(newValue)")
            }
        }
    }
}

public enum PropertyKeyframes: Equatable, Sendable {
    case size([Keyframe<CGSize>])
    case number([Keyframe<Double>])

    public var isEmpty: Bool {
        switch self {
        case let .size(keyframes): keyframes.isEmpty
        case let .number(keyframes): keyframes.isEmpty
        }
    }

    public var times: [Double] {
        switch self {
        case let .size(keyframes): keyframes.map(\.time)
        case let .number(keyframes): keyframes.map(\.time)
        }
    }

    public func hasKeyframe(at time: Double) -> Bool {
        switch self {
        case let .size(keyframes): Keyframes.index(of: keyframes, at: time) != nil
        case let .number(keyframes): Keyframes.index(of: keyframes, at: time) != nil
        }
    }

    public func easing(at time: Double) -> Easing? {
        switch self {
        case let .size(keyframes): Keyframes.index(of: keyframes, at: time).map { keyframes[$0].easing }
        case let .number(keyframes): Keyframes.index(of: keyframes, at: time).map { keyframes[$0].easing }
        }
    }

    public func value(at time: Double, base: PropertyValue) -> PropertyValue {
        switch (self, base) {
        case let (.size(keyframes), .size(base)): .size(Keyframes.value(keyframes, at: time, base: base))
        case let (.number(keyframes), .number(base)): .number(Keyframes.value(keyframes, at: time, base: base))
        case (.size, .number), (.number, .size): base
        }
    }

    public func setting(at time: Double, to value: PropertyValue) -> PropertyKeyframes {
        switch (self, value) {
        case let (.size(keyframes), .size(value)): .size(Keyframes.setting(keyframes, at: time, to: value))
        case let (.number(keyframes), .number(value)): .number(Keyframes.setting(keyframes, at: time, to: value))
        case (.size, .number), (.number, .size): self
        }
    }

    public func removing(at time: Double) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.removing(keyframes, at: time))
        case let .number(keyframes): .number(Keyframes.removing(keyframes, at: time))
        }
    }

    public func shifted(by delta: Double) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.shifted(keyframes, by: delta))
        case let .number(keyframes): .number(Keyframes.shifted(keyframes, by: delta))
        }
    }

    public func cuttingOut(_ range: Range<Double>) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.cuttingOut(keyframes, range))
        case let .number(keyframes): .number(Keyframes.cuttingOut(keyframes, range))
        }
    }

    public func remapped(_ transform: (Double) -> Double) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.remapped(keyframes, transform))
        case let .number(keyframes): .number(Keyframes.remapped(keyframes, transform))
        }
    }

    public func scaled(by factor: Double) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.scaled(keyframes, by: factor))
        case let .number(keyframes): .number(Keyframes.scaled(keyframes, by: factor))
        }
    }

    public func splitting(at time: Double) -> (before: PropertyKeyframes, after: PropertyKeyframes) {
        switch self {
        case let .size(keyframes):
            let (before, after) = Keyframes.splitting(keyframes, at: time)
            return (.size(before), .size(after))
        case let .number(keyframes):
            let (before, after) = Keyframes.splitting(keyframes, at: time)
            return (.number(before), .number(after))
        }
    }

    public func settingEasing(_ easing: Easing, at time: Double) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.settingEasing(keyframes, easing, at: time))
        case let .number(keyframes): .number(Keyframes.settingEasing(keyframes, easing, at: time))
        }
    }

    public func moving(from time: Double, to new: Double) -> PropertyKeyframes {
        switch self {
        case let .size(keyframes): .size(Keyframes.moving(keyframes, from: time, to: new))
        case let .number(keyframes): .number(Keyframes.moving(keyframes, from: time, to: new))
        }
    }
}

public struct ClipAnimation: Codable, Equatable, Sendable {
    public var position: [Keyframe<CGSize>] = []
    public var scale: [Keyframe<Double>] = []
    public var rotation: [Keyframe<Double>] = []
    public var opacity: [Keyframe<Double>] = []
    public var volume: [Keyframe<Double>] = []
    public var reveal: [Keyframe<Double>] = []

    public init() {}

    public subscript(property: AnimatedProperty) -> PropertyKeyframes {
        get {
            switch property {
            case .position: .size(position)
            case .scale: .number(scale)
            case .rotation: .number(rotation)
            case .opacity: .number(opacity)
            case .volume: .number(volume)
            case .reveal: .number(reveal)
            }
        }
        set {
            switch (property, newValue) {
            case let (.position, .size(keyframes)): position = keyframes
            case let (.scale, .number(keyframes)): scale = keyframes
            case let (.rotation, .number(keyframes)): rotation = keyframes
            case let (.opacity, .number(keyframes)): opacity = keyframes
            case let (.volume, .number(keyframes)): volume = keyframes
            case let (.reveal, .number(keyframes)): reveal = keyframes
            case (.position, .number), (.scale, .size), (.rotation, .size), (.opacity, .size), (.volume, .size), (.reveal, .size):
                assertionFailure("\(property) can't hold \(newValue)")
            }
        }
    }

    private func mapped(_ change: (PropertyKeyframes) -> PropertyKeyframes) -> ClipAnimation {
        var result = self
        for property in AnimatedProperty.allCases {
            result[property] = change(self[property])
        }
        return result
    }

    public var isEmpty: Bool {
        AnimatedProperty.allCases.allSatisfy { self[$0].isEmpty }
    }

    public var times: [Double] {
        let all = AnimatedProperty.allCases.flatMap { self[$0].times }.sorted()
        return all.reduce(into: []) { result, time in
            if result.last.map({ abs($0 - time) > Keyframes.tolerance }) ?? true {
                result.append(time)
            }
        }
    }

    public func hasKeyframes(_ property: AnimatedProperty) -> Bool {
        !self[property].isEmpty
    }

    public func hasKeyframe(_ property: AnimatedProperty, at time: Double) -> Bool {
        self[property].hasKeyframe(at: time)
    }

    public func values(at time: Double, base: PropertyValues) -> PropertyValues {
        var result = base
        for property in AnimatedProperty.allCases {
            result[property] = self[property].value(at: time, base: base[property])
        }
        return result
    }

    public func togglingKeyframe(_ property: AnimatedProperty, at time: Double, current: PropertyValues) -> ClipAnimation {
        var result = self
        if hasKeyframe(property, at: time) {
            result.remove(property, at: time)
        } else {
            result.set(property, at: time, to: current)
        }
        return result
    }

    public mutating func remove(_ property: AnimatedProperty, at time: Double) {
        self[property] = self[property].removing(at: time)
    }

    public func removingKeyframes(at time: Double) -> ClipAnimation {
        mapped { $0.removing(at: time) }
    }

    public mutating func set(_ property: AnimatedProperty, at time: Double, to values: PropertyValues) {
        self[property] = self[property].setting(at: time, to: values[property])
    }

    public func settingEasing(_ easing: Easing, at time: Double) -> ClipAnimation {
        mapped { $0.settingEasing(easing, at: time) }
    }

    public func easing(at time: Double) -> Easing? {
        AnimatedProperty.allCases.lazy.compactMap { self[$0].easing(at: time) }.first
    }

    public func movingKeyframes(from time: Double, to new: Double) -> ClipAnimation {
        mapped { $0.moving(from: time, to: new) }
    }

    public func shifted(by delta: Double) -> ClipAnimation {
        mapped { $0.shifted(by: delta) }
    }

    public func cuttingOut(_ range: Range<Double>) -> ClipAnimation {
        mapped { $0.cuttingOut(range) }
    }

    public func remapped(_ transform: (Double) -> Double) -> ClipAnimation {
        mapped { $0.remapped(transform) }
    }

    public func scaled(by factor: Double) -> ClipAnimation {
        mapped { $0.scaled(by: factor) }
    }

    public func splitting(at time: Double) -> (before: ClipAnimation, after: ClipAnimation) {
        var before = self, after = self
        for property in AnimatedProperty.allCases {
            (before[property], after[property]) = self[property].splitting(at: time)
        }
        return (before, after)
    }

    public func replacing(_ property: AnimatedProperty, with other: ClipAnimation) -> ClipAnimation {
        var result = self
        result[property] = other[property]
        return result
    }
}

extension Easing {
    public var title: String {
        switch self {
        case .linear: String(localized: "Linear")
        case .easeIn: String(localized: "Ease in")
        case .easeOut: String(localized: "Ease out")
        case .easeInOut: String(localized: "Ease in-out")
        case .spring: String(localized: "Spring")
        }
    }
}
