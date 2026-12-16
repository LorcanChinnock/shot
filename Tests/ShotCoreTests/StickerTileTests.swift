import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private func whitePixels(_ image: CGImage) throws -> Int {
    let bitmap = try #require(Bitmap(image))
    var count = 0
    for y in 0..<bitmap.height {
        for x in 0..<bitmap.width {
            let offset = bitmap.pixels.startIndex + y * bitmap.bytesPerRow + x * 4
            if bitmap.pixels[offset] > 200, bitmap.pixels[offset + 1] > 200, bitmap.pixels[offset + 2] > 200, bitmap.pixels[offset + 3] > 200 {
                count += 1
            }
        }
    }
    return count
}

@Test func aPickerTileShowsTheStickerWithItsWhiteEdge() throws {
    let sticker = Sticker(.shot(.pin))
    let plain = try #require(StickerArt.image(of: sticker, side: 64))
    let tile = try #require(StickerArt.tileImage(of: sticker, side: 64))
    #expect(tile.width == 64 && tile.height == 64)
    #expect(try whitePixels(tile) > whitePixels(plain) + 40)
}

@Test func aPickerTileIsSeeThroughAtItsCorners() throws {
    let tile = try #require(StickerArt.tileImage(of: Sticker(.shot(.check)), side: 64))
    let bitmap = try #require(Bitmap(tile))
    #expect(bitmap.pixels[bitmap.pixels.startIndex + 3] == 0)
}
