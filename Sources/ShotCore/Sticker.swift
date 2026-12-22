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
    case check, cross, warning, info, question, done, blocked, inProgress, waiting, lock, bug, pin
    case pointer, click, doubleClick, drag, scroll, tap, command, shift, option, control, returnKey, escape
    case new, fixed, beta, pro, before, after, soon, sale, example, tip, draft, yourText
    case thumbsUp, thumbsDown, heart, star, fire, eyes, oops, party, smile, sad, rocket, lightbulb

    public var hasLabel: Bool { ShotStickerSet.labels.stickers.contains(self) }
    public var defaultLabel: String { name.localizedUppercase }

    public var name: String {
        switch self {
        case .check: String(localized: "Check")
        case .cross: String(localized: "Cross")
        case .warning: String(localized: "Warning")
        case .info: String(localized: "Info")
        case .question: String(localized: "Question")
        case .done: String(localized: "Done")
        case .blocked: String(localized: "Blocked")
        case .inProgress: String(localized: "In progress")
        case .waiting: String(localized: "Waiting")
        case .lock: String(localized: "Padlock")
        case .bug: String(localized: "Bug")
        case .pin: String(localized: "Pin")
        case .pointer: String(localized: "Pointer")
        case .click: String(localized: "Click")
        case .doubleClick: String(localized: "Double-click")
        case .drag: String(localized: "Drag")
        case .scroll: String(localized: "Scroll")
        case .tap: String(localized: "Tap")
        case .command: String(localized: "Command key")
        case .shift: String(localized: "Shift key")
        case .option: String(localized: "Option key")
        case .control: String(localized: "Control key")
        case .returnKey: String(localized: "Return key")
        case .escape: String(localized: "Escape key")
        case .new: String(localized: "New")
        case .fixed: String(localized: "Fixed")
        case .beta: String(localized: "Beta")
        case .pro: String(localized: "Pro")
        case .before: String(localized: "Before")
        case .after: String(localized: "After")
        case .soon: String(localized: "Soon")
        case .sale: String(localized: "Sale")
        case .example: String(localized: "Example")
        case .tip: String(localized: "Tip")
        case .draft: String(localized: "Draft")
        case .yourText: String(localized: "Your text")
        case .thumbsUp: String(localized: "Thumbs up")
        case .thumbsDown: String(localized: "Thumbs down")
        case .heart: String(localized: "Heart")
        case .star: String(localized: "Star")
        case .fire: String(localized: "Fire")
        case .eyes: String(localized: "Eyes")
        case .oops: String(localized: "Oops")
        case .party: String(localized: "Party")
        case .smile: String(localized: "Smile")
        case .sad: String(localized: "Sad")
        case .rocket: String(localized: "Rocket")
        case .lightbulb: String(localized: "Idea")
        }
    }

    public var keywords: [String] {
        let list = switch self {
        case .check: String(localized: "tick, yes, done, correct, ok")
        case .cross: String(localized: "no, wrong, remove, error")
        case .warning: String(localized: "caution, alert, careful, danger")
        case .info: String(localized: "information, note, about, tip")
        case .question: String(localized: "help, ask, unsure, why")
        case .done: String(localized: "complete, finished, checkbox, tick")
        case .blocked: String(localized: "stop, no entry, forbidden, halt")
        case .inProgress: String(localized: "working, ongoing, loading, refresh")
        case .waiting: String(localized: "hourglass, time, pending, later")
        case .lock: String(localized: "private, secure, password, locked")
        case .bug: String(localized: "issue, defect, broken")
        case .pin: String(localized: "location, mark, here")
        case .pointer: String(localized: "arrow, here, this, look")
        case .click: String(localized: "cursor, mouse, tap, press")
        case .doubleClick: String(localized: "cursor, mouse, twice, open")
        case .drag: String(localized: "move, pull, drop, arrows")
        case .scroll: String(localized: "mouse, wheel, swipe, down, up")
        case .tap: String(localized: "finger, hand, touch, press")
        case .command: String(localized: "cmd, keyboard, shortcut, keycap")
        case .shift: String(localized: "keyboard, shortcut, keycap, capital")
        case .option: String(localized: "alt, keyboard, shortcut, keycap")
        case .control: String(localized: "ctrl, keyboard, shortcut, keycap")
        case .returnKey: String(localized: "enter, keyboard, shortcut, keycap")
        case .escape: String(localized: "esc, cancel, keyboard, keycap")
        case .new: String(localized: "badge, label, fresh, added")
        case .fixed: String(localized: "badge, label, done, solved, resolved")
        case .beta: String(localized: "badge, label, preview, test")
        case .pro: String(localized: "badge, label, paid, premium")
        case .before: String(localized: "badge, label, old, compare")
        case .after: String(localized: "badge, label, result, compare")
        case .soon: String(localized: "badge, label, coming, later")
        case .sale: String(localized: "badge, label, discount, offer")
        case .example: String(localized: "badge, label, sample, demo")
        case .tip: String(localized: "badge, label, hint, advice")
        case .draft: String(localized: "badge, label, unfinished, work in progress")
        case .yourText: String(localized: "badge, label, custom, own word, type")
        case .thumbsUp: String(localized: "like, good, yes, approve")
        case .thumbsDown: String(localized: "dislike, bad, no")
        case .heart: String(localized: "love, like, favourite")
        case .star: String(localized: "favourite, best, rating")
        case .fire: String(localized: "hot, urgent, great, flame")
        case .eyes: String(localized: "look, see, watch, notice")
        case .oops: String(localized: "awkward, yikes, grimace, mistake")
        case .party: String(localized: "celebrate, congratulations, launch, confetti")
        case .smile: String(localized: "happy, glad, face, good")
        case .sad: String(localized: "unhappy, sorry, upset, face")
        case .rocket: String(localized: "launch, ship, fast, release")
        case .lightbulb: String(localized: "lightbulb, tip, hint, suggestion")
        }
        return StickerSearch.words(in: list)
    }
}

