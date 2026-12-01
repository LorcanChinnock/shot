import CoreGraphics
import Foundation

public struct ObjectStyle: Equatable, Hashable, Sendable, Codable {
    public var shadow: Shadow?
    public var border: Border?

    public init(shadow: Shadow? = nil, border: Border? = nil) {
        self.shadow = shadow
        self.border = border
    }

    public var isEmpty: Bool { shadow == nil && border == nil }

    public func paintedRect(around rect: CGRect) -> CGRect {
        var painted = rect, silhouette = rect
        if let border {
            painted = painted.insetBy(dx: -border.width, dy: -border.width)
            if border.castsShadow {
                silhouette = painted
            }
        }
        if let shadow {
            let reach = shadow.reach
            painted = painted.union(CGRect(
                x: silhouette.minX - reach.side, y: silhouette.minY - reach.top,
                width: silhouette.width + reach.side * 2, height: silhouette.height + reach.top + reach.bottom
            ))
        }
        return painted
    }

    public func scaled(by factor: CGFloat) -> ObjectStyle {
        var scaled = self
        scaled.shadow?.elevation *= factor
        if let lineWidth = border?.lineWidth {
            scaled.border?.lineWidth = lineWidth * factor
        }
        return scaled
    }

    public func restricted(to kind: StyleKind, transparent: Bool) -> ObjectStyle {
        var style = self
        if let border, !kind.borders(transparent: transparent).contains(border.kind) {
            style.border = nil
        }
        return style
    }
}

public enum StyleKind: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable {
    case capture
    case image
    case mark
    case text

    public func borders(transparent: Bool) -> [Border.Kind] {
        switch self {
        case .capture, .image: transparent ? [.hairline, .solid, .outline] : [.hairline, .solid]
        case .text: [.outline]
        case .mark: []
        }
    }

    public var takesCorners: Bool {
        self == .capture || self == .image
    }

    public var defaultStyle: ObjectStyle { ObjectStyle() }

    public var defaultCornerRadius: CGFloat { 0 }

    public func isDefault(style: ObjectStyle, cornerRadius: CGFloat) -> Bool {
        style == defaultStyle && (!takesCorners || cornerRadius == defaultCornerRadius)
    }

    public var editorDefaultStyle: ObjectStyle {
        self == .image ? ObjectStyle(shadow: ShadowPreset.standard.shadow(scale: 1)) : defaultStyle
    }

    public func isEditorDefault(style: ObjectStyle, cornerRadius: CGFloat, scale: CGFloat) -> Bool {
        style == editorDefaultStyle.scaled(by: scale) && (!takesCorners || cornerRadius == defaultCornerRadius)
    }
}

public struct Shadow: Equatable, Hashable, Sendable, Codable {
    public enum Tint: String, Equatable, Hashable, Sendable, Codable {
        case ambient
        case object
    }

    public var elevation: CGFloat
    public var opacity: CGFloat
    public var tint: Tint
    public var isOffset: Bool

    public init(elevation: CGFloat, opacity: CGFloat, tint: Tint = .ambient, isOffset: Bool = true) {
        self.elevation = elevation
        self.opacity = opacity
        self.tint = tint
        self.isOffset = isOffset
    }

    public static let elevations: ClosedRange<CGFloat> = 1...48
    public static let opacities: ClosedRange<CGFloat> = 0.04...0.6

    public struct Layer: Equatable, Sendable {
        public var offset: CGFloat
        public var blur: CGFloat
    }

    public var layers: [Layer] {
        [elevation / 4, elevation / 2, elevation].map { distance in
            Layer(offset: isOffset ? distance : 0, blur: distance * 2)
        }
    }

    public var reach: (top: CGFloat, side: CGFloat, bottom: CGFloat) {
        let layers = layers
        return (
            max(0, layers.map { $0.blur - $0.offset }.max() ?? 0).rounded(.up),
            (layers.map(\.blur).max() ?? 0).rounded(.up),
            (layers.map { $0.blur + $0.offset }.max() ?? 0).rounded(.up)
        )
    }

    public func color(background: RGBA?, object: RGBA) -> RGBA {
        switch tint {
        case .object:
            return RGBA(object.r, object.g, object.b)
        case .ambient:
            guard let background else {
                return RGBA(0, 0, 0)
            }
            let grey = (background.r + background.g + background.b) / 3
            func shade(_ c: CGFloat) -> CGFloat { (c + grey) / 2 * 0.2 }
            return RGBA(shade(background.r), shade(background.g), shade(background.b))
        }
    }
}

public enum ShadowPreset: String, CaseIterable, Sendable {
    case soft, float, contact, glow

    public static let standard = ShadowPreset.soft

    public func shadow(scale: CGFloat) -> Shadow {
        switch self {
        case .soft: Shadow(elevation: 12 * scale, opacity: 0.1)
        case .float: Shadow(elevation: 32 * scale, opacity: 0.14)
        case .contact: Shadow(elevation: 3 * scale, opacity: 0.3)
        case .glow: Shadow(elevation: 10 * scale, opacity: 0.35, tint: .object, isOffset: false)
        }
    }

    public static func matching(_ shadow: Shadow, scale: CGFloat) -> ShadowPreset? {
        allCases.first { $0.shadow(scale: scale) == shadow }
    }
}

public struct Border: Equatable, Hashable, Sendable, Codable {
    public enum Kind: String, Equatable, Hashable, Sendable, Codable {
        case hairline
        case solid
        case outline
    }

