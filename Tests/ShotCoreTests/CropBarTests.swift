import CoreGraphics
import Testing
@testable import ShotCore

private let bar = CGSize(width: 460, height: 38)
private let foot = CGSize(width: 270, height: 34)

@Test(arguments: [
    (CGFloat(1_200), CGPoint(x: 370, y: 646)),
    (CGFloat(900), CGPoint(x: 424, y: 646)),
    (CGFloat(700), CGPoint(x: 120, y: 604)),
])
func theCropBarSitsCentredAtTheFootThenMovesRightThenAboveTheFoot(canvasWidth: CGFloat, expected: CGPoint) {
    #expect(CropBar.origin(bar: bar, in: CGSize(width: canvasWidth, height: 700), foot: foot) == expected)
}

@Test func aCanvasNarrowerThanTheCropBarKeepsItAtTheInset() {
    let origin = CropBar.origin(bar: bar, in: CGSize(width: 300, height: 500), foot: foot)
    #expect(origin.x == 16)
}

@Test func theFittedImageClearsTheBar() {
    let canvas = CGSize(width: 1_200, height: 700)
    let origin = CropBar.origin(bar: bar, in: canvas, foot: foot)
    #expect(CropBar.clearance(origin: origin, in: canvas) >= bar.height)
    #expect(CropBar.clearance(origin: CGPoint(x: 0, y: 800), in: canvas) == 0)
}

@Test func theFramesSizeIsTheWholePixelsTheCropKeeps() {
    let content = CGRect(x: 0, y: 0, width: 200, height: 100)
    let draft = CGRect(x: 10.4, y: 20.6, width: 50.2, height: 30)
    #expect(CropBar.keptSize(draft: draft, croppingImage: false, contentRect: content) == CGSize(width: 51, height: 31))
    let past = CGRect(x: 150, y: 50, width: 100, height: 100)
    #expect(CropBar.keptSize(draft: past, croppingImage: false, contentRect: content) == CGSize(width: 50, height: 50))
}

@Test func aPlacedImagesSizeIsTheDraftAsItIs() {
    let draft = CGRect(x: 10.4, y: 20.6, width: 50.2, height: 30)
    #expect(CropBar.keptSize(draft: draft, croppingImage: true, contentRect: .zero) == draft.size)
}

@Test func theVideoCropBarShowsTheFrameAsItExports() {
    let size = CropBar.keptSize(videoDraft: CGRect(x: 10, y: 10, width: 641, height: 359), croppingFrame: true, canvas: CGSize(width: 1280, height: 720))
    #expect(Int(size.width) % 2 == 0 && Int(size.height) % 2 == 0)
    #expect(abs(size.width - 641) <= 1 && abs(size.height - 359) <= 1)
}

@Test func theVideoCropBarShowsAClipsPixelsAsTheyAre() {
    let size = CropBar.keptSize(videoDraft: CGRect(x: 100, y: 50, width: 801, height: 451), croppingFrame: false, canvas: CGSize(width: 1280, height: 720))
    #expect(size == CGSize(width: 801, height: 451))
}

@Test func cropMarksPutAnLOnEachCornerAndABarCentredOnEachSide() {
    let crop = CGRect(x: 100, y: 100, width: 300, height: 200)
    #expect(CropMarks.corners(of: crop).count == 4)
    let bars = CropMarks.bars(of: crop)
    #expect(bars.count == 4)
    #expect(bars.allSatisfy { $0.intersects(crop) && !crop.contains($0) })
    #expect(abs(bars[0].midX - crop.midX) <= 0.5 && abs(bars[2].midY - crop.midY) <= 0.5)
}

@Test func cropMarksLeaveOutBarsOnShortSides() {
    let bars = CropMarks.bars(of: CGRect(x: 0, y: 0, width: 300, height: 62))
    #expect(bars.count == 2)
    #expect(bars.allSatisfy { $0.width == CropMarks.barLength })
    #expect(CropMarks.bars(of: CGRect(x: 0, y: 0, width: 40, height: 40)).isEmpty)
}
