import CoreGraphics
import Testing
@testable import ShotCore

private let tile = CGSize(width: 160, height: 120)
private let card = CGSize(width: 280, height: 158)

@Test func oneRowOfAWindowShowsWhole() {
    #expect(ThumbnailFit.showsWhole(CGSize(width: 494, height: 140), in: tile))
    #expect(ThumbnailFit.showsWhole(CGSize(width: 494, height: 140), in: card))
}

@Test func ordinaryCapturesFill() {
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 1920, height: 1080), in: tile))
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 1920, height: 1080), in: card))
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 1350, height: 572), in: card))
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 307, height: 307), in: tile))
}

@Test func tallCapturesFill() {
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 812, height: 2168), in: tile))
}

@Test func theLimitIsWhereFillingShowsFiveEighthsOfTheWidth() {
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 256, height: 120), in: tile))
    #expect(ThumbnailFit.showsWhole(CGSize(width: 257, height: 120), in: tile))
}

@Test func emptySizesFill() {
    #expect(!ThumbnailFit.showsWhole(.zero, in: tile))
    #expect(!ThumbnailFit.showsWhole(CGSize(width: 494, height: 140), in: .zero))
}
