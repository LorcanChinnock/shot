import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

@Test func aStickersSelectionSitsOnItsHandlesWithEdgeAndShadowOn() throws {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(.shot(.thumbsUp)), side: 100, centeredAt: CGPoint(x: 200, y: 150), scale: 2)
    let id = try #require(added)
    let sticker = try #require(doc.annotations.first { $0.id == id })
    #expect(sticker.style.border?.kind == .outline)
    #expect(sticker.style.shadow != nil)
    #expect(sticker.paintedBounds != sticker.bounds)
    #expect(sticker.selectionBounds == sticker.bounds)
    let corners = sticker.handles.map(\.point)
    #expect(corners.allSatisfy { $0.x == sticker.selectionBounds.minX || $0.x == sticker.selectionBounds.maxX })
}

@Test func aShadowOrGlowNeverWidensTheSelection() {
    let plain = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 50, y: 50, width: 100, height: 80)), color: RGBA(1, 0, 0), lineWidth: 6)
    var shadowed = plain
    shadowed.style = ObjectStyle(shadow: ShadowPreset.soft.shadow(scale: 2))
    #expect(shadowed.paintedBounds.width > plain.paintedBounds.width)
    #expect(shadowed.selectionBounds == plain.selectionBounds)
    #expect(plain.selectionBounds == plain.bounds.insetBy(dx: -6, dy: -6))
}

@Test func anArrowsSelectionStillTakesInItsHead() {
    let arrow = Annotation(kind: .arrow(from: CGPoint(x: 10, y: 10), to: CGPoint(x: 110, y: 10)), color: RGBA(1, 0, 0), lineWidth: 4)
    #expect(arrow.selectionBounds.contains(arrow.paintedBounds))
}
