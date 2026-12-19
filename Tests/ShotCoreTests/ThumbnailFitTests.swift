import CoreGraphics
import Testing
@testable import ShotCore

private let tile = CGSize(width: 160, height: 120)
private let card = CGSize(width: 280, height: 158)

@Test(arguments: [
    (CGSize(width: 494, height: 140), tile, true),
    (CGSize(width: 494, height: 140), card, true),
    (CGSize(width: 1920, height: 1080), tile, false),
    (CGSize(width: 1920, height: 1080), card, false),
    (CGSize(width: 1350, height: 572), card, false),
    (CGSize(width: 307, height: 307), tile, false),
    (CGSize(width: 812, height: 2168), tile, false),
    (CGSize.zero, tile, false),
    (CGSize(width: 494, height: 140), CGSize.zero, false),
])
func onlyACaptureFarWiderThanItsTileShowsWhole(image: CGSize, frame: CGSize, whole: Bool) {
    #expect(ThumbnailFit.showsWhole(image, in: frame) == whole)
}

@Test func theLimitIsWhereFillingShowsFiveEighthsOfTheWidth() {
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 256, height: 120), in: tile))
    #expect(ThumbnailFit.showsWhole(CGSize(width: 257, height: 120), in: tile))
}
