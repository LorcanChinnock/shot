import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private func placedSticker(_ source: Sticker.Source = .shot(.check), side: CGFloat = 100) throws -> (doc: EditorDocument, id: UUID) {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(source), side: side, centeredAt: CGPoint(x: 200, y: 150))
    let id = try #require(added)
    return (doc, id)
}

private func json(_ annotation: Annotation) throws -> [String: Any] {
    let data = try JSONEncoder().encode(annotation)
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func decoded(_ object: [String: Any]) throws -> Annotation {
    try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: object))
}

private func opaqueBox(of image: CGImage) throws -> (box: CGRect, coloured: Bool) {
    let bitmap = try #require(Bitmap(image))
    var minX = bitmap.width, minY = bitmap.height, maxX = -1, maxY = -1
    var coloured = false
    let bytes = bitmap.pixels
    for y in 0..<bitmap.height {
        for x in 0..<bitmap.width {
            let offset = bytes.startIndex + y * bitmap.bytesPerRow + x * 4
            let alpha = bytes[offset + 3]
            guard alpha > 8 else {
                continue
            }
            minX = min(minX, x)
            maxX = max(maxX, x)
            minY = min(minY, y)
            maxY = max(maxY, y)
            let channels = [bytes[offset], bytes[offset + 1], bytes[offset + 2]].map(Int.init)
            if alpha == 255, (channels.max() ?? 0) - (channels.min() ?? 0) > 60 {
                coloured = true
            }
        }
    }
    guard maxX >= minX else {
        return (.null, false)
    }
    return (CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1), coloured)
}

@Test func aStickerIsSavedAsAnImageWithAStickerKey() throws {
    let (doc, _) = try placedSticker(.emoji("👍"))
    let object = try json(try #require(doc.annotations.last))
    let kind = try #require(object["kind"] as? [String: Any])
    #expect(kind.keys.contains("image"))
    #expect(object.keys.contains("sticker"))
    let back = try decoded(object)
    #expect(back.sticker == Sticker(.emoji("👍")))
    #expect(back == doc.annotations.last)
}

@Test func aVersionThatDoesntKnowStickersOpensOneAsAPlainImage() throws {
    struct OlderAnnotation: Decodable {
        let id: UUID
        let kind: Annotation.Kind
        let color: RGBA
        let lineWidth: CGFloat
        let objectStyle: ObjectStyle?
    }
    let (doc, id) = try placedSticker(.shot(.star))
    let data = try JSONEncoder().encode(doc.annotations)
    let older = try JSONDecoder().decode([OlderAnnotation].self, from: data)
    #expect(older.map(\.id) == [id])
    guard case let .image(image, rect) = older[0].kind else {
        Issue.record("The sticker didn't open as an image")
        return
    }
    #expect(rect.size == CGSize(width: 100, height: 100))
    #expect(image.image.width == 200)
    #expect(older[0].objectStyle == doc.annotations[0].style)

    var withoutKey = try json(doc.annotations[0])
    withoutKey["sticker"] = nil
    let plain = try decoded(withoutKey)
    #expect(plain.sticker == nil)
    #expect(plain.kind == doc.annotations[0].kind)
}

@Test func theStickerKeyIsDroppedOnKindsThatArentImages() throws {
    let (doc, _) = try placedSticker()
    let encoded = try json(doc.annotations[0])
    let stickerValue = try #require(encoded["sticker"])
    var arrow = try json(Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 40, y: 40)), color: RGBA(1, 0, 0), lineWidth: 4))
    arrow["sticker"] = stickerValue
    let decodedArrow = try decoded(arrow)
    #expect(decodedArrow.sticker == nil)
    let reencoded = try json(decodedArrow)
    #expect(!reencoded.keys.contains("sticker"))

    var note = Annotation(kind: .note("Hi", rect: CGRect(x: 0, y: 0, width: 80, height: 40)), color: RGBA(1, 0.8, 0), lineWidth: 4)
    note.sticker = Sticker(.emoji("👍"))
    #expect(note.sticker == nil)
}

@Test(arguments: ["👍", "🐛", "✅", "❓"])
func anEmojiRendersInColourAndFillsItsSquare(_ emoji: String) throws {
    let sticker = Sticker(.emoji(emoji))
    #expect(StickerArt.canDraw(sticker))
    let image = try #require(StickerArt.image(of: sticker, side: 100))
    let (box, coloured) = try opaqueBox(of: image)
    #expect(coloured)
    #expect(max(box.width, box.height) >= 90)
    #expect(box.minX >= 0 && box.minY >= 0 && box.maxX <= 100 && box.maxY <= 100)
    #expect(abs(box.midX - 50) <= 10 && abs(box.midY - 50) <= 10)
}

