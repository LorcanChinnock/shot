import CoreGraphics
import Foundation

public enum BoxShape: String, CaseIterable, Codable, Sendable {
    case rectangle, ellipse, triangle, diamond, star

    public static let spotlightShapes: [BoxShape] = [.rectangle, .ellipse]

    public init(from decoder: Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        guard let shape = name == "rounded" ? .rectangle : BoxShape(rawValue: name) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown shape \(name)"))
        }
        self = shape
    }

    public var symbol: String {
        switch self {
        case .rectangle: "rectangle"
        case .ellipse: "circle"
        case .triangle: "triangle"
        case .diamond: "diamond"
        case .star: "star"
        }
    }

    public var hasCorners: Bool { self != .ellipse }

    public func path(in rect: CGRect, cornerRadius: CGFloat? = nil) -> CGPath {
        switch self {
        case .rectangle:
            let radius = clampedRadius(cornerRadius, in: rect)
            return radius > 0 ? CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil) : CGPath(rect: rect, transform: nil)
        case .ellipse:
            return CGPath(ellipseIn: rect, transform: nil)
        case .triangle, .diamond, .star:
            let corners = vertices(in: rect)
            return Self.polygon(corners.points, rounding: clampedRadius(cornerRadius, in: rect), roundedIndices: corners.rounded)
        }
    }

    public func vertices(in rect: CGRect) -> (points: [CGPoint], rounded: Set<Int>) {
        switch self {
        case .rectangle:
            return ([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)], [0, 1, 2, 3])
        case .ellipse:
            return ([], [])
        case .triangle:
            return ([CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)], [0, 1, 2])
        case .diamond:
            return ([CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.midY), CGPoint(x: rect.midX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.midY)], [0, 1, 2, 3])
        case .star:
            let angles = (0..<10).map { -CGFloat.pi / 2 + CGFloat($0) * .pi / 5 }
            let unit = angles.enumerated().map { index, angle in
                let radius: CGFloat = index.isMultiple(of: 2) ? 1 : 0.4
                return CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
            }
            let minX = unit.map(\.x).min()!, maxX = unit.map(\.x).max()!
            let minY = unit.map(\.y).min()!, maxY = unit.map(\.y).max()!
            let points = unit.map {
                CGPoint(x: rect.minX + ($0.x - minX) / (maxX - minX) * rect.width, y: rect.minY + ($0.y - minY) / (maxY - minY) * rect.height)
            }
            return (points, Set(stride(from: 0, to: 10, by: 2)))
        }
    }

    public func clampedRadius(_ radius: CGFloat?, in rect: CGRect) -> CGFloat {
        guard hasCorners else {
            return 0
        }
        return min(max(radius ?? 0, 0), maxRadius(in: rect))
    }

    public func maxRadius(in rect: CGRect) -> CGFloat {
        if self == .rectangle {
            return max(0, min(rect.width, rect.height) / 2)
        }
        let (points, rounded) = vertices(in: rect)
        let count = points.count
        var use = [CGFloat](repeating: 0, count: count)
        for index in rounded {
            let before = (index + count - 1) % count
            let tangent = Self.tangentPerRadius(at: points[index], from: points[before], to: points[(index + 1) % count])
            use[before] += tangent
            use[index] += tangent
        }
        let limits = points.indices.compactMap { edge -> CGFloat? in
            let next = points[(edge + 1) % count]
            return use[edge] > 0 ? hypot(next.x - points[edge].x, next.y - points[edge].y) / use[edge] : nil
        }
        return limits.min() ?? 0
    }

    private static func tangentPerRadius(at point: CGPoint, from previous: CGPoint, to next: CGPoint) -> CGFloat {
        let a = CGPoint(x: previous.x - point.x, y: previous.y - point.y), b = CGPoint(x: next.x - point.x, y: next.y - point.y)
        let lengths = hypot(a.x, a.y) * hypot(b.x, b.y)
        guard lengths > 0 else {
            return 0
        }
        let half = acos(min(max((a.x * b.x + a.y * b.y) / lengths, -1), 1)) / 2
        return half > 0 && half < .pi / 2 ? 1 / tan(half) : 0
    }

    public static func cornerRadius(_ radius: CGFloat?, in rect: CGRect) -> CGFloat {
        BoxShape.rectangle.clampedRadius(radius, in: rect)
    }

    private static func polygon(_ points: [CGPoint], rounding radius: CGFloat, roundedIndices: Set<Int>) -> CGPath {
        let path = CGMutablePath()
        let count = points.count
        guard radius > 0, !roundedIndices.isEmpty else {
            path.addLines(between: points)
            path.closeSubpath()
            return path
        }
        for index in 0..<count {
            let next = points[(index + 1) % count]
            if roundedIndices.contains(index) {
                if index == 0 {
                    let corner = points[0], before = points[count - 1]
                    let distance = hypot(before.x - corner.x, before.y - corner.y)
                    let along = radius * tangentPerRadius(at: corner, from: before, to: next)
                    path.move(to: CGPoint(x: corner.x + (before.x - corner.x) / distance * along, y: corner.y + (before.y - corner.y) / distance * along))
                }
                path.addArc(tangent1End: points[index], tangent2End: next, radius: radius)
            } else if index == 0 {
                path.move(to: points[0])
            } else {
                path.addLine(to: points[index])
            }
        }
        path.closeSubpath()
        return path
    }
}

