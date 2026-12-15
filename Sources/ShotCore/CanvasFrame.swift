import CoreGraphics
import Foundation

public enum CanvasAspect: String, CaseIterable, Sendable, Codable {
    case auto, wide, standard, square, portrait

    public var ratio: CGFloat? {
        switch self {
        case .auto: nil
        case .wide: 16.0 / 9
        case .standard: 4.0 / 3
        case .square: 1
        case .portrait: 4.0 / 5
        }
    }

    public var title: String {
        switch self {
        case .auto: String(localized: "Auto")
        case .wide: "16:9"
        case .standard: "4:3"
        case .square: "1:1"
        case .portrait: "4:5"
        }
    }
}

public struct CanvasFrame: Equatable, Sendable, Codable {
    public var padding: CGFloat
    public var aspect: CanvasAspect

    public init(padding: CGFloat = 0, aspect: CanvasAspect = .auto) {
        self.padding = padding
        self.aspect = aspect
    }

    public static let none = CanvasFrame()
    public var isNone: Bool { padding <= 0 && aspect == .auto }

    public static let paddings: ClosedRange<CGFloat> = 0...120

    public func framing(_ canvas: CGRect, image: CGRect) -> CGRect {
        guard !isNone else {
            return canvas
        }
        var rect = (padding > 0 ? canvas.union(image.insetBy(dx: -padding, dy: -padding)) : canvas).integral
        if let ratio = aspect.ratio, rect.width > 0, rect.height > 0 {
            if rect.width / rect.height < ratio {
                let width = max(rect.width, (rect.height * ratio).rounded())
                rect = CGRect(x: (rect.midX - width / 2).rounded(.down), y: rect.minY, width: width, height: rect.height)
            } else {
                let height = max(rect.height, (rect.width / ratio).rounded())
                rect = CGRect(x: rect.minX, y: (rect.midY - height / 2).rounded(.down), width: rect.width, height: height)
            }
        }
        return rect
    }
}

public enum BackgroundFill: String, CaseIterable, Sendable, Codable {
    case dusk, sea, citrus, desktop

    public var colors: (start: RGBA, end: RGBA) {
        switch self {
        case .dusk: (RGBA(hex: 0xF6C9A8), RGBA(hex: 0xB9A8E8))
        case .sea: (RGBA(hex: 0x9ED6CF), RGBA(hex: 0x6E9BD8))
        case .citrus: (RGBA(hex: 0xFFE48A), RGBA(hex: 0xFF9F6B))
        case .desktop: (RGBA(hex: 0x9C948A), RGBA(hex: 0x776E65))
        }
    }

    public var isVertical: Bool { self == .desktop }

    public var average: RGBA {
        let (start, end) = colors
        return RGBA((start.r + end.r) / 2, (start.g + end.g) / 2, (start.b + end.b) / 2)
    }

    public var title: String {
        switch self {
        case .dusk: String(localized: "Dusk")
        case .sea: String(localized: "Sea")
        case .citrus: String(localized: "Citrus")
        case .desktop: String(localized: "Desktop")
        }
    }
}

public enum BackgroundSwatches {
    public static let colors: [(color: RGBA, name: String)] = [
        (RGBA(hex: 0xF3D9B1), String(localized: "Sand")),
        (RGBA(hex: 0xC9DCEB), String(localized: "Sky")),
        (RGBA(hex: 0xD8E8D0), String(localized: "Sage")),
        (RGBA(hex: 0xF2D3D8), String(localized: "Blush")),
        (RGBA(hex: 0xDCD6F2), String(localized: "Lilac")),
        (RGBA(hex: 0x2A2A2E), String(localized: "Graphite")),
        (RGBA(1, 1, 1), String(localized: "White")),
    ]

    public static func contains(_ color: RGBA?) -> Bool {
        color.map { color in colors.contains { $0.color == color } } ?? false
    }
}

public struct CanvasStyle: Equatable, Sendable, Codable {
    public var background: RGBA?
    public var fill: BackgroundFill?
    public var padding: CGFloat
    public var aspect: CanvasAspect

    public init(background: RGBA?, fill: BackgroundFill?, padding: CGFloat, aspect: CanvasAspect) {
        self.background = background
        self.fill = fill
        self.padding = padding
        self.aspect = aspect
    }

    public func isSame(as other: CanvasStyle) -> Bool {
        background == other.background && fill == other.fill && aspect == other.aspect && abs(padding - other.padding) < 0.001
    }
}

extension RGBA {
    public init(hex: UInt32) {
        self.init(CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
    }
}

public enum StylePanelLayout {
    public enum Section: Hashable, Sendable {
        case background, padding, corners, shadow, border, size
        case windowShadowNote
        case noTargetNote
        case newCaptures
    }

    public static func sections(kind: StyleKind?, windowShadow: Bool, borders: Bool, corners: Bool = true) -> (target: [Section], canvas: [Section]) {
        let canvas: [Section] = [.background, .padding, .size]
        guard let kind else {
            return ([.noTargetNote], canvas)
        }
        var own: [Section] = []
        if kind == .capture, windowShadow {
            own = [.windowShadowNote]
        } else {
            if kind.takesCorners, corners {
                own.append(.corners)
            }
            own.append(.shadow)
            if borders {
                own.append(.border)
            }
        }
        guard kind == .capture else {
            return (own, canvas)
        }
        return ([.background, .padding] + own + [.size, .newCaptures], [])
    }
}