@Test func anEmptyEmojiOrAStickerOfYourOwnHasNoArt() {
    #expect(!StickerArt.canDraw(Sticker(.emoji(""))))
    #expect(!StickerArt.canDraw(Sticker(.mine(UUID()))))
    #expect(StickerArt.image(of: Sticker(.mine(UUID())), side: 64) == nil)
}

@Test(arguments: ShotSticker.allCases)
func everyShotStickerDrawsInsideItsRect(_ sticker: ShotSticker) throws {
    #expect(!sticker.name.isEmpty)
    #expect(!sticker.keywords.isEmpty)
    let ctx = try #require(CGContext.bitmap(width: 120, height: 120, format: .sRGB))
    ctx.translateBy(x: 0, y: 120)
    ctx.scaleBy(x: 1, y: -1)
    #expect(StickerArt.draw(Sticker(.shot(sticker)), in: CGRect(x: 10, y: 10, width: 100, height: 100), ctx: ctx))
    let (box, coloured) = try opaqueBox(of: try #require(ctx.makeImage()))
    #expect(coloured)
    #expect(box.minX >= 10 && box.minY >= 10 && box.maxX <= 110 && box.maxY <= 110)
    #expect(max(box.width, box.height) >= 70)
}

@Test func everyCuratedEmojiHasANameAndKeywords() {
    let curated = EmojiSticker.curated
    #expect(curated.count == 19)
    #expect(Set(curated.map(\.emoji)).count == curated.count)
    for emoji in curated {
        #expect(!emoji.name.isEmpty)
        #expect(!emoji.keywords.isEmpty)
    }
    #expect(Sticker(.emoji("👏")).name == EmojiSticker.named("👏")?.name)
    #expect(Sticker(.emoji("🦩")).name == "🦩")
    #expect(Sticker(.shot(.lightbulb)).name == ShotSticker.lightbulb.name)
}

@Test func shotStickersComeInFourSetsOfTwelve() {
    #expect(ShotStickerSet.allCases.map(\.stickers.count) == [12, 12, 12, 12])
    #expect(ShotStickerSet.allCases.flatMap(\.stickers) == ShotSticker.allCases)
    #expect(ShotSticker.allCases.allSatisfy { !$0.keywords.isEmpty })
}

@Test func theCuratedEmojiDontRepeatAShotSticker() {
    let repeated = ["👍", "👎", "✅", "❌", "⚠️", "❓", "👀", "🔥", "🎉", "💡", "⭐", "❤️", "😀", "😢", "😬", "🚀", "🐛", "📌", "🔒", "⏰", "🛑"]
    #expect(EmojiSticker.curated.allSatisfy { !repeated.contains($0.emoji) })
}

@Test func searchFindsStickersAndEmojiByNameAndKeyword() {
    let thumbs = StickerSearch.results(for: "thumbs")
    #expect(thumbs == [.shot(.thumbsUp), .shot(.thumbsDown)])
    #expect(StickerSearch.results(for: "  THUMBS up ") == [.shot(.thumbsUp)])
    #expect(StickerSearch.results(for: "thumbsUp") == [.shot(.thumbsUp)])
    #expect(StickerSearch.results(for: "approve").contains(.shot(.thumbsUp)))
    #expect(StickerSearch.results(for: "clapping") == [.emoji("👏")])
    #expect(StickerSearch.results(for: "🎯") == [.emoji("🎯")])
    #expect(StickerSearch.results(for: "keyboard").count == 6)
    #expect(StickerSearch.results(for: "zzzz").isEmpty)
    #expect(StickerSearch.results(for: "").count == ShotSticker.allCases.count + EmojiSticker.curated.count)
}

@Test func aStickerIsPlacedAtAShareOfTheViewWithinLimits() {
    #expect(Sticker.placementSide(visible: CGSize(width: 1000, height: 800), documentScale: 1) == 96)
    #expect(Sticker.placementSide(visible: CGSize(width: 200, height: 200), documentScale: 1) == 48)
    #expect(Sticker.placementSide(visible: CGSize(width: 200, height: 200), documentScale: 2) == 96)
    #expect(Sticker.placementSide(visible: CGSize(width: 4000, height: 3000), documentScale: 2) == 320)
    #expect(Sticker.placementSide(visible: CGSize(width: 10000, height: 10000), documentScale: 1) == 160)
}

@Test func theFallbackImageIsTwiceThePlacedSizeUpToALimit() throws {
    #expect(Sticker.fallbackSide(forPlaced: 96) == 192)
    #expect(Sticker.fallbackSide(forPlaced: 320) == 512)
    let (doc, _) = try placedSticker(side: 120)
    guard case let .image(image, rect) = doc.annotations[0].kind else {
        Issue.record("Not an image")
        return
    }
    #expect(rect == CGRect(x: 140, y: 90, width: 120, height: 120))
    #expect(image.image.width == 240 && image.image.height == 240)
    #expect(image.hasTransparency)
}

@Test func aPlacedStickerHasAWhiteEdgeAndASoftShadow() throws {
    let (doc, _) = try placedSticker()
    let style = doc.annotations[0].style
    #expect(style.border?.kind == .outline)
    #expect(style.border?.paint == RGBA(1, 1, 1))
    #expect((style.border?.width ?? 0) > 0)
    #expect(style.shadow == ShadowPreset.soft.shadow(scale: 1))
}

@Test func aStickerResizesFromItsCornersAndStaysSquare() throws {
    var sticker = try placedSticker().doc.annotations[0]
    #expect(sticker.handles.map(\.handle) == AnnotationHandle.corners)
    for constrain in [false, true] {
        var resized = sticker
        resized.resize(.bottomRight, to: CGPoint(x: 330, y: 230), constrain: constrain)
        #expect(resized.bounds.width == resized.bounds.height)
        #expect(resized.bounds.origin == CGPoint(x: 150, y: 100))
        #expect(resized.bounds.width > 100)
    }
    sticker.resize(.topLeft, to: CGPoint(x: 100, y: 140), fromCenter: true)
    #expect(sticker.bounds.width == sticker.bounds.height)
    #expect(sticker.bounds.midX == 200 && sticker.bounds.midY == 150)
}

@Test func theEdgeKeepsInProportionWhenAStickerOrSeeThroughImageIsResized() throws {
    var sticker = try placedSticker(side: 100).doc.annotations[0]
    #expect(sticker.style.border == Sticker.edgeBorder(side: 100))
    sticker.resize(.bottomRight, to: CGPoint(x: 450, y: 400))
    let side = sticker.bounds.width
    #expect(side > 200)
    #expect(sticker.style.border == Sticker.edgeBorder(side: side))
    var toggled = sticker
    toggled.style = sticker.styleWithEdge(false, scale: 1)
    #expect(toggled.styleWithEdge(true, scale: 1) == sticker.style)

    let clear = try #require(CGContext.bitmap(width: 40, height: 20, format: .sRGB))
    var image = Annotation(kind: .image(AnnotationImage(try #require(clear.makeImage())), rect: CGRect(x: 0, y: 0, width: 80, height: 40)), color: RGBA(0, 0, 0), lineWidth: 0)
    image.style = image.styleWithEdge(true, scale: 1)
    image.resize(.bottomRight, to: CGPoint(x: 240, y: 120))
    #expect(image.style.border == Sticker.edgeBorder(side: min(image.bounds.width, image.bounds.height)))
    #expect(image.style.border != Sticker.edgeBorder(side: 40))
}

@Test func aWidthSetByHandSurvivesAResize() throws {
    var sticker = try placedSticker(side: 100).doc.annotations[0]
    let chosen = Border(kind: .outline, lineWidth: 1, color: RGBA(1, 0, 0))
    sticker.style.border = chosen
    sticker.resize(.bottomRight, to: CGPoint(x: 450, y: 400))
    #expect(sticker.style.border == chosen)
}

@Test func aStickerHasNoCropBadgeOrCorners() throws {
    var sticker = try placedSticker().doc.annotations[0]
    sticker.imageCrop = ImageCrop(left: 0.25, top: 0, right: 0, bottom: 0)
    sticker.cornerRadius = 12
    #expect(sticker.imageCrop == nil)
    #expect(sticker.cornerRadius == nil)
    #expect(!sticker.takesCornerRadius)
    #expect(!sticker.isCroppableImage)
    #expect(!CanvasCropBadge.shows(on: sticker, selected: true, hovered: true))
    let sections = StylePanelLayout.sections(kind: .image, windowShadow: false, borders: true, corners: false).target
    #expect(!sections.contains(.corners))
    #expect(sections.contains(.shadow))
    #expect(StylePanelLayout.sections(kind: .image, windowShadow: false, borders: true).target.contains(.corners))

    var image = Annotation(kind: .image(AnnotationImage(solidImage(width: 40, height: 20)), rect: CGRect(x: 0, y: 0, width: 40, height: 20)), color: RGBA(0, 0, 0), lineWidth: 0)
    image.imageCrop = ImageCrop(left: 0.25, top: 0, right: 0, bottom: 0)
    image.cornerRadius = 6
    image.sticker = Sticker(.emoji("👍"))
    #expect(image.imageCrop == nil && image.cornerRadius == nil)
}

@Test func recolouringRedrawsTheFallbackButKeepsTheSource() throws {
    let placed = try placedSticker(.shot(.check))
    var doc = placed.doc
    let id = placed.id
    guard case let .image(before, rect) = doc.annotations[0].kind else {
        Issue.record("Not an image")
        return
    }
    doc.setStickerTint(RGBA(1, 0.23, 0.19), of: id)
    guard case let .image(after, sameRect) = doc.annotations[0].kind else {
        Issue.record("Not an image")
        return
    }
    #expect(after != before)
    #expect(sameRect == rect)
    #expect(doc.annotations[0].sticker == Sticker(.shot(.check), tint: RGBA(1, 0.23, 0.19)))
    #expect(try pixelBytes(before.image, 100, 30) != pixelBytes(after.image, 100, 30))

    doc.annotations[0].resize(.bottomRight, to: CGPoint(x: 400, y: 300))
    guard case let .image(resized, _) = doc.annotations[0].kind else {
        Issue.record("Not an image")
        return
    }
    #expect(resized == after)

    var emoji = try placedSticker(.emoji("👍"))
    let kind = emoji.doc.annotations[0].kind
    emoji.doc.setStickerTint(RGBA(1, 0, 0), of: emoji.id)
    #expect(emoji.doc.annotations[0].kind == kind)
    #expect(emoji.doc.annotations[0].sticker?.tint == nil)
}

@Test func theRendererFallsBackToTheStoredImageWhenTheSourceCantBeDrawn() throws {
    var doc = EditorDocument(base: solidImage(width: 40, height: 40))
    let blue = try #require(CGContext.bitmap(width: 8, height: 8, format: .sRGB))
    blue.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    blue.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
    var mine = Annotation(kind: .image(AnnotationImage(try #require(blue.makeImage())), rect: CGRect(x: 10, y: 10, width: 20, height: 20)), color: RGBA(0, 0, 0), lineWidth: 0)
    mine.sticker = Sticker(.mine(UUID()))
    doc.annotations = [mine]
    let flat = try #require(AnnotationRenderer.flatten(doc))
    let middle = try pixelBytes(flat, 20, 20)
    #expect(middle[2] > 200 && middle[0] < 60)
}

@Test func theRendererDrawsAStickerFromItsSourceAtTheSizeShown() throws {
    var doc = EditorDocument(base: solidImage(width: 600, height: 600))
    let added = doc.addSticker(Sticker(.shot(.check)), side: 50, centeredAt: CGPoint(x: 300, y: 300))
    let id = try #require(added)
    let index = try #require(doc.annotations.firstIndex { $0.id == id })
    doc.annotations[index].style = ObjectStyle()
    doc.annotations[index].resize(.bottomRight, to: CGPoint(x: 575, y: 575))
    #expect(doc.annotations[index].bounds.width == 300)
    let ctx = try #require(CGContext.bitmap(width: 1, height: 1, format: .sRGB))
    let shown = try #require(AnnotationRenderer.stickerPicture(Sticker(.shot(.check)), in: doc.annotations[index].bounds, ctx: ctx))
    #expect(shown.width >= 300)
}

@Test func aStickerTintOutsideThePresetsCountsAsCustom() throws {
    var doc = try placedSticker().doc
    let id = doc.annotations[0].id
    #expect(doc.annotations[0].stickerStyle?.hasCustomTint == false)
    doc.setStickerTint(RGBA.presets[4], of: id)
    #expect(doc.annotations[0].stickerStyle?.hasCustomTint == false)
    let teal = RGBA(0.1, 0.6, 0.6)
    doc.setStickerTint(teal, of: id)
    #expect(doc.annotations[0].stickerStyle?.hasCustomTint == true)
    #expect(doc.annotations[0].stickerStyle?.shownColor == teal)
}

@Test func aSelectedStickerRemembersItsCustomColourInTheStrokeSlot() throws {
    let sticker = try placedSticker().doc.annotations[0]
    #expect(ColorSlot(shown: sticker, tool: .select) == .stroke)
}

@Test func onlyTheNewAndFixedStickersTakeText() {
    #expect(ShotSticker.allCases.filter { Sticker(.shot($0)).takesText } == ShotStickerSet.labels.stickers)
    #expect(!Sticker(.emoji("👍")).takesText)
    #expect(Sticker(.shot(.new)).label == ShotSticker.new.defaultLabel)
    #expect(Sticker(.shot(.new), text: "BETA").label == "BETA")
    #expect(Sticker(.shot(.star), text: "BETA").label == nil)
}

@Test func theYourTextStickerTakesYourWordAndKeepsIt() throws {
    var (doc, id) = try placedSticker(.shot(.yourText))
    let blank = try #require(doc.annotations.first { $0.id == id })
    #expect(blank.sticker?.label == ShotSticker.yourText.defaultLabel)
    doc.setStickerText("WIP", of: id)
    let typed = try #require(doc.annotations.first { $0.id == id })
    #expect(typed.sticker?.label == "WIP")
    #expect(typed.kind != blank.kind)
    let back = try JSONDecoder().decode(Annotation.self, from: JSONEncoder().encode(typed))
    #expect(back.sticker == Sticker(.shot(.yourText), text: "WIP"))
}

@Test(arguments: [Sticker.Source.shot(.yourText), .shot(.new), .shot(.fixed)])
func onlyAnUnlockedShownLabelStickerTakesTypedText(_ source: Sticker.Source) throws {
    let (doc, id) = try placedSticker(source)
    var sticker = try #require(doc.annotations.first { $0.id == id })
    #expect(sticker.takesStickerText)
    sticker.isLocked = true
    #expect(!sticker.takesStickerText)
    sticker.isLocked = false
    sticker.isHidden = true
    #expect(!sticker.takesStickerText)
    let (other, otherID) = try placedSticker(.shot(.check))
    #expect(try #require(other.annotations.first { $0.id == otherID }).takesStickerText == false)
}

@Test func typedStickerTextIsTrimmedCappedAndEmptyMeansTheDefault() {
    #expect(Sticker.storedText(for: "  Beta \n") == "Beta")
    #expect(Sticker.storedText(for: "   ") == nil)
    #expect(Sticker.storedText(for: String(repeating: "x", count: 40))?.count == Sticker.maxTextLength)
}

@Test func changingAStickersTextRedrawsItsSavedPictureAndKeepsItsTint() throws {
    var (doc, id) = try placedSticker(.shot(.new))
    doc.setStickerTint(RGBA.presets[4], of: id)
    let before = doc.annotations[0].kind
    doc.setStickerText("DONE", of: id)
    #expect(doc.annotations[0].sticker == Sticker(.shot(.new), tint: RGBA.presets[4], text: "DONE"))
    #expect(doc.annotations[0].kind != before)
    #expect(doc.annotations[0].bounds == CGRect(x: 150, y: 100, width: 100, height: 100))
    doc.setStickerText(nil, of: id)
    #expect(doc.annotations[0].sticker?.text == nil)

    var (star, starID) = try placedSticker(.shot(.star))
    let unchanged = star.annotations[0]
    star.setStickerText("DONE", of: starID)
    #expect(star.annotations[0] == unchanged)
}

@Test func theTextChangesWhatTheStickerDraws() throws {
    let plain = try #require(StickerArt.image(of: Sticker(.shot(.new)), side: 128))
    let typed = try #require(StickerArt.image(of: Sticker(.shot(.new), text: "WOW"), side: 128))
    let plainBitmap = try #require(Bitmap(plain))
    let typedBitmap = try #require(Bitmap(typed))
    #expect(plainBitmap != typedBitmap)
}

@Test func aStickerWithItsOwnTextSavesAndOpensAgain() throws {
    var (doc, id) = try placedSticker(.shot(.fixed))
    doc.setStickerText("SHIPPED", of: id)
    let object = try json(doc.annotations[0])
    let sticker = try #require(object["sticker"] as? [String: Any])
    #expect(sticker["source"] == nil)
    #expect(sticker["sourceWithText"] != nil)
    #expect(sticker["text"] as? String == "SHIPPED")
    #expect(try decoded(object) == doc.annotations[0])

    let plain = try json(try placedSticker(.shot(.fixed)).doc.annotations[0])
    let plainSticker = try #require(plain["sticker"] as? [String: Any])
    #expect(plainSticker["source"] != nil && plainSticker["sourceWithText"] == nil && plainSticker["text"] == nil)
}

@Test func anOlderVersionOpensAStickerWithItsOwnTextAsItsSavedPicture() throws {
    struct OlderSticker: Decodable {
        let source: Sticker.Source
        let tint: RGBA?
    }
    var (doc, id) = try placedSticker(.shot(.new))
    doc.setStickerText("BETA", of: id)
    let encoded = try JSONEncoder().encode(doc.annotations[0])
    let object = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    let stickerData = try JSONSerialization.data(withJSONObject: try #require(object["sticker"]))
    #expect((try? JSONDecoder().decode(OlderSticker.self, from: stickerData)) == nil)
    guard case let .image(image, _) = doc.annotations[0].kind else {
        Issue.record("Not a picture")
        return
    }
    let saved = try #require(Bitmap(image.image))
    let drawnImage = try #require(StickerArt.image(of: Sticker(.shot(.new), text: "BETA"), side: image.image.width))
    let drawn = try #require(Bitmap(drawnImage))
    #expect(saved == drawn)
}

@Test func theLabelSitsInTheMiddleOfTheStickerInItsColours() throws {
    let rect = CGRect(x: 100, y: 200, width: 96, height: 96)
    let plain = try #require(StickerArt.label(of: Sticker(.shot(.new)), in: rect))
    #expect(plain.text == ShotSticker.new.defaultLabel)
    #expect(abs(plain.box.midX - rect.midX) < 0.001)
    #expect(plain.box.width == 68)
    #expect(plain.fill == StickerArt.accent && plain.ink == StickerArt.ink)

    let dark = try #require(StickerArt.label(of: Sticker(.shot(.fixed), tint: RGBA(hex: 0x1F3A93)), showing: "SHIPPED IT", in: rect))
    #expect(dark.text == "SHIPPED IT")
    #expect(dark.fontSize < plain.fontSize)
    #expect(dark.box.width == 60)
    #expect(dark.ink == RGBA(1, 1, 1))
    #expect(StickerArt.label(of: Sticker(.shot(.new)), showing: "", in: rect)?.text == ShotSticker.new.defaultLabel)
    #expect(StickerArt.label(of: Sticker(.shot(.star)), in: rect) == nil)
}

@Test func aLabelBeingTypedOverIsDrawnAsItsShapeAlone() throws {
    let (doc, id) = try placedSticker(.shot(.new))
    let placed = try #require(doc.annotations.first { $0.id == id })
    let blank = try #require(placed.withoutStickerLabel.sticker)
    #expect(blank.label == "")
    let middle = try pixel(try #require(StickerArt.image(of: blank, side: 96)), 48, 48)
    #expect(middle == (try pixel(try #require(StickerArt.image(of: blank, side: 96)), 24, 48)))
}

@Test func theLabelScalesWithTheSticker() throws {
    let small = try #require(StickerArt.label(of: Sticker(.shot(.new)), in: CGRect(x: 0, y: 0, width: 48, height: 48)))
    let large = try #require(StickerArt.label(of: Sticker(.shot(.new)), in: CGRect(x: 0, y: 0, width: 96, height: 96)))
    #expect(abs(large.fontSize - small.fontSize * 2) < 0.01)
}

@Test func confirmingTheDefaultLabelLeavesTheStickerUntouched() throws {
    var (doc, id) = try placedSticker(.shot(.new))
    let untouched = doc.annotations[0]
    doc.setStickerText(ShotSticker.new.defaultLabel, of: id)
    #expect(doc.annotations[0] == untouched)
    doc.setStickerText("BETA", of: id)
    doc.setStickerText(ShotSticker.new.defaultLabel, of: id)
    #expect(doc.annotations[0].sticker?.text == nil)
    let object = try json(doc.annotations[0])
    #expect((object["sticker"] as? [String: Any])?["source"] != nil)
}