public enum ShapeFinish: CaseIterable, Sendable {
    case outline, filled

    public var title: String {
        switch self {
        case .outline: String(localized: "Outline")
        case .filled: String(localized: "Filled")
        }
    }
}

public enum Redaction: String, CaseIterable, Codable, Sendable {
    case blur, pixelate

    public static let amounts: ClosedRange<CGFloat> = 0.004...0.016
    public static let defaultAmount: CGFloat = 0.008
    public static let minimumSize: CGFloat = 6

    public static func clamped(_ amount: CGFloat) -> CGFloat {
        min(max(amount, amounts.lowerBound), amounts.upperBound)
    }

    public static func size(amount: CGFloat, imageLength: CGFloat) -> CGFloat {
        max(minimumSize, amount * imageLength)
    }
}

public enum PenLine: String, CaseIterable, Codable, Sendable {
    case smooth, asDrawn
}

public enum TextAlign: String, CaseIterable, Codable, Sendable {
    case left, center, right

    public var symbol: String {
        switch self {
        case .left: "text.alignleft"
        case .center: "text.aligncenter"
        case .right: "text.alignright"
        }
    }

    public func offset(of line: CoreTextLine, in width: CGFloat) -> CGFloat {
        let visible = line.width - line.trailingWhitespaceWidth
        return (width - visible) * fraction
    }

    public var fraction: CGFloat {
        switch self {
        case .left: 0
        case .center: 0.5
        case .right: 1
        }
    }
}

public enum VerticalTextAlign: String, CaseIterable, Codable, Sendable {
    case top, middle, bottom

    public var symbol: String {
        switch self {
        case .top: "align.vertical.top"
        case .middle: "align.vertical.center"
        case .bottom: "align.vertical.bottom"
        }
    }

    public var fraction: CGFloat {
        switch self {
        case .top: 0
        case .middle: 0.5
        case .bottom: 1
        }
    }
}

public struct SpotlightStyle: Equatable, Hashable, Codable, Sendable {
    public enum Effect: String, CaseIterable, Codable, Sendable {
        case darken, blur
    }

    public static let strengths: ClosedRange<Double> = 0.1...0.9
    public static let defaultStrength = 0.5
    public static let defaultSoftEdge = 0.0
    static let legacyPresetStrengths: [Double: Double] = [0: 0.3, 1: 0.5, 2: 0.7]

    public var shape: BoxShape
    public var effect: Effect
    public var strength: Double
    public var softEdge: Double

    public init(shape: BoxShape = .rectangle, effect: Effect = .darken, strength: Double = defaultStrength, softEdge: Double = defaultSoftEdge) {
        self.shape = shape
        self.effect = effect
        self.strength = strength
        self.softEdge = softEdge
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shape = try container.decode(BoxShape.self, forKey: .shape)
        effect = try container.decode(Effect.self, forKey: .effect)
        let stored = try container.decode(Double.self, forKey: .strength)
        strength = Self.legacyPresetStrengths[stored] ?? stored
        softEdge = try container.decodeIfPresent(Double.self, forKey: .softEdge) ?? 0
    }

    public func softEdgeRadius(in rect: CGRect) -> CGFloat {
        softEdge * 0.2 * min(rect.width, rect.height)
    }

    public var dimAlpha: CGFloat { strength }

    public func blurRadius(forImageLength length: CGFloat) -> CGFloat {
        max(4, length * 0.008 * pow(2, (strength - 0.5) / 0.2))
    }
}

extension BoxShape {
    public var title: String {
        switch self {
        case .rectangle: String(localized: "Rectangle")
        case .ellipse: String(localized: "Ellipse")
        case .triangle: String(localized: "Triangle")
        case .diamond: String(localized: "Diamond")
        case .star: String(localized: "Star")
        }
    }
}

extension Redaction {
    public var title: String {
        switch self {
        case .blur: String(localized: "Blur")
        case .pixelate: String(localized: "Pixelate")
        }
    }
}

extension PenLine {
    public var title: String {
        switch self {
        case .smooth: String(localized: "Smooth")
        case .asDrawn: String(localized: "As drawn")
        }
    }
}

extension TextAlign {
    public var title: String {
        switch self {
        case .left: String(localized: "Align Left")
        case .center: String(localized: "Align Centre")
        case .right: String(localized: "Align Right")
        }
    }
}

extension VerticalTextAlign {
    public var title: String {
        switch self {
        case .top: String(localized: "Align Top")
        case .middle: String(localized: "Align Middle")
        case .bottom: String(localized: "Align Bottom")
        }
    }
}

extension SpotlightStyle.Effect {
    public var title: String {
        switch self {
        case .darken: String(localized: "Darken")
        case .blur: String(localized: "Blur")
        }
    }
}
