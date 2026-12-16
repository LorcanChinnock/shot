import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private func placedSticker(_ source: Sticker.Source) throws -> Annotation {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(source), side: 96, centeredAt: CGPoint(x: 200, y: 150), scale: 2)
    _ = try #require(added)
    return try #require(doc.annotations.last)
}

@Test func aStickerSourceRoundTripsThroughItsToken() {
    let id = UUID()
    for source in [Sticker.Source.emoji("👍"), .emoji("👨‍👩‍👧"), .shot(.thumbsUp), .mine(id)] {
        #expect(Sticker.Source(token: source.token) == source)
    }
    for junk in ["", "emoji:", "shot:nope", "mine:not-a-uuid", "thing:x", "check"] {
        #expect(Sticker.Source(token: junk) == nil)
    }
}

@Test func recentStickersKeepTheLatestEightFirstWithoutRepeats() {
    var stored = ""
    for sticker in ShotSticker.allCases.prefix(10) {
        stored = StickerRecents.adding(.shot(sticker), to: stored)
    }
    let recent = StickerRecents.decode(stored)
    #expect(recent.count == StickerRecents.limit)
    #expect(recent.first == .shot(ShotSticker.allCases[9]))
    stored = StickerRecents.adding(.shot(ShotSticker.allCases[5]), to: stored)
    #expect(StickerRecents.decode(stored).first == .shot(ShotSticker.allCases[5]))
    #expect(StickerRecents.decode(stored).count == StickerRecents.limit)
    #expect(Set(StickerRecents.decode(stored)).count == StickerRecents.limit)
    #expect(StickerRecents.decode("shot:check\nnonsense\nshot:check\nemoji:👍") == [.shot(.check), .emoji("👍")])
    #expect(StickerRecents.decode("").isEmpty)
    #expect(StickerRecents.decode(StickerRecents.removing(.emoji("👍"), from: "shot:check\nemoji:👍")) == [.shot(.check)])
}

@Test func onlyASingleEmojiTypedIntoTheCanvasBecomesASticker() {
    #expect(Sticker.Source.emoji(typed: "👍") == .emoji("👍"))
    #expect(Sticker.Source.emoji(typed: "⚠️") == .emoji("⚠️"))
    #expect(Sticker.Source.emoji(typed: "👍🏽") == .emoji("👍🏽"))
    #expect(Sticker.Source.emoji(typed: "👨‍👩‍👧") == .emoji("👨‍👩‍👧"))
    #expect(Sticker.Source.emoji(typed: " 🐛 ") == .emoji("🐛"))
    for text in ["a", "1", "#", "ab", "👍👍", "", "©"] {
        #expect(Sticker.Source.emoji(typed: text) == nil)
    }
}

@Test func voiceOverReadsATileByItsNameAndWhatItIs() {
    #expect(Sticker.Source.emoji("👏").accessibilityLabel.hasPrefix(EmojiSticker.named("👏")!.name))
    #expect(Sticker.Source.emoji("👍").accessibilityLabel.contains("emoji"))
    #expect(Sticker.Source.shot(.check).accessibilityLabel.hasPrefix(ShotSticker.check.name))
}

@Test func arrowKeysMoveThroughThePickersGrid() {
    let columns = StickerPickerGrid.columns
    #expect(StickerPickerGrid.moved(nil, .right, count: 20) == 0)
    #expect(StickerPickerGrid.moved(nil, .down, count: 0) == nil)
    #expect(StickerPickerGrid.moved(0, .left, count: 20) == 0)
    #expect(StickerPickerGrid.moved(0, .right, count: 20) == 1)
    #expect(StickerPickerGrid.moved(19, .right, count: 20) == 19)
    #expect(StickerPickerGrid.moved(2, .down, count: 20) == 2 + columns)
    #expect(StickerPickerGrid.moved(2, .up, count: 20) == 2)
    #expect(StickerPickerGrid.moved(2 + columns, .up, count: 20) == 2)
    #expect(StickerPickerGrid.moved(15, .down, count: 20) == 19)
    #expect(StickerPickerGrid.moved(19, .down, count: 20) == 19)
    #expect(StickerPickerGrid.moved(40, .down, count: 20) == 0)
}

@Test func upAndDownFollowTheRowsEachSectionStarts() {
    let sections = [3, 16, 40]
    #expect(StickerPickerGrid.moved(0, .down, sections: sections) == 3)
    #expect(StickerPickerGrid.moved(2, .down, sections: sections) == 5)
    #expect(StickerPickerGrid.moved(3, .up, sections: sections) == 0)
    #expect(StickerPickerGrid.moved(7, .up, sections: sections) == 2)
    #expect(StickerPickerGrid.moved(1, .up, sections: sections) == 1)
    #expect(StickerPickerGrid.moved(14, .down, sections: sections) == 18)
    #expect(StickerPickerGrid.moved(15, .down, sections: sections) == 19)
    #expect(StickerPickerGrid.moved(19, .up, sections: sections) == 15)
    #expect(StickerPickerGrid.moved(2, .right, sections: sections) == 3)
    #expect(StickerPickerGrid.moved(3, .left, sections: sections) == 2)
    #expect(StickerPickerGrid.moved(nil, .down, sections: [0, 0]) == nil)
    #expect(StickerPickerGrid.moved(0, .down, sections: [0, 2, 0, 1]) == 2)
}

