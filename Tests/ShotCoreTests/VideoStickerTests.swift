import Foundation
import Testing
@testable import ShotCore

private func project() -> Project {
    Project(source: URL(fileURLWithPath: "/tmp/recording.mov"), duration: 10, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: false)
}

private let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)

@Test func aStickerIsPlacedAtThePlayheadForThreeSeconds() throws {
    let added = project().adding(sticker: Sticker(.shot(.check)), at: 2, in: frame, scale: 2)
    let (placed, id) = try #require(added)
    let clip = try #require(placed.annotationClip(id))
    #expect(clip.start == 2 && clip.duration == 3)
    #expect(clip.annotation.sticker == Sticker(.shot(.check)))
    #expect(clip.annotation.hasEdge)
    let side = Sticker.placementSide(visible: frame.size, documentScale: 2)
    #expect(clip.annotation.bounds.size == CGSize(width: side, height: side))
    #expect(abs(clip.annotation.bounds.midX - frame.midX) <= 1 && abs(clip.annotation.bounds.midY - frame.midY) <= 1)
}

@Test func aStickerPopsInByDefault() throws {
    #expect(AnimationPreset.stickerDefault == .pop)
    let added = project().adding(sticker: Sticker(.emoji("🎉")), at: 0, in: frame, scale: 2)
    let (placed, id) = try #require(added)
    let clip = try #require(placed.annotationClip(id))
    let popped = ClipAnimation().applying(.pop, length: clip.duration, base: clip.propertyValues, canvas: placed.canvasSize)
    #expect(clip.animation == popped)
    #expect(!clip.animation.scale.isEmpty)
}

@Test func aStickerNearTheEndStopsWhereTheRecordingDoes() throws {
    let added = project().adding(sticker: Sticker(.shot(.new)), at: 9, in: frame, scale: 2)
    let (placed, id) = try #require(added)
    #expect(placed.annotationClip(id)?.duration == 1)
}

@Test func videoFramesDrawAStickerFromItsStoredPicture() throws {
    let added = project().adding(sticker: Sticker(.emoji("👍")), at: 0, in: frame, scale: 2)
    let (placed, id) = try #require(added)
    let clip = try #require(placed.annotationClip(id))
    let shown = FrameLayers.layers(of: [FrameLayers.Source<String>.annotation(clip)], at: 1, hidden: [], drawn: [], clipStyles: [:])
    guard case let .annotations(items)? = shown.first, let item = items.first else {
        Issue.record("expected the sticker")
        return
    }
    #expect(item.annotation.sticker == nil)
    #expect(item.annotation.id == clip.annotation.id)
    let stored = clip.annotation.withStoredPicture
    #expect(stored.kind == clip.annotation.kind)
    #expect(stored.style == clip.annotation.style)
}

@Test func tintingAStickerRedrawsItsStoredPicture() throws {
    let sticker = try #require(Annotation.placing(Sticker(.shot(.star)), side: 96, centeredAt: CGPoint(x: 100, y: 100)))
    let tinted = try #require(sticker.tintingSticker(RGBA.presets[0]))
    #expect(tinted.sticker?.tint == RGBA.presets[0])
    #expect(tinted.bounds == sticker.bounds)
    #expect(tinted.id == sticker.id)
    guard case let .image(before, _) = sticker.kind, case let .image(after, _) = tinted.kind else {
        Issue.record("expected images")
        return
    }
    #expect(before != after)
    #expect(sticker.tintingSticker(nil) == nil)
    let emoji = try #require(Annotation.placing(Sticker(.emoji("👍")), side: 96, centeredAt: .zero))
    #expect(emoji.tintingSticker(RGBA.presets[0]) == nil)
}

@Test func aPlacedStickerHasFinishedPoppingInAtItsEntranceEnd() throws {
    let added = project().adding(sticker: Sticker(.shot(.check)), at: 2, in: frame, scale: 2)
    let (placed, id) = try #require(added)
    let clip = try #require(placed.annotationClip(id))
    let end = clip.animation.entranceEnd
    #expect(end > 0 && end <= clip.duration)
    #expect(clip.animation.values(at: 0, base: clip.propertyValues).opacity == 0)
    #expect(clip.animation.values(at: end, base: clip.propertyValues) == clip.propertyValues)
}

@Test func aClipWithNoEntranceIsShownFromItsStart() {
    #expect(ClipAnimation().entranceEnd == 0)
}
