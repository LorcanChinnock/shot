import CoreGraphics
import Foundation

public enum AspectRatio: CaseIterable, Sendable {
    case free, square, fourThree, threeTwo, sixteenNine

    public var value: CGFloat? {
        switch self {
        case .free: nil
        case .square: 1
        case .fourThree: 4.0 / 3
        case .threeTwo: 3.0 / 2
        case .sixteenNine: 16.0 / 9
        }
    }

    public func next(backward: Bool = false) -> AspectRatio {
        let all = Self.allCases
        let index = all.firstIndex(of: self)! + (backward ? all.count - 1 : 1)
        return all[index % all.count]
    }
}

extension AspectRatio {
    public var label: String {
        switch self {
        case .free: String(localized: "Free")
        case .square: "1:1"
        case .fourThree: "4:3"
        case .threeTwo: "3:2"
        case .sixteenNine: "16:9"
        }
    }

    public func label(portrait: Bool) -> String {
        portrait ? label.split(separator: ":").reversed().joined(separator: ":") : label
    }
}

public struct AreaShape: Equatable, Sendable {
    public var ratio: AspectRatio
    public var portrait: Bool

    public init(ratio: AspectRatio = .free, portrait: Bool = false) {
        self.ratio = ratio
        self.portrait = portrait
    }

    public var widthOverHeight: CGFloat? {
        ratio.value.map { portrait ? 1 / $0 : $0 }
    }

    public var label: String {
        ratio.label(portrait: portrait && turns)
    }

    public var turns: Bool {
        ratio != .free && ratio != .square
    }

    public mutating func turn() {
        if turns {
            portrait.toggle()
        }
    }
}
