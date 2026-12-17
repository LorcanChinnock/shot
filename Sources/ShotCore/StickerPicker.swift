import CoreGraphics
import Foundation

extension Sticker.Source {
    public var token: String {
        switch self {
        case let .emoji(emoji): "emoji:" + emoji
        case let .shot(sticker): "shot:" + sticker.rawValue
        case let .mine(id): "mine:" + id.uuidString
        }
    }

    public init?(token: String) {
        guard let colon = token.firstIndex(of: ":") else {
            return nil
        }
        let value = String(token[token.index(after: colon)...])
        switch token[..<colon] {
        case "emoji" where !value.isEmpty && !value.contains("\n"): self = .emoji(value)
        case "shot": guard let sticker = ShotSticker(rawValue: value) else { return nil }; self = .shot(sticker)
        case "mine": guard let id = UUID(uuidString: value) else { return nil }; self = .mine(id)
        default: return nil
        }
    }

    public var name: String { Sticker(self).name }

    public var accessibilityLabel: String { accessibilityLabel(among: []) }

    public func name(among yours: [UUID]) -> String {
        guard case let .mine(id) = self, let newestFirst = yours.firstIndex(of: id) else {
            return name
        }
        return String(localized: "Sticker \(yours.count - newestFirst)")
    }

    public func accessibilityLabel(among yours: [UUID]) -> String {
        let name = name(among: yours)
        return switch self {
        case .emoji: String(localized: "\(name), emoji")
        case .shot: String(localized: "\(name), Shot sticker")
        case .mine: String(localized: "\(name), your sticker")
        }
    }

    public static func emoji(typed string: String) -> Sticker.Source? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 1, let character = trimmed.first, character.isStickerEmoji else {
            return nil
        }
        return .emoji(trimmed)
    }
}

extension Character {
    var isStickerEmoji: Bool {
        guard let first = unicodeScalars.first else {
            return false
        }
        let properties = first.properties
        if properties.isEmojiPresentation || unicodeScalars.count > 1 && properties.isEmoji {
            return true
        }
        return unicodeScalars.contains { $0 == "\u{FE0F}" } && properties.isEmoji
    }
}

public enum StickerRecents {
    public static let limit = 8

    public static func decode(_ stored: String) -> [Sticker.Source] {
        var seen = Set<Sticker.Source>()
        return stored.split(separator: "\n").compactMap { Sticker.Source(token: String($0)) }.filter { seen.insert($0).inserted }.prefix(limit).map { $0 }
    }

    public static func encode(_ sources: [Sticker.Source]) -> String {
        sources.prefix(limit).map(\.token).joined(separator: "\n")
    }

    public static func adding(_ source: Sticker.Source, to stored: String) -> String {
        encode([source] + decode(stored).filter { $0 != source })
    }

    public static func removing(_ source: Sticker.Source, from stored: String) -> String {
        encode(decode(stored).filter { $0 != source })
    }
}

public enum StickerPickerGrid {
    public static let columns = 6
    public static let tile: CGFloat = 42

    public enum Move: Sendable {
        case left, right, up, down
    }

    public static func moved(_ index: Int?, _ move: Move, count: Int) -> Int? {
        moved(index, move, sections: [count])
    }

    public static func moved(_ index: Int?, _ move: Move, sections: [Int]) -> Int? {
        let rows = rows(of: sections)
        guard let last = rows.last else {
            return nil
        }
        let count = last.start + last.length
        guard let index, (0..<count).contains(index), let row = rows.firstIndex(where: { index < $0.start + $0.length }) else {
            return 0
        }
        let column = index - rows[row].start
        func land(on target: Int) -> Int {
            rows[target].start + min(column, rows[target].length - 1)
        }
        switch move {
        case .left: return max(index - 1, 0)
        case .right: return min(index + 1, count - 1)
        case .up: return row > 0 ? land(on: row - 1) : index
        case .down: return row < rows.count - 1 ? land(on: row + 1) : index
        }
    }

