import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private func picture(width: Int, height: Int, opaque: CGRect) -> CGImage {
    let ctx = CGContext.bitmap(width: width, height: height, format: .sRGB)!
    ctx.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
    ctx.fill(CGRect(x: opaque.minX, y: CGFloat(height) - opaque.maxY, width: opaque.width, height: opaque.height))
    return ctx.makeImage()!
}

private func placed(_ image: CGImage, at rect: CGRect, style: ObjectStyle = ObjectStyle()) -> Annotation {
    var annotation = Annotation(kind: .image(AnnotationImage(image), rect: rect), color: RGBA(0, 0, 0), lineWidth: 0)
    annotation.style = style
    return annotation
}

private func document(visiblePixelsOnly: Bool) -> EditorDocument {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    doc.growsForVisiblePixelsOnly = visiblePixelsOnly
    return doc
}

private let marginedPicture = picture(width: 100, height: 100, opaque: CGRect(x: 20, y: 10, width: 60, height: 70))

@Test func aPictureKnowsWhereItsVisiblePixelsAre() {
    #expect(AnnotationImage(marginedPicture).visiblePixels == CGRect(x: 20, y: 10, width: 60, height: 70))
    #expect(AnnotationImage(solidImage(width: 30, height: 20)).visiblePixels == CGRect(x: 0, y: 0, width: 30, height: 20))
    #expect(AnnotationImage(picture(width: 10, height: 10, opaque: .zero)).visiblePixels == nil)
}

@Test func aLargePictureIsSampledButItsVisiblePixelsStillCoverTheArt() throws {
    let art = CGRect(x: 301, y: 517, width: 1203, height: 911)
    let visible = try #require(AnnotationImage(picture(width: 2000, height: 1600, opaque: art)).visiblePixels)
    #expect(visible.contains(art))
    #expect(visible.insetBy(dx: 10, dy: 10).width < art.width)
    #expect(visible.insetBy(dx: 10, dy: 10).height < art.height)
}

@Test func theVisibleRectFollowsThePictureOntoTheCanvasAndThroughACrop() {
    var annotation = placed(marginedPicture, at: CGRect(x: 0, y: 0, width: 200, height: 200))
    #expect(annotation.visibleImageRect == CGRect(x: 40, y: 20, width: 120, height: 140))
    guard case let .image(image, _) = annotation.kind else {
        Issue.record("Not a picture")
        return
    }
    annotation.kind = .image(image, rect: CGRect(x: 0, y: 0, width: 100, height: 100))
    annotation.imageCrop = ImageCrop(left: 0.5, top: 0, right: 0, bottom: 0.5)
    #expect(annotation.visibleImageRect == CGRect(x: 0, y: 20, width: 60, height: 80))
}

@Test func anOpaquePictureReachesAsFarAsItsBox() {
    let annotation = placed(solidImage(width: 50, height: 50), at: CGRect(x: 10, y: 10, width: 50, height: 50), style: ObjectStyle(shadow: ShadowPreset.soft.shadow(scale: 1)))
    #expect(annotation.canvasReach(visiblePixelsOnly: true) == CanvasReach(shape: annotation.shapeBounds, painted: annotation.paintedBounds))
}

@Test func withTheSettingOffTheSeeThroughMarginStillGrowsTheCanvas() {
    var doc = document(visiblePixelsOnly: false)
    doc.annotations.append(placed(marginedPicture, at: CGRect(x: 310, y: 100, width: 100, height: 100)))
    doc.grow(toFit: doc.annotations[0], margin: 0)
    #expect(doc.contentRect.maxX == 410)
}

@Test func theSeeThroughMarginOfAPictureDoesNotGrowTheCanvas() {
    var doc = document(visiblePixelsOnly: true)
    doc.annotations.append(placed(marginedPicture, at: CGRect(x: 310, y: 100, width: 100, height: 100)))
    doc.grow(toFit: doc.annotations[0], margin: 16)
    #expect(doc.contentRect == doc.fullRect)
}

@Test func theCanvasGrowsOnlyAsFarAsThePicturesVisiblePixels() {
    var doc = document(visiblePixelsOnly: true)
    doc.annotations.append(placed(marginedPicture, at: CGRect(x: 340, y: 100, width: 100, height: 100)))
    doc.grow(toFit: doc.annotations[0], margin: 16)
    #expect(doc.contentRect.maxX == 436)
}

@Test func aStickersEdgeAndShadowAreMeasuredFromItsArtNotItsSquare() throws {
    var doc = document(visiblePixelsOnly: true)
    let added = doc.addSticker(Sticker(.shot(.new)), side: 120, centeredAt: CGPoint(x: 200, y: 265))
    let id = try #require(added)
    let sticker = try #require(doc.annotations.first { $0.id == id })
    let reach = sticker.canvasReach(visiblePixelsOnly: true)
    #expect(reach.shape.minY > sticker.shapeBounds.minY)
    #expect(reach.shape.maxY < sticker.shapeBounds.maxY)
    #expect(reach.painted.maxY < sticker.paintedBounds.maxY)
    #expect(doc.contentRect.maxY == 300)
}

@Test func aTurnedPictureTurnsItsVisiblePixelsAroundThePicturesCentre() throws {
    var annotation = placed(picture(width: 100, height: 100, opaque: CGRect(x: 0, y: 0, width: 50, height: 50)), at: CGRect(x: 0, y: 0, width: 100, height: 100))
    annotation.turn = .pi / 2
    let shape = annotation.canvasReach(visiblePixelsOnly: true).shape
    #expect(abs(shape.minX - 50) < 0.001)
    #expect(abs(shape.minY - 0) < 0.001)
    #expect(abs(shape.width - 50) < 0.001)
    #expect(abs(shape.height - 50) < 0.001)
}

@Test func shrinkingAndFittingTheCanvasIgnoreTheSeeThroughMarginToo() {
    var doc = document(visiblePixelsOnly: true)
    doc.annotations.append(placed(marginedPicture, at: CGRect(x: 340, y: 100, width: 100, height: 100)))
    doc.contentRect = CGRect(x: 0, y: 0, width: 500, height: 300)
    doc.shrinkPadding(margin: 16)
    #expect(doc.contentRect.maxX == 436)
    doc.fitToContent(margin: 16)
    #expect(doc.contentRect.maxX == 436)
}

@Test(arguments: [Border.Kind.solid, .hairline])
func aFrameBorderIsMeasuredAroundTheWholePicture(kind: Border.Kind) {
    let style = ObjectStyle(border: Border(kind: kind, lineWidth: 4, color: RGBA(1, 1, 1)))
    let annotation = placed(marginedPicture, at: CGRect(x: 310, y: 100, width: 100, height: 100), style: style)
    #expect(annotation.canvasReach(visiblePixelsOnly: true) == CanvasReach(shape: annotation.shapeBounds, painted: annotation.paintedBounds))
}