    public var kind: Kind
    public var lineWidth: CGFloat?
    public var color: RGBA?

    public init(kind: Kind, lineWidth: CGFloat? = nil, color: RGBA? = nil) {
        self.kind = kind
        self.lineWidth = lineWidth
        self.color = color
    }

    public static let hairline = Border(kind: .hairline)

    public var width: CGFloat {
        switch kind {
        case .hairline: 1
        case .solid, .outline: lineWidth ?? 0
        }
    }

    public var paint: RGBA { color ?? RGBA(1, 1, 1) }

    public var castsShadow: Bool { kind != .hairline }

    public static func widths(_ kind: Kind, on target: StyleKind) -> [CGFloat] {
        switch (kind, target) {
        case (.hairline, _): []
        case (.solid, _): EditorStyle.presetWidths
        case (.outline, .text): EditorStyle.presetWidths.map { $0 / 2 }
        case (.outline, _): [4, 9, 15]
        }
    }

    public static func hairlineColor(edge: RGBA?) -> RGBA {
        guard let edge, edge.contrastingInk == RGBA(1, 1, 1) else {
            return RGBA(0, 0, 0, 0.12)
        }
        return RGBA(1, 1, 1, 0.14)
    }
}

public enum StyleTarget: Equatable, Hashable, Sendable {
    case capture
    case annotation(UUID)
}

extension Annotation {
    public var styleKind: StyleKind? {
        switch kind {
        case .image: .image
        case .arrow, .line, .shape, .freehand, .counter: .mark
        case .text: .text
        case .highlight, .pixelate, .blur, .spotlight, .note, .marker: nil
        }
    }

    public var takesObjectStyle: Bool { styleKind != nil }

    public var hasTransparency: Bool {
        if case let .image(image, _) = kind { image.hasTransparency } else { false }
    }

    public var imageFullRect: CGRect? {
        guard case let .image(_, rect) = kind else {
            return nil
        }
        return imageCrop?.fullRect(forVisible: rect) ?? rect
    }

    public var imageCornerRadius: CGFloat {
        guard case let .image(_, rect) = kind else {
            return 0
        }
        return BoxShape.cornerRadius(cornerRadius ?? 0, in: rect)
    }
}

public struct CopiedStyle: Equatable, Sendable, Codable {
    public var style: ObjectStyle
    public var cornerRadius: CGFloat
    public var source: StyleKind
    private var fromShape: Bool?
    public var isFromShape: Bool { fromShape ?? false }
    public var canvas: CanvasStyle?

    public init(style: ObjectStyle, cornerRadius: CGFloat = 0, source: StyleKind, fromShape: Bool = false) {
        self.style = style
        self.cornerRadius = cornerRadius
        self.source = source
        self.fromShape = fromShape ? true : nil
    }
}

public extension CopiedStyle {
    func pasted(on style: ObjectStyle, of kind: StyleKind, transparent: Bool, scale: CGFloat) -> ObjectStyle {
        var copy = self.style
        if var border = copy.border, let lineWidth = border.lineWidth {
            let from = Border.widths(border.kind, on: source), to = Border.widths(border.kind, on: kind)
            if let size = from.firstIndex(of: lineWidth), to.indices.contains(size) {
                border.lineWidth = to[size]
                copy.border = border
            }
        }
        let pasted = copy.scaled(by: scale)
        var restyled = style
        restyled.shadow = pasted.shadow
        if let border = pasted.border {
            if kind.borders(transparent: transparent).contains(border.kind) {
                restyled.border = border
            }
        } else if !source.borders(transparent: true).isEmpty, !kind.borders(transparent: true).isEmpty {
            restyled.border = nil
        }
        return restyled
    }

    func pastedCornerRadius(on kind: StyleKind, ontoShape: Bool = false, scale: CGFloat) -> CGFloat? {
        (source.takesCorners && kind.takesCorners) || (isFromShape && ontoShape) ? cornerRadius * scale : nil
    }

    func isSameStyle(as other: CopiedStyle) -> Bool {
        func same(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.001 }
        func same(_ a: CGFloat?, _ b: CGFloat?) -> Bool {
            switch (a, b) {
            case (nil, nil): true
            case let (a?, b?): same(a, b)
            default: false
            }
        }
        guard source == other.source, same(cornerRadius, other.cornerRadius) else {
            return false
        }
        switch (canvas, other.canvas) {
        case (nil, nil):
            break
        case let (a?, b?):
            guard a.isSame(as: b) else {
                return false
            }
        default:
            return false
        }
        switch (style.shadow, other.style.shadow) {
        case (nil, nil):
            break
        case let (a?, b?):
            guard a.tint == b.tint, a.isOffset == b.isOffset, same(a.elevation, b.elevation), same(a.opacity, b.opacity) else {
                return false
            }
        default:
            return false
        }
        switch (style.border, other.style.border) {
        case (nil, nil):
            return true
        case let (a?, b?):
            return a.kind == b.kind && a.color == b.color && same(a.lineWidth, b.lineWidth)
        default:
            return false
        }
    }
}

extension ShadowPreset {
    public var title: String {
        switch self {
        case .soft: String(localized: "Soft")
        case .float: String(localized: "Float")
        case .contact: String(localized: "Contact")
        case .glow: String(localized: "Glow")
        }
    }
}
