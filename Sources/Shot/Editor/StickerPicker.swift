import AppKit
import ShotCore
import SwiftUI

struct StickerPicker: View {
    let recents: [Sticker.Source]
    let place: (Sticker.Source, Bool) -> Void
    let showAllEmoji: (() -> Void)?
    var shelf = StickerShelf.shared

    @State private var query = ""
    @State private var highlighted: Int?
    @FocusState private var searching: Bool

    private static let emoji = EmojiSticker.curated.map { Sticker.Source.emoji($0.emoji) }

    private var sections: [StickerSection] {
        guard query.trimmingCharacters(in: .whitespaces).isEmpty else {
            return [StickerSection(title: "RESULTS", sources: StickerSearch.results(for: query))]
        }
        var sections: [StickerSection] = []
        let recents = shelf.shown(self.recents)
        if !recents.isEmpty {
            sections.append(StickerSection(title: "RECENT", sources: recents))
        }
        if !shelf.yours.isEmpty {
            sections.append(StickerSection(title: "YOURS", sources: shelf.yourSources))
        }
        sections += ShotStickerSet.allCases.map { StickerSection(title: $0.title, sources: $0.stickers.map(Sticker.Source.shot)) }
        sections.append(StickerSection(title: "EMOJI", sources: Self.emoji))
        return sections
    }

    private var flattened: [Sticker.Source] { sections.flatMap(\.sources) }

    var body: some View {
        let sections = sections
        VStack(alignment: .leading, spacing: 8) {
            ThemeSearchField(prompt: "Search stickers and emoji", text: $query, focus: $searching)
                .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
                    if (press.key == .leftArrow || press.key == .rightArrow), !query.isEmpty, highlighted == nil {
                        return .ignored
                    }
                    move(press.key)
                    return .handled
                }
                .onSubmit(placeHighlighted)
                .onChange(of: query) { highlighted = nil }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        if sections.allSatisfy(\.sources.isEmpty) {
                            Text("No stickers or emoji match")
                                .font(Theme.caption)
                                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                                .frame(maxWidth: .infinity, minHeight: 60)
                        }
                        ForEach(Array(sections.enumerated()), id: \.offset) { offset, section in
                            if !section.sources.isEmpty {
                                Text(section.title)
                                    .sectionCaption()
                                    .accessibilityAddTraits(.isHeader)
                                    .padding(.top, offset == 0 ? 0 : 4)
                                grid(section.sources, startingAt: sections.prefix(offset).reduce(0) { $0 + $1.sources.count })
                            }
                        }
                    }
                }
                .onChange(of: highlighted) {
                    if let highlighted {
                        proxy.scrollTo(TileID(index: highlighted))
                    }
                }
            }
            .frame(width: StickerPickerGrid.tile * CGFloat(StickerPickerGrid.columns) + 14, height: 344)
            Divider().overlay(Theme.separator)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    addFileButton
                    Spacer(minLength: 0)
                    allEmojiButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    addFileButton
                    allEmojiButton
                }
            }
            Text("Shift-click to place several")
                .font(Theme.caption)
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
        }
        .padding(12)
        .solidOverCapture()
        .onAppear { searching = true }
    }

    private var addFileButton: some View {
        Button("Add from File…", action: addFromFile)
            .buttonStyle(ThemeButtonStyle())
            .themeTip("Add from File…", detail: "Keeps a picture or GIF, such as a logo or an avatar, in Yours, and places it.")
    }

    @ViewBuilder private var allEmojiButton: some View {
        if let showAllEmoji {
            Button("All Emoji…", action: showAllEmoji)
                .buttonStyle(ThemeButtonStyle())
                .themeTip("All Emoji…", detail: "Opens the macOS Character Viewer. The emoji you pick there is placed as a sticker.")
        }
    }

    private func grid(_ sources: [Sticker.Source], startingAt start: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(StickerPickerGrid.tile), spacing: 0), count: StickerPickerGrid.columns), spacing: 0) {
            ForEach(sources.indices.map { TileID(index: start + $0) }, id: \.self) { id in
                let source = sources[id.index - start]
                StickerTile(source: source, name: source.name(among: shelf.yours), label: source.accessibilityLabel(among: shelf.yours), moves: moves(source), highlighted: highlighted == id.index) {
                    let shift = NSApp.currentEvent?.modifierFlags.contains(.shift) ?? false
                    place(source, shift)
                }
                .equatable()
                .contextMenu {
                    if case let .mine(id) = source {
                        Button("Remove") {
                            highlighted = nil
                            shelf.remove(id)
                        }
                    }
                }
            }
        }
    }

    private func moves(_ source: Sticker.Source) -> Bool {
        if case let .mine(id) = source { shelf.animated.contains(id) } else { false }
    }

    private func addFromFile() {
        if let id = shelf.addFromFile() {
            place(.mine(id), false)
        }
    }

    private func move(_ key: KeyEquivalent) {
        let direction: StickerPickerGrid.Move = switch key {
        case .leftArrow: .left
        case .rightArrow: .right
        case .upArrow: .up
        default: .down
        }
        highlighted = StickerPickerGrid.moved(highlighted, direction, sections: sections.map(\.sources.count))
        announceHighlighted()
    }

    private func announceHighlighted() {
        let all = flattened
        guard let highlighted, all.indices.contains(highlighted) else {
            return
        }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: all[highlighted].accessibilityLabel(among: shelf.yours),
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    private func placeHighlighted() {
        let all = flattened
        guard !all.isEmpty else {
            return
        }
        let index = highlighted.map { min(max($0, 0), all.count - 1) } ?? 0
        place(all[index], NSEvent.modifierFlags.contains(.shift))
    }
}