public enum ShotStickerSet: CaseIterable, Sendable {
    case status, pointAndDo, labels, reactions

    public var stickers: [ShotSticker] {
        switch self {
        case .status: [.check, .cross, .warning, .info, .question, .done, .blocked, .inProgress, .waiting, .lock, .bug, .pin]
        case .pointAndDo: [.pointer, .click, .doubleClick, .drag, .scroll, .tap, .command, .shift, .option, .control, .returnKey, .escape]
        case .labels: [.new, .fixed, .beta, .pro, .before, .after, .soon, .sale, .example, .tip, .draft, .yourText]
        case .reactions: [.thumbsUp, .thumbsDown, .heart, .star, .fire, .eyes, .oops, .party, .smile, .sad, .rocket, .lightbulb]
        }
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
            EmojiSticker("❗", String(localized: "Exclamation mark"), String(localized: "important, attention, alert")),
            EmojiSticker("👉", String(localized: "Pointing right"), String(localized: "this, here, point, next")),
            EmojiSticker("👈", String(localized: "Pointing left"), String(localized: "this, here, point, back")),
            EmojiSticker("👆", String(localized: "Pointing up"), String(localized: "this, here, point, above")),
            EmojiSticker("👇", String(localized: "Pointing down"), String(localized: "this, here, point, below")),
            EmojiSticker("😂", String(localized: "Tears of joy"), String(localized: "laugh, funny, lol")),
            EmojiSticker("🤔", String(localized: "Thinking face"), String(localized: "think, hmm, unsure, wonder")),
            EmojiSticker("🙏", String(localized: "Folded hands"), String(localized: "please, thanks, hope")),
            EmojiSticker("💬", String(localized: "Speech balloon"), String(localized: "comment, chat, message, say")),
            EmojiSticker("👏", String(localized: "Clapping hands"), String(localized: "applause, well done, bravo")),
            EmojiSticker("💯", String(localized: "Hundred points"), String(localized: "perfect, score, agree")),
            EmojiSticker("🙌", String(localized: "Raising hands"), String(localized: "hooray, celebrate, yes")),
            EmojiSticker("😍", String(localized: "Heart eyes"), String(localized: "love, beautiful, wow")),
            EmojiSticker("😮", String(localized: "Surprised face"), String(localized: "wow, surprise, shock")),
            EmojiSticker("🤯", String(localized: "Exploding head"), String(localized: "mind blown, shock, wow")),
            EmojiSticker("👋", String(localized: "Waving hand"), String(localized: "hello, hi, bye, wave")),
            EmojiSticker("✨", String(localized: "Sparkles"), String(localized: "new, shiny, magic, clean")),
            EmojiSticker("🎯", String(localized: "Bullseye"), String(localized: "target, goal, aim")),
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
    public var takesStickerText: Bool {
        sticker?.takesText == true && !isLocked && !isHidden
    }

    public var withoutStickerLabel: Annotation {
        var blank = self
        blank.sticker?.text = ""
        return blank
    }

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
