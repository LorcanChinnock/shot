import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private func sticker(side: CGFloat = 100, at centre: CGPoint = CGPoint(x: 200, y: 150)) throws -> Annotation {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(.shot(.check)), side: side, centeredAt: centre)
    let id = try #require(added)
    return try #require(doc.annotations.first { $0.id == id })
}

private func roundTrip(_ annotation: Annotation) throws -> (back: Annotation, object: [String: Any]) {
    let data = try JSONEncoder().encode(annotation)
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    return (try JSONDecoder().decode(Annotation.self, from: data), object)
}

private func near(_ a: CGPoint, _ b: CGPoint) -> Bool {
    hypot(a.x - b.x, a.y - b.y) < 0.001
}

@Test func aTurnIsSavedOnlyWhenTheStickerIsTurned() throws {
    var turned = try sticker()
    #expect(!(try roundTrip(turned).object.keys.contains("turn")))
    turned.turn = .pi / 6
    let (back, object) = try roundTrip(turned)
    #expect(object.keys.contains("turn"))
    #expect(abs(back.turn - .pi / 6) < 1e-9)
    #expect(back == turned)
    turned.turn = 2 * .pi
    #expect(!turned.isTurned)
}

@Test func onlyPicturesKeepATurn() throws {
    var arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 40, y: 40)), color: RGBA(1, 0, 0), lineWidth: 4)
    arrow.turn = 1
    #expect(arrow.turn == 0)
    var object = try roundTrip(arrow).object
    object["turn"] = 1
    let decoded = try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(decoded.turn == 0)
    #expect(try sticker().takesTurn)
    var picture = try sticker()
    picture.sticker = nil
    #expect(!picture.takesTurn)
}

@Test func theRotateHandleSitsAboveTheTopEdgeAndTurnsWithIt() throws {
    var turned = try sticker()
    let stem = try #require(turned.turnStem(tolerance: 5))
    #expect(near(stem.from, CGPoint(x: 200, y: 100)))
    #expect(near(stem.to, CGPoint(x: 200, y: 80)))
    #expect(turned.handle(at: CGPoint(x: 201, y: 81), tolerance: 5) == .turn)
    #expect(turned.handleReach(tolerance: 5).minY == 75)

    turned.turn = .pi / 2
    let side = try #require(turned.turnStem(tolerance: 5))
    #expect(near(side.from, CGPoint(x: 250, y: 150)))
    #expect(near(side.to, CGPoint(x: 270, y: 150)))
    #expect(near(turned.handles[0].point, CGPoint(x: 250, y: 100)))
}

@Test func draggingTheRotateHandleTurnsAroundTheCentreAndShiftSnaps() throws {
    var turned = try sticker()
    turned.resize(.turn, to: CGPoint(x: 300, y: 150))
    #expect(abs(turned.turn - .pi / 2) < 1e-9)
    #expect(turned.bounds == CGRect(x: 150, y: 100, width: 100, height: 100))
    turned.resize(.turn, to: CGPoint(x: 300, y: 140), constrain: true)
    #expect(abs(turned.turn - .pi / 2) < 1e-9)
    turned.resize(.turn, to: CGPoint(x: 300, y: 140))
    #expect(turned.turn < .pi / 2)
}

@Test func aTurnedStickerIsHitOnItsTurnedShape() throws {
    var turned = try sticker()
    turned.turn = .pi / 4
    #expect(turned.hitTest(CGPoint(x: 268, y: 150), tolerance: 0))
    #expect(!turned.hitTest(CGPoint(x: 245, y: 105), tolerance: 0))
    #expect(turned.paintedBounds.width > 141)
}

@Test func resizingATurnedStickerKeepsTheOppositeCornerInPlace() throws {
    var turned = try sticker()
    turned.turn = .pi / 6
    let corners = turned.turnedCorners
    let dragged = CGPoint(x: corners[2].x + 30, y: corners[2].y + 30)
    turned.resize(.bottomRight, to: dragged)
    #expect(turned.bounds.width == turned.bounds.height)
    #expect(turned.bounds.width > 100)
    #expect(near(turned.turnedCorners[0], corners[0]))

    var centred = try sticker()
    centred.turn = .pi / 6
    centred.resize(.bottomRight, to: dragged, fromCenter: true)
    #expect(near(centred.bounds.centre, CGPoint(x: 200, y: 150)))
}

@Test func theRendererDrawsATurnedPicture() throws {
    var doc = EditorDocument(base: solidImage(width: 100, height: 100))
    let blue = try #require(CGContext.bitmap(width: 8, height: 8, format: .sRGB))
    blue.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    blue.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
    var mine = Annotation(kind: .image(AnnotationImage(try #require(blue.makeImage())), rect: CGRect(x: 30, y: 30, width: 40, height: 40)), color: RGBA(0, 0, 0), lineWidth: 0)
    mine.sticker = Sticker(.mine(UUID()))
    mine.style = ObjectStyle()
    mine.turn = .pi / 4
    doc.annotations = [mine]
    let flat = try #require(AnnotationRenderer.flatten(doc))
    let pastTheStraightEdge = try pixelBytes(flat, 76, 50)
    #expect(pastTheStraightEdge[2] > 200 && pastTheStraightEdge[0] < 60)
    let straightCorner = try pixelBytes(flat, 68, 68)
    #expect(straightCorner[2] < 200 || straightCorner[0] > 60)
}

@Test func aVideoStickerShowsItsTurnSoItsHandlesFollowIt() throws {
    var clip = AnnotationClip(annotation: try sticker(), start: 0, duration: 3)
    clip.transform.rotation = .pi / 2
    let shown = clip.shown(atTimeline: 1)
    #expect(abs(shown.turn - .pi / 2) < 1e-9)
    #expect(clip.storing(shown) == clip.annotation)
    let stem = try #require(shown.turnStem(tolerance: 5))
    #expect(near(stem.to, CGPoint(x: 270, y: 150)))

    var turned = shown
    turned.resize(.turn, to: CGPoint(x: 200, y: 300), constrain: true)
    #expect(abs(clip.rotation(for: turned) - .pi) < 1e-9)

    var moved = shown
    moved.offset(by: CGVector(dx: 10, dy: 0))
    #expect(clip.storing(moved).turn == 0)
    #expect(clip.storing(moved).bounds.minX == 160)
}

@Test func onlyAVideoStickerTakesItsTurnOntoTheCanvas() {
    var clip = AnnotationClip(annotation: Annotation(kind: .shape(.rectangle, rect: CGRect(x: 0, y: 0, width: 40, height: 40)), color: RGBA(1, 0, 0), lineWidth: 4), start: 0, duration: 3)
    clip.transform.rotation = 1
    #expect(clip.shown(atTimeline: 1) == clip.annotation)
}

@Test func aTurnedStickerAtTheEdgeGrowsTheCanvasToFitItsCorners() throws {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(.shot(.check)), side: 100, centeredAt: CGPoint(x: 349, y: 150))
    let id = try #require(added)
    let index = try #require(doc.annotations.firstIndex { $0.id == id })
    doc.grow(toFit: doc.annotations[index], margin: 0)
    #expect(doc.contentRect.maxX == 400)
    doc.annotations[index].turn = .pi / 4
    doc.grow(toFit: doc.annotations[index], margin: 0)
    #expect(doc.contentRect.maxX >= doc.annotations[index].bounds.turnedBox(by: .pi / 4).maxX)
    doc.shrinkPadding(margin: 0)
    #expect(doc.contentRect.maxX >= doc.annotations[index].bounds.turnedBox(by: .pi / 4).maxX)
}
