import CoreGraphics
import Foundation

public struct Sticker: Equatable, Hashable, Sendable, Codable {
    public enum Source: Equatable, Hashable, Sendable, Codable {
        case emoji(String)
        case shot(ShotSticker)
        case mine(UUID)
    }

    public var source: Source
    public var tint: RGBA?
    public var text: String?

    public init(_ source: Source, tint: RGBA? = nil, text: String? = nil) {
        self.source = source
        self.tint = tint
        self.text = text
    }

    private enum CodingKeys: String, CodingKey {
        case source, tint, text
        case sourceWithText
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tint = try container.decodeIfPresent(RGBA.self, forKey: .tint)
        text = try container.decodeIfPresent(String.self, forKey: .text)
        if let withText = try container.decodeIfPresent(Source.self, forKey: .sourceWithText) {
            source = withText
        } else {
            source = try container.decode(Source.self, forKey: .source)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(source, forKey: text == nil ? .source : .sourceWithText)
        try container.encodeIfPresent(tint, forKey: .tint)
        try container.encodeIfPresent(text, forKey: .text)
    }

    public static let maxTextLength = 16

    public var takesText: Bool {
        if case let .shot(shot) = source { shot.hasLabel } else { false }
    }

    public var label: String? {
        guard case let .shot(shot) = source, shot.hasLabel else {
            return nil
        }
        return text ?? shot.defaultLabel
    }

    public static func storedText(for typed: String) -> String? {
        let trimmed = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTextLength))
        return trimmed.isEmpty ? nil : trimmed
    }

    public var takesTint: Bool {
        if case .shot = source { true } else { false }
    }

    public var name: String {
        switch source {
        case let .emoji(emoji): EmojiSticker.named(emoji)?.name ?? emoji
        case let .shot(sticker): sticker.name
        case .mine: String(localized: "Sticker")
        }
    }

    public static let placementShare: CGFloat = 0.12
    public static let placementRange: ClosedRange<CGFloat> = 48...160
    public static let fallbackMaxSide = 512

    public static func placementSide(visible: CGSize, documentScale: CGFloat) -> CGFloat {
        let scale = max(documentScale, 0.01)
        let shorter = min(visible.width, visible.height) / scale
        let points = min(max(shorter * placementShare, placementRange.lowerBound), placementRange.upperBound)
        return (points * scale).rounded()
    }

    public static func edgeStyle(side: CGFloat, scale: CGFloat) -> ObjectStyle {
        ObjectStyle(shadow: ShadowPreset.soft.shadow(scale: scale), border: edgeBorder(side: side))
    }

    public static func edgeBorder(side: CGFloat) -> Border {
        Border(kind: .outline, lineWidth: max(2, (side / 24).rounded()), color: RGBA(1, 1, 1))
    }

    public static func fallbackSide(forPlaced side: CGFloat) -> Int {
        min(max(Int((side * 2).rounded(.up)), 1), fallbackMaxSide)
    }
}

public enum ShotSticker: String, CaseIterable, Sendable, Codable {
    case check, cross, question, warning, info, star, heart, thumbsUp, thumbsDown, pointer, click, bug, pin, lightbulb, new, fixed

    public var hasLabel: Bool { self == .new || self == .fixed }
    public var defaultLabel: String { name.localizedUppercase }

    public var name: String {
        switch self {
        case .check: String(localized: "Check")
        case .cross: String(localized: "Cross")
        case .question: String(localized: "Question")
        case .warning: String(localized: "Warning")
        case .info: String(localized: "Info")
        case .star: String(localized: "Star")
        case .heart: String(localized: "Heart")
        case .thumbsUp: String(localized: "Thumbs up")
        case .thumbsDown: String(localized: "Thumbs down")
        case .pointer: String(localized: "Pointer")
        case .click: String(localized: "Click")
        case .bug: String(localized: "Bug")
        case .pin: String(localized: "Pin")
        case .lightbulb: String(localized: "Idea")
        case .new: String(localized: "New")
        case .fixed: String(localized: "Fixed")
        }
    }

