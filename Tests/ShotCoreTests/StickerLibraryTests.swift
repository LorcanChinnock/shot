import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import ShotCore

private func twoTone(width: Int, height: Int) throws -> CGImage {
    let ctx = try #require(CGContext.bitmap(width: width, height: height, format: .sRGB))
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
    ctx.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    ctx.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
    return try #require(ctx.makeImage())
}

private func padded(side: Int, box: CGRect) throws -> CGImage {
    let ctx = try #require(CGContext.bitmap(width: side, height: side, format: .sRGB))
    ctx.setFillColor(CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1))
    ctx.fill(box)
    return try #require(ctx.makeImage())
}

private func emptyLibrary() throws -> StickerLibrary {
    StickerLibrary(folder: try temporaryFolder().appendingPathComponent("Stickers", isDirectory: true))
}

@Test func yourStickersAreNamedByTheirID() {
    let id = UUID()
    #expect(StickerLibrary.fileName(for: id) == id.uuidString + ".png")
    #expect(StickerLibrary.id(ofFileNamed: id.uuidString + ".png") == id)
    for junk in ["logo.png", id.uuidString + ".jpg", id.uuidString, ".DS_Store", id.uuidString.lowercased() + ".png.tmp"] {
        #expect(StickerLibrary.id(ofFileNamed: junk) == nil)
    }
}

@Test func anEmptyOrMissingFolderListsNoStickers() throws {
    let library = try emptyLibrary()
    #expect(library.ids().isEmpty)
    #expect(library.image(for: UUID()) == nil)
}

@Test func addingAPictureKeepsItAsASquarePNG() throws {
    let library = try emptyLibrary()
    let id = try library.add(twoTone(width: 80, height: 40))
    #expect(library.contains(id))
    #expect(library.ids() == [id])
    #expect(library.url(for: id).lastPathComponent == StickerLibrary.fileName(for: id))
    let data = try Data(contentsOf: library.url(for: id))
    #expect(data.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    let stored = try #require(library.image(for: id))
    #expect(stored.width == 80 && stored.height == 80)
}

@Test func aStickerIsTrimmedToWhatItShowsAndCapped() throws {
    let trimmed = try #require(StickerLibrary.prepared(padded(side: 200, box: CGRect(x: 50, y: 50, width: 40, height: 20))))
    #expect(trimmed.width == 40 && trimmed.height == 40)
    let big = try #require(StickerLibrary.prepared(twoTone(width: 2000, height: 1000)))
    #expect(big.width == StickerLibrary.maxSide && big.height == StickerLibrary.maxSide)
    #expect(try StickerLibrary.prepared(padded(side: 20, box: .zero)) == nil)
}

@Test func aBlankPictureIsntAdded() throws {
    let library = try emptyLibrary()
    #expect(throws: StickerLibrary.LibraryError.empty) { try library.add(padded(side: 20, box: .zero)) }
    #expect(library.ids().isEmpty)
}

@Test func aFileThatIsntAnImageIsntAdded() throws {
    let library = try emptyLibrary()
    let folder = try temporaryFolder()
    let text = folder.appendingPathComponent("notes.png")
    try Data("not a picture".utf8).write(to: text)
    #expect(throws: StickerLibrary.LibraryError.notAnImage) { try library.add(fileAt: text) }
    let picture = folder.appendingPathComponent("logo.png")
    try #require(ImageCodec.data(from: try twoTone(width: 30, height: 30), scale: 1)).write(to: picture)
    let id = try library.add(fileAt: picture)
    #expect(library.ids() == [id])
}

@Test func removingAStickerDeletesItsFile() throws {
    let library = try emptyLibrary()
    let first = try library.add(twoTone(width: 20, height: 20))
    let second = try library.add(twoTone(width: 20, height: 20))
    #expect(Set(library.ids()) == [first, second])
    library.remove(first)
    #expect(!library.contains(first))
    #expect(library.ids() == [second])
    #expect(library.image(for: first) == nil)
    library.remove(UUID())
    #expect(library.ids() == [second])
}

@Test func otherFilesInTheFolderAreLeftOut() throws {
    let library = try emptyLibrary()
    let id = try library.add(twoTone(width: 20, height: 20))
    try Data("x".utf8).write(to: library.folder.appendingPathComponent("readme.txt"))
    #expect(library.ids() == [id])
}

@Test func yourStickerDrawsUprightFromTheLibraryAndFallsBackWhenItsFileIsGone() throws {
    let library = try emptyLibrary()
    StickerArt.library = library
    let id = try library.add(twoTone(width: 40, height: 40))
    let gif = library.folder.deletingLastPathComponent().appendingPathComponent("two.gif")
    try twoFrameGIF().write(to: gif)
    let moving = try library.add(fileAt: gif)
    let gifSticker = try #require(Annotation.placing(Sticker(.mine(moving)), side: 64, centeredAt: .zero))
    guard case let .image(picture, _) = gifSticker.kind else {
        Issue.record("expected a picture")
        return
    }
    #expect(picture.animation?.delays.count == 2)
    let sticker = Sticker(.mine(id))
    #expect(StickerArt.canDraw(sticker))
    #expect(!sticker.takesTint)
    let drawn = try #require(StickerArt.image(of: sticker, side: 64))
    #expect(try pixel(drawn, 32, 10) == [1, 0, 0, 1])
    #expect(try pixel(drawn, 32, 54) == [0, 0, 1, 1])

    let placed = try #require(Annotation.placing(sticker, side: 64, centeredAt: CGPoint(x: 100, y: 100)))
    library.remove(id)
    #expect(!StickerArt.canDraw(sticker))
    let probe = try #require(CGContext.bitmap(width: 8, height: 8, format: .sRGB))
    #expect(AnnotationRenderer.stickerPicture(sticker, in: placed.bounds, ctx: probe) == nil)
    var doc = EditorDocument(base: solidImage(width: 200, height: 200))
    doc.annotations = [placed]
    let flat = try #require(AnnotationRenderer.flatten(doc))
    #expect(try pixel(flat, 100, 124) == [0, 0, 1, 1])
}

private func twoFrameGIF() throws -> Data {
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, 2, nil))
    for image in [try twoTone(width: 40, height: 40), try twoTone(width: 40, height: 20)] {
        CGImageDestinationAddImage(destination, image, nil)
    }
    #expect(CGImageDestinationFinalize(destination))
    return data as Data
}
