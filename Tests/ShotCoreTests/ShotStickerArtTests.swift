import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import ShotCore

private let snapshotSide = 128
private let darkTint = RGBA(hex: 0x1F3A93)
private let snapshotFolder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures/Stickers")

struct StickerSnapshot: CustomTestStringConvertible, Sendable {
    let sticker: ShotSticker
    let dark: Bool

    var tint: RGBA? { dark ? darkTint : nil }
    var fileName: String { "\(sticker.rawValue)\(dark ? "-dark" : "").png" }
    var testDescription: String { fileName }

    static let all = ShotSticker.allCases.flatMap { [StickerSnapshot(sticker: $0, dark: false), StickerSnapshot(sticker: $0, dark: true)] }
}

private func rendered(_ snapshot: StickerSnapshot) throws -> Bitmap {
    let image = try #require(StickerArt.image(of: Sticker(.shot(snapshot.sticker), tint: snapshot.tint), side: snapshotSide))
    return try #require(Bitmap(image))
}

private func reference(_ snapshot: StickerSnapshot) throws -> Bitmap {
    let url = snapshotFolder.appendingPathComponent(snapshot.fileName)
    let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    return try #require(Bitmap(image))
}

private func shareOfPixelsThatDiffer(_ first: Bitmap, _ second: Bitmap, by threshold: Int) -> Double {
    let left = [UInt8](first.pixels), right = [UInt8](second.pixels)
    let pixels = first.width * first.height
    var differing = 0
    for pixel in 0..<pixels {
        var gap = 0
        for channel in 0..<4 {
            let index = pixel * 4 + channel
            gap = max(gap, abs(Int(left[index]) - Int(right[index])))
        }
        if gap > threshold {
            differing += 1
        }
    }
    return Double(differing) / Double(pixels)
}

@Test(.disabled(if: ProcessInfo.processInfo.environment["RECORD_STICKERS"] == nil), arguments: StickerSnapshot.all)
func recordStickerReference(_ snapshot: StickerSnapshot) throws {
    let image = try #require(StickerArt.image(of: Sticker(.shot(snapshot.sticker), tint: snapshot.tint), side: snapshotSide))
    try FileManager.default.createDirectory(at: snapshotFolder, withIntermediateDirectories: true)
    try #require(ImageCodec.data(from: image, scale: 1)).write(to: snapshotFolder.appendingPathComponent(snapshot.fileName))
}

@Test(arguments: StickerSnapshot.all)
func everyShotStickerLooksTheSameAsItsReference(_ snapshot: StickerSnapshot) throws {
    let drawn = try rendered(snapshot)
    let expected = try reference(snapshot)
    #expect(drawn.width == expected.width && drawn.height == expected.height)
    #expect(shareOfPixelsThatDiffer(drawn, expected, by: 16) <= 0.002)
}

private func path(of part: ShotStickerArt.Part) throws -> CGPath? {
    switch part {
    case let .shape(data, _), let .fill(data, _), let .stroke(data, _, _): try SVGPath.path(data)
    case .label: nil
    }
}

private func shareOfSoftEdges(_ bitmap: Bitmap) -> Double {
    var painted = 0, soft = 0
    for index in 0..<(bitmap.width * bitmap.height) {
        let alpha = bitmap.pixels[bitmap.pixels.startIndex + index * 4 + 3]
        if alpha > 8 {
            painted += 1
        }
        if alpha > 8, alpha < 247 {
            soft += 1
        }
    }
    return painted == 0 ? 1 : Double(soft) / Double(painted)
}

@Test(arguments: ShotSticker.allCases)
func everyShotStickerIsVectorArtThatStaysSharp(_ sticker: ShotSticker) throws {
    let parts = ShotStickerArt.parts(of: sticker)
    #expect(!parts.isEmpty)
    let grid = CGRect(x: 0, y: 0, width: StickerArt.grid, height: StickerArt.grid)
    for part in parts {
        guard let path = try path(of: part) else {
            continue
        }
        #expect(!path.isEmpty)
        #expect(grid.contains(path.boundingBoxOfPath))
    }
    let small = try #require(StickerArt.image(of: Sticker(.shot(sticker)), side: 128))
    let large = try #require(StickerArt.image(of: Sticker(.shot(sticker)), side: 512))
    #expect(shareOfSoftEdges(try #require(Bitmap(large))) < shareOfSoftEdges(try #require(Bitmap(small))) / 2.5)
}

@Test(arguments: ShotStickerSet.labels.stickers)
func theRoomForALabelStaysClearOfItsShape(_ sticker: ShotSticker) throws {
    let parts = ShotStickerArt.parts(of: sticker)
    let shapes = try parts.compactMap { part -> CGPath? in
        guard case .shape = part else {
            return nil
        }
        return try path(of: part)
    }
    let outlines = shapes.map { $0.copy(strokingWithWidth: StickerArt.outlineWidth, lineCap: .round, lineJoin: .round, miterLimit: 1) }
    let body = try #require(shapes.first)
    let center = ShotStickerArt.labelCenter(of: sticker)
    let halfWidth = ShotStickerArt.labelRoom(of: sticker) / 2
    let halfCapHeight: CGFloat = 4.5
    for x in stride(from: center.x - halfWidth, through: center.x + halfWidth, by: 1) {
        for y in [center.y - halfCapHeight, center.y, center.y + halfCapHeight] {
            let point = CGPoint(x: x, y: y)
            #expect(body.contains(point), "\(sticker.rawValue) at \(point)")
            #expect(!outlines.contains { $0.contains(point) }, "\(sticker.rawValue) at \(point)")
        }
    }
}

@Test func aStickerFromANewerVersionOpensAsItsSavedPicture() throws {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(.shot(.star)), side: 100, centeredAt: CGPoint(x: 200, y: 150))
    let id = try #require(added)
    let saved = try #require(doc.annotations.first { $0.id == id })
    let encoded = try JSONEncoder().encode(saved)
    var object = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    for unknown: Any in [["shot": ["_0": "rocket"]], ["source": ["vector": ["_0": "M0 0 L1 1"]]], "rocket"] {
        object["sticker"] = unknown
        let opened = try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(opened.sticker == nil)
        #expect(opened.kind == saved.kind)
        #expect(opened.id == saved.id)
        doc.annotations = [opened]
        let flat = try #require(AnnotationRenderer.flatten(doc))
        let middle = try pixelBytes(flat, 200, 150)
        #expect(middle[0] > 200 && middle[1] > 150 && middle[2] < 120)
    }
}