    public var keywords: [String] {
        let list = switch self {
        case .check: String(localized: "tick, yes, done, correct, ok")
        case .cross: String(localized: "no, wrong, remove, error")
        case .question: String(localized: "help, ask, unsure, why")
        case .warning: String(localized: "caution, alert, careful, danger")
        case .info: String(localized: "information, note, about, tip")
        case .star: String(localized: "favourite, best, rating")
        case .heart: String(localized: "love, like, favourite")
        case .thumbsUp: String(localized: "like, good, yes, approve")
        case .thumbsDown: String(localized: "dislike, bad, no")
        case .pointer: String(localized: "arrow, here, this, look")
        case .click: String(localized: "cursor, mouse, tap, press")
        case .bug: String(localized: "issue, defect, broken")
        case .pin: String(localized: "location, mark, here")
        case .lightbulb: String(localized: "lightbulb, tip, hint, suggestion")
        case .new: String(localized: "badge, label, fresh, added")
        case .fixed: String(localized: "badge, label, done, solved, resolved")
        }
        return StickerSearch.words(in: list)
    }
}

public struct EmojiSticker: Equatable, Hashable, Sendable {
    public let emoji: String
    public let name: String
    public let keywords: [String]

    init(_ emoji: String, _ name: String, _ keywords: String) {
        self.emoji = emoji
        self.name = name
        self.keywords = StickerSearch.words(in: keywords)
    }

    public static func named(_ emoji: String) -> EmojiSticker? {
        curated.first { $0.emoji == emoji }
    }

    public static var curated: [EmojiSticker] {
        [
            EmojiSticker("👍", String(localized: "Thumbs up"), String(localized: "like, good, yes, approve")),
            EmojiSticker("👎", String(localized: "Thumbs down"), String(localized: "dislike, bad, no")),
            EmojiSticker("✅", String(localized: "Check mark"), String(localized: "tick, yes, done, correct, ok")),
            EmojiSticker("❌", String(localized: "Cross mark"), String(localized: "no, wrong, remove, error")),
            EmojiSticker("⚠️", String(localized: "Warning"), String(localized: "caution, alert, careful, danger")),
            EmojiSticker("❓", String(localized: "Question mark"), String(localized: "help, ask, unsure, why")),
            EmojiSticker("❗", String(localized: "Exclamation mark"), String(localized: "important, attention, alert")),
            EmojiSticker("👀", String(localized: "Eyes"), String(localized: "look, see, watch, notice")),
            EmojiSticker("👉", String(localized: "Pointing right"), String(localized: "this, here, point, next")),
            EmojiSticker("👈", String(localized: "Pointing left"), String(localized: "this, here, point, back")),
            EmojiSticker("👆", String(localized: "Pointing up"), String(localized: "this, here, point, above")),
            EmojiSticker("👇", String(localized: "Pointing down"), String(localized: "this, here, point, below")),
            EmojiSticker("🔥", String(localized: "Fire"), String(localized: "hot, urgent, great")),
            EmojiSticker("🎉", String(localized: "Party"), String(localized: "celebrate, congratulations, launch, done")),
            EmojiSticker("💡", String(localized: "Light bulb"), String(localized: "idea, tip, hint, suggestion")),
            EmojiSticker("⭐", String(localized: "Star"), String(localized: "favourite, best, rating")),
            EmojiSticker("❤️", String(localized: "Red heart"), String(localized: "love, like, favourite")),
            EmojiSticker("😀", String(localized: "Grinning face"), String(localized: "smile, happy, glad")),
            EmojiSticker("😂", String(localized: "Tears of joy"), String(localized: "laugh, funny, lol")),
            EmojiSticker("🤔", String(localized: "Thinking face"), String(localized: "think, hmm, unsure, wonder")),
            EmojiSticker("😬", String(localized: "Grimacing face"), String(localized: "awkward, oops, yikes")),
            EmojiSticker("🙏", String(localized: "Folded hands"), String(localized: "please, thanks, hope")),
            EmojiSticker("🚀", String(localized: "Rocket"), String(localized: "launch, ship, fast, release")),
            EmojiSticker("🐛", String(localized: "Bug"), String(localized: "issue, defect, broken")),
            EmojiSticker("📌", String(localized: "Pushpin"), String(localized: "pin, location, mark, here")),
            EmojiSticker("🔒", String(localized: "Locked"), String(localized: "lock, private, secure, password")),
            EmojiSticker("⏰", String(localized: "Alarm clock"), String(localized: "time, deadline, late, reminder")),
            EmojiSticker("💬", String(localized: "Speech balloon"), String(localized: "comment, chat, message, say")),
            EmojiSticker("👏", String(localized: "Clapping hands"), String(localized: "applause, well done, bravo")),
            EmojiSticker("💯", String(localized: "Hundred points"), String(localized: "perfect, score, agree")),
            EmojiSticker("🙌", String(localized: "Raising hands"), String(localized: "hooray, celebrate, yes")),
            EmojiSticker("😍", String(localized: "Heart eyes"), String(localized: "love, beautiful, wow")),
            EmojiSticker("😢", String(localized: "Crying face"), String(localized: "sad, sorry, upset")),
            EmojiSticker("😮", String(localized: "Surprised face"), String(localized: "wow, surprise, shock")),
            EmojiSticker("🤯", String(localized: "Exploding head"), String(localized: "mind blown, shock, wow")),
            EmojiSticker("👋", String(localized: "Waving hand"), String(localized: "hello, hi, bye, wave")),
            EmojiSticker("✨", String(localized: "Sparkles"), String(localized: "new, shiny, magic, clean")),
            EmojiSticker("🎯", String(localized: "Bullseye"), String(localized: "target, goal, aim")),
            EmojiSticker("🛑", String(localized: "Stop sign"), String(localized: "stop, halt, block")),
            EmojiSticker("🔍", String(localized: "Magnifying glass"), String(localized: "search, find, zoom, look")),
        ]
    }
}