@Test func shiftClickedStickersStepDownAndRightOfTheLast() {
    let visible = CGRect(x: 0, y: 0, width: 800, height: 600)
    #expect(StickerPickerGrid.center(after: nil, visible: visible, documentScale: 2, staggers: true) == CGPoint(x: 400, y: 300))
    #expect(StickerPickerGrid.center(after: CGPoint(x: 400, y: 300), visible: visible, documentScale: 2, staggers: true) == CGPoint(x: 432, y: 332))
    #expect(StickerPickerGrid.center(after: CGPoint(x: 400, y: 300), visible: visible, documentScale: 2, staggers: false) == CGPoint(x: 400, y: 300))
    #expect(StickerPickerGrid.center(after: CGPoint(x: 799, y: 599), visible: visible, documentScale: 1, staggers: true) == CGPoint(x: 400, y: 300))
}

@Test func theStyleBarShowsTheStickerOptionsForASelectedSticker() {
    #expect(StyleBarContent.content(showsStyle: false, tool: .select, showsRedaction: false, showsSpotlight: false, showsSticker: true) == .sticker)
    #expect(StyleBarContent.content(showsStyle: true, tool: .select, showsRedaction: false, showsSpotlight: false, showsSticker: true) == .colorAndWidth)
    #expect(StyleBarContent.content(showsStyle: false, tool: .crop, showsRedaction: false, showsSpotlight: false, showsSticker: true) == nil)
    #expect(StyleBarContent.content(showsStyle: false, tool: .select, showsRedaction: false, showsSpotlight: false) == nil)
}

@Test func onlyShotsStickersTakeColours() throws {
    let shot = try placedSticker(.shot(.check)).stickerStyle
    #expect(shot == StickerStyleState(tint: nil, takesTint: true, edge: true, shadow: true))
    #expect(shot?.shownColor == StickerArt.accent)
    #expect(try placedSticker(.emoji("👍")).stickerStyle?.takesTint == false)
    #expect(StyleBarSwatches.stickers.first?.color == StickerArt.accent)
    #expect(Sticker.storedTint(for: StickerArt.accent) == nil)
    #expect(Sticker.storedTint(for: RGBA.presets[0]) == RGBA.presets[0])
    let image = Annotation(kind: .image(AnnotationImage(solidImage(width: 4, height: 4)), rect: CGRect(x: 0, y: 0, width: 4, height: 4)), color: RGBA(0, 0, 0), lineWidth: 0)
    #expect(image.stickerStyle == nil)
}

@Test func edgeAndShadowTurnOnAndOffSeparately() throws {
    let sticker = try placedSticker(.emoji("👍"))
    let noEdge = sticker.styleWithEdge(false, scale: 2)
    #expect(noEdge.border == nil)
    #expect(noEdge.shadow == sticker.style.shadow)
    let noShadow = sticker.styleWithShadow(false, scale: 2)
    #expect(noShadow.shadow == nil)
    #expect(noShadow.border == sticker.style.border)
    var bare = sticker
    bare.style = ObjectStyle()
    #expect(bare.styleWithEdge(true, scale: 2).border == Sticker.edgeBorder(side: 96))
    #expect(bare.styleWithShadow(true, scale: 2).shadow == ShadowPreset.soft.shadow(scale: 2))
}

@Test func aStickersLayerIsNamedAfterIt() throws {
    let sticker = try placedSticker(.shot(.thumbsUp))
    #expect(sticker.kindTitle == "Sticker")
    #expect(sticker.layerName == ShotSticker.thumbsUp.name)
    #expect(sticker.layerSymbol == "face.smiling")
    #expect(sticker.accessibilityKind == "sticker")
    #expect(try placedSticker(.emoji("👏")).layerName == EmojiSticker.named("👏")?.name)
}

@Test func eOpensTheStickerPickerAndNoToolUsesIt() {
    #expect(EditorTool(key: String(EditorToolbarLayout.stickerKey)) == nil)
    #expect(EditorToolbarLayout.opensStickers("e"))
    #expect(EditorToolbarLayout.opensStickers("E"))
    #expect(!EditorToolbarLayout.opensStickers("a"))
    #expect(!EditorToolbarLayout.opensStickers(nil))
}

@Test func recentStickersStartEmpty() {
    #expect(Preferences.defaults[PreferenceKey.editorRecentStickers] as? String == "")
}

@Test func aClickedStickerStepsPastStickersAlreadyCentredThere() {
    let visible = CGRect(x: 0, y: 0, width: 800, height: 600)
    let middle = CGPoint(x: 400, y: 300)
    #expect(StickerPickerGrid.center(after: middle, visible: visible, documentScale: 2, staggers: false, taken: [middle]) == CGPoint(x: 432, y: 332))
    #expect(StickerPickerGrid.center(after: nil, visible: visible, documentScale: 2, staggers: false, taken: [middle, CGPoint(x: 432, y: 332)]) == CGPoint(x: 464, y: 364))
    #expect(StickerPickerGrid.center(after: nil, visible: visible, documentScale: 2, staggers: false, taken: [CGPoint(x: 10, y: 10)]) == middle)
}

@Test func aStepThatWouldLeaveTheViewStaysOnTheLastFreeSpot() {
    let visible = CGRect(x: 0, y: 0, width: 40, height: 40)
    let taken = [CGPoint(x: 20, y: 20), CGPoint(x: 36, y: 36)]
    #expect(StickerPickerGrid.center(after: nil, visible: visible, documentScale: 1, staggers: false, taken: taken) == CGPoint(x: 36, y: 36))
}
