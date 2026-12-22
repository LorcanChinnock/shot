import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let canvas = CGSize(width: 640, height: 360)
private let overlay = ImportedMedia(source: URL(fileURLWithPath: "/tmp/overlay.mov"), duration: 4, size: CGSize(width: 64, height: 36), hasAudio: true)

private func project() -> Project {
    Project(source: URL(fileURLWithPath: "/tmp/recording.mov"), duration: 10, canvasSize: canvas, hasAudio: true)
}

private func withOverlay() throws -> (project: Project, id: UUID) {
    let (imported, id) = try #require(project().importing(overlay, at: 2))
    return (imported, id)
}

@Test func theFrameCropIsTakenOffWhileItIsAdjusted() {
    let cropped = project().setting(frameCrop: CGRect(x: 0, y: 0, width: 320, height: 180))
    #expect(cropped.frameCrop != nil)
    #expect(cropped.showing(cropping: .frame).frameCrop == nil)
    #expect(cropped.showing(cropping: nil) == cropped)
}

@Test func aClipCropIsTakenOffWhileItIsAdjusted() throws {
    let (imported, id) = try withOverlay()
    let visible = CGRect(x: 0, y: 0, width: 32, height: 18)
    let cropped = try #require(imported.applying(cropDraft: visible, bounds: CGRect(x: 0, y: 0, width: 64, height: 36), to: .clip(id)))
    #expect(cropped.clip(id)?.crop != nil)
    #expect(cropped.showing(cropping: .clip(id)).clip(id)?.crop == nil)
}

@Test func showingACropOfAClipThatIsGoneChangesNothing() {
    let original = project()
    #expect(original.showing(cropping: .clip(UUID())) == original)
}

@Test func theFrameCropReachesTheCanvasAndAClipCropItsWholePicture() throws {
    let (imported, id) = try withOverlay()
    #expect(imported.cropBounds(of: .frame) == CGRect(origin: .zero, size: canvas))
    #expect(imported.cropBounds(of: .clip(id)) == CGRect(x: 0, y: 0, width: 64, height: 36))
    #expect(imported.cropBounds(of: .clip(UUID())) == nil)
    #expect(imported.cropBounds(of: nil) == nil)
}

@Test func applyingACropSetsItOnlyWhenItsTargetIsThere() {
    let draft = CGRect(x: 10, y: 10, width: 320, height: 180)
    #expect(project().applying(cropDraft: draft, bounds: CGRect(origin: .zero, size: canvas), to: .frame)?.frameCrop == draft)
    #expect(project().applying(cropDraft: CGRect(x: 0, y: 0, width: 10, height: 10), bounds: CGRect(x: 0, y: 0, width: 20, height: 20), to: .clip(UUID())) == nil)
}

private func clipOwner(annotation: Bool) throws -> (project: Project, id: UUID) {
    if annotation {
        let (annotated, id) = project().adding(annotation: box(), at: 2)
        return (annotated, id)
    }
    return try withOverlay()
}

@Test(arguments: [false, true])
func aRestoredProjectKeepsAClipItStillHasAndDropsOneItDoesNot(annotation: Bool) throws {
    let (owner, id) = try clipOwner(annotation: annotation)
    #expect(owner.keepingSelection(clip: id, keyframe: nil).clip == id)
    let elsewhere = project().keepingSelection(clip: id, keyframe: 1)
    #expect(elsewhere.clip == nil)
    #expect(elsewhere.keyframe == nil)
    let nothing = project().keepingSelection(clip: nil, keyframe: nil)
    #expect(nothing.clip == nil)
    #expect(nothing.keyframe == nil)
}

@Test(arguments: [false, true])
func aRestoredProjectKeepsAKeyframeItStillHasAndDropsOneItDoesNot(annotation: Bool) throws {
    let (start, id) = try clipOwner(annotation: annotation)
    let owner = try #require(start.togglingKeyframe(.scale, ofClip: id, at: 3))
    let keyframe = try #require(owner.animation(ofClip: id)?.scale.first?.time)
    #expect(owner.keepingSelection(clip: id, keyframe: keyframe).keyframe == keyframe)
    #expect(owner.keepingSelection(clip: id, keyframe: keyframe + 1).keyframe == nil)
}

private let selections: [(Double, Double, Range<Double>?, Double)] = [
    (2, 5, 2..<5, 5),
    (5, 2, 2..<5, 2),
    (-3, 14, 0..<10, 10),
    (4, 4, nil, 4),
    (12, 20, nil, 10),
]

@Test(arguments: selections)
func aSelectionRunsBetweenTwoTimesWithinTheTimeline(from: Double, to: Double, range: Range<Double>?, shown: Double) {
    let selection = TimelineSelection.range(from: from, to: to, duration: 10)
    #expect(selection.range == range)
    #expect(selection.shownTime == shown)
}

private func box() -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: CGRect(x: 100, y: 100, width: 100, height: 60)), color: RGBA.presets[0], lineWidth: 4)
}