public enum StickerSearch {
    public static func results(for query: String) -> [Sticker.Source] {
        let shot = ShotSticker.allCases.map { (source: Sticker.Source.shot($0), names: [$0.name, $0.rawValue], keywords: $0.keywords) }
        let emoji = EmojiSticker.curated.map { (source: Sticker.Source.emoji($0.emoji), names: [$0.name, $0.emoji], keywords: $0.keywords) }
        let terms = words(in: query.replacingOccurrences(of: ",", with: " "), separator: " ")
        guard !terms.isEmpty else {
            return (shot + emoji).map(\.source)
        }
        return (shot + emoji).filter { candidate in
            let haystack = candidate.names.flatMap { words(in: $0, separator: " ") + [fold($0)] } + candidate.keywords.flatMap { words(in: $0, separator: " ") + [fold($0)] }
            return terms.allSatisfy { term in haystack.contains { $0.hasPrefix(term) } }
        }.map(\.source)
    }

    static func words(in list: String, separator: Character = ",") -> [String] {
        list.split(separator: separator).map { fold(String($0)) }.filter { !$0.isEmpty }
    }

    private static func fold(_ string: String) -> String {
        string.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }
}

extension Annotation {
    public static func placing(_ sticker: Sticker, side: CGFloat, centeredAt point: CGPoint, scale: CGFloat = 1) -> Annotation? {
        let side = max(side.rounded(), AnnotationImage.minSide)
        guard let fallback = StickerArt.image(of: sticker, side: Sticker.fallbackSide(forPlaced: side)) else {
            return nil
        }
        let rect = CGRect(x: (point.x - side / 2).rounded(), y: (point.y - side / 2).rounded(), width: side, height: side)
        let picture = AnnotationImage(fallback, animation: StickerArt.animation(of: sticker))
        var annotation = Annotation(kind: .image(picture, rect: rect), color: RGBA(0, 0, 0), lineWidth: 0)
        annotation.sticker = sticker
        annotation.style = Sticker.edgeStyle(side: side, scale: scale)
        return annotation
    }

    public func tintingSticker(_ tint: RGBA?) -> Annotation? {
        guard var sticker, sticker.takesTint, sticker.tint != tint else {
            return nil
        }
        sticker.tint = tint
        return redrawn(as: sticker)
    }

    public func relabelingSticker(_ typed: String?) -> Annotation? {
        guard var sticker, sticker.takesText, case let .shot(shot) = sticker.source else {
            return nil
        }
        let text = typed == shot.defaultLabel ? nil : typed
        guard sticker.text != text else {
            return nil
        }
        sticker.text = text
        return redrawn(as: sticker)
    }

    private func redrawn(as sticker: Sticker) -> Annotation? {
        guard case let .image(_, rect) = kind, let fallback = StickerArt.image(of: sticker, side: Sticker.fallbackSide(forPlaced: max(rect.width, rect.height))) else {
            return nil
        }
        var changed = self
        changed.kind = .image(AnnotationImage(fallback), rect: rect)
        changed.sticker = sticker
        return changed
    }
}