private extension ShotStickerSet {
    var title: LocalizedStringResource {
        switch self {
        case .status: "STATUS"
        case .pointAndDo: "POINT & DO"
        case .labels: "LABELS"
        case .reactions: "REACTIONS"
        }
    }
}

private struct TileID: Hashable {
    let index: Int
}

private struct StickerSection {
    let title: LocalizedStringResource
    let sources: [Sticker.Source]
}

private struct StickerTile: View, Equatable {
    let source: Sticker.Source
    let name: String
    let label: String
    let moves: Bool
    let highlighted: Bool
    let action: () -> Void

    private static let gifBadge = "GIF"

    @State private var hovered = false
    @Environment(\.displayScale) private var displayScale

    nonisolated static func == (a: Self, b: Self) -> Bool {
        a.source == b.source && a.name == b.name && a.moves == b.moves && a.highlighted == b.highlighted
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        Button(action: action) {
            art
                .frame(width: StickerPickerGrid.tile - 6, height: StickerPickerGrid.tile - 6)
                .overlay(alignment: .bottomTrailing) {
                    if moves {
                        ThemeBadge(text: Self.gifBadge, style: .strong, compact: true)
                            .fixedSize()
                    }
                }
                .frame(width: StickerPickerGrid.tile, height: StickerPickerGrid.tile)
                .background(hovered || highlighted ? Theme.fieldFill : Color.clear, in: shape)
                .overlay {
                    if highlighted {
                        Color.clear.inkBorder(shape, width: 2, color: Theme.accent)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.halo(radius: Theme.Radius.control))
        .onHover { hovered = $0 }
        .onDrag {
            NSItemProvider(item: Data(source.token.utf8) as NSData, typeIdentifier: NSPasteboard.PasteboardType.shotSticker.rawValue)
        }
        .themeTip(name, detail: hint)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityValue(Text(verbatim: moves ? Self.gifBadge : ""))
        .accessibilityAddTraits(highlighted ? .isSelected : [])
    }

    private var hint: String? {
        if case .mine = source {
            return String(localized: "Right-click to remove it. It goes to the Trash.")
        }
        return source == .shot(.yourText) ? String(localized: "Place it, then double-click it or press Return to type your own word.") : nil
    }

    @ViewBuilder private var art: some View {
        switch source {
        case let .emoji(emoji):
            Text(verbatim: emoji).font(.system(size: 26))
        case .shot, .mine:
            if let image = StickerArt.tileImage(of: Sticker(source), side: Int((StickerPickerGrid.tile * displayScale).rounded())) {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .interpolation(.high)
            }
        }
    }
}