    static func rows(of sections: [Int]) -> [(start: Int, length: Int)] {
        var rows: [(start: Int, length: Int)] = []
        var start = 0
        for size in sections where size > 0 {
            for offset in stride(from: 0, to: size, by: columns) {
                rows.append((start + offset, min(columns, size - offset)))
            }
            start += size
        }
        return rows
    }

    public static let stagger: CGFloat = 16

    public static func center(after last: CGPoint?, visible: CGRect, documentScale: CGFloat, staggers: Bool, taken: [CGPoint] = []) -> CGPoint {
        let middle = CGPoint(x: visible.midX.rounded(), y: visible.midY.rounded())
        let step = stagger * max(documentScale, 0.01)
        func stepped(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x + step, y: point.y + step) }
        var center = middle
        if staggers, let last, visible.contains(stepped(last)) {
            center = stepped(last)
        }
        func isTaken(_ point: CGPoint) -> Bool { taken.contains { hypot($0.x - point.x, $0.y - point.y) < 1 } }
        while isTaken(center), visible.contains(stepped(center)) {
            center = stepped(center)
        }
        return center
    }
}

public struct StickerStyleState: Equatable, Sendable {
    public var tint: RGBA?
    public var takesTint: Bool
    public var edge: Bool
    public var shadow: Bool
    public var isSticker: Bool = true

    public var shownColor: RGBA { tint ?? StickerArt.accent }
    public var hasCustomTint: Bool { !StyleBarSwatches.stickers.contains { $0.color == shownColor } }
}

extension StyleBarSwatches {
    public static let stickers = [
        StyleBarPreset(color: StickerArt.accent, name: String(localized: "Yellow")),
        StyleBarPreset(color: RGBA.presets[0], name: String(localized: "Red")),
        StyleBarPreset(color: RGBA.presets[1], name: String(localized: "Orange")),
        StyleBarPreset(color: RGBA.presets[3], name: String(localized: "Green")),
        StyleBarPreset(color: RGBA.presets[4], name: String(localized: "Blue")),
        StyleBarPreset(color: RGBA(1, 0.42, 0.6), name: String(localized: "Pink")),
        StyleBarPreset(color: RGBA(1, 1, 1), name: String(localized: "White")),
    ]
}

extension Sticker {
    public static func storedTint(for color: RGBA) -> RGBA? {
        color == StickerArt.accent ? nil : color
    }
}

extension Annotation {
    public var stickerStyle: StickerStyleState? {
        if let sticker {
            return StickerStyleState(tint: sticker.tint, takesTint: sticker.takesTint, edge: hasEdge, shadow: style.shadow != nil)
        }
        guard offersEdge else {
            return nil
        }
        return StickerStyleState(tint: nil, takesTint: false, edge: hasEdge, shadow: style.shadow != nil, isSticker: false)
    }

    public var offersEdge: Bool {
        isSticker || (styleKind == .image && hasTransparency)
    }

    public var hasEdge: Bool {
        style.border?.kind == .outline
    }

    public func styleWithEdge(_ on: Bool, scale: CGFloat) -> ObjectStyle {
        var changed = style
        guard on else {
            if hasEdge {
                changed.border = nil
            }
            return changed
        }
        changed.border = Sticker.edgeBorder(side: min(bounds.width, bounds.height))
        if !isSticker, changed.shadow == nil {
            changed.shadow = ShadowPreset.soft.shadow(scale: scale)
        }
        return changed
    }

    public func editorDefaultStyle(scale: CGFloat) -> ObjectStyle? {
        if isSticker {
            return Sticker.edgeStyle(side: min(bounds.width, bounds.height), scale: scale)
        }
        return styleKind?.editorDefaultStyle.scaled(by: scale)
    }

    public func hasEditorDefaultStyle(scale: CGFloat) -> Bool {
        guard let defaults = editorDefaultStyle(scale: scale) else {
            return true
        }
        return style == defaults && (!takesCornerRadius || (cornerRadius ?? 0) == 0)
    }

    public func styleWithShadow(_ on: Bool, scale: CGFloat) -> ObjectStyle {
        var changed = style
        changed.shadow = on ? ShadowPreset.soft.shadow(scale: scale) : nil
        return changed
    }
}
