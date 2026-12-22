import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let canvas = CGSize(width: 640, height: 360)
private let overlay = ImportedMedia(source: URL(fileURLWithPath: "/tmp/overlay.mov"), duration: 4, size: CGSize(width: 64, height: 36), hasAudio: true)

private func project() -> Project {
    Project(source: recording, duration: 10, canvasSize: canvas, hasAudio: true)
}

private func withOverlay(at start: Double = 2) throws -> (project: Project, id: UUID) {
    let (imported, id) = try #require(project().importing(overlay, at: start))
    return (imported, id)
}

private func box() -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: CGRect(x: 100, y: 100, width: 100, height: 60)), color: RGBA.presets[0], lineWidth: 4)
}

@Test func settingAPropertyWithoutKeyframesChangesItForGood() throws {
    let (imported, id) = try withOverlay()
    var values = try #require(imported.values(ofClip: id, at: 3))
    values.scale = 0.5
    let changed = try #require(imported.setting(values: values, ofClip: id, at: 3))
    #expect(changed.clip(id)?.transform.scale == 0.5)
    #expect(changed.clip(id)?.animation.isEmpty == true)
    #expect(changed.values(ofClip: id, at: 2.1)?.scale == 0.5)
}

@Test func settingAPropertyThatHasKeyframesAddsOneAtTheTime() throws {
    var (imported, id) = try withOverlay()
    imported = try #require(imported.togglingKeyframe(.scale, ofClip: id, at: 2))
    var values = try #require(imported.values(ofClip: id, at: 4))
    values.scale = 2
    let changed = try #require(imported.setting(values: values, ofClip: id, at: 4))
    let animation = try #require(changed.clip(id)?.animation)
    #expect(animation.scale.map(\.time) == [0, 2] && animation.scale.map(\.value) == [1, 2])
    #expect(changed.clip(id)?.transform.scale == 1, "the plain value is untouched")
    #expect(changed.values(ofClip: id, at: 3)?.scale == 1.5)
}

@Test func settingOnlyChangesWhatDiffers() throws {
    var (imported, id) = try withOverlay()
    imported = try #require(imported.togglingKeyframe(.opacity, ofClip: id, at: 2))
    var values = try #require(imported.values(ofClip: id, at: 3))
    values.position = CGSize(width: 40, height: 0)
    let changed = try #require(imported.setting(values: values, ofClip: id, at: 3))
    #expect(changed.clip(id)?.transform.offset == CGSize(width: 40, height: 0))
    #expect(changed.clip(id)?.animation.position.isEmpty == true)
    #expect(changed.clip(id)?.animation.opacity.count == 1)
}

@Test func volumeIsClampedAndKeyframeableOnSound() throws {
    let (imported, _) = try withOverlay()
    let sound = imported.tracks[3].clips[0]
    var values = sound.propertyValues
    values.volume = 5
    #expect(imported.setting(values: values, ofClip: sound.id, at: 3)?.clip(sound.id)?.volume == 2)
}

@Test func togglingAKeyframeAddsThenRemovesIt() throws {
    let (imported, id) = try withOverlay()
    let added = try #require(imported.togglingKeyframe(.opacity, ofClip: id, at: 3))
    #expect(added.clip(id)?.animation.opacity == [Keyframe(time: 1, value: 1)])
    #expect(added.trimEdit == nil)
    let removed = try #require(added.togglingKeyframe(.opacity, ofClip: id, at: 3))
    #expect(removed.clip(id)?.animation.isEmpty == true)
}

@Test func keyframesBeforeTheClipStartLandOnItsFirstFrame() throws {
    let (imported, id) = try withOverlay()
    let added = try #require(imported.togglingKeyframe(.scale, ofClip: id, at: 0.5))
    #expect(added.clip(id)?.animation.scale.map(\.time) == [0])
}

@Test func keyframesCanBeEasedMovedAndRemovedByTime() throws {
    var (imported, id) = try withOverlay()
    imported = try #require(imported.togglingKeyframe(.scale, ofClip: id, at: 2))
    imported = try #require(imported.togglingKeyframe(.scale, ofClip: id, at: 4))
    imported = try #require(imported.settingEasing(.spring, ofClip: id, at: 0))
    #expect(imported.animation(ofClip: id)?.easing(at: 0) == .spring)
    imported = try #require(imported.movingKeyframes(ofClip: id, from: 2, to: 3))
    #expect(imported.animation(ofClip: id)?.scale.map(\.time) == [0, 3])
    imported = try #require(imported.movingKeyframes(ofClip: id, from: 3, to: 99))
    #expect(imported.animation(ofClip: id)?.scale.map(\.time) == [0, 4], "kept inside the clip")
    imported = try #require(imported.removingKeyframes(ofClip: id, at: 0))
    #expect(imported.animation(ofClip: id)?.scale.map(\.time) == [4])
}

@Test func splittingAClipSplitsItsKeyframesAndKeepsTheCurve() throws {
    var (imported, id) = try withOverlay(at: 0)
    imported = try #require(imported.togglingKeyframe(.opacity, ofClip: id, at: 0))
    var values = try #require(imported.values(ofClip: id, at: 4))
    values.opacity = 0
    imported = try #require(imported.setting(values: values, ofClip: id, at: 4))
    let split = try #require(imported.splitting(at: 2))
    let halves = split.tracks[2].clips
    #expect(halves.count == 2)
    #expect(halves[0].animation.opacity.map(\.time) == [0, 2] && abs(halves[0].animation.opacity.last!.value - 0.5) < 1e-9)
    #expect(halves[1].animation.opacity.map(\.time) == [0, 2] && abs(halves[1].animation.opacity.first!.value - 0.5) < 1e-9)
    #expect(abs((split.values(ofClip: halves[1].id, at: 3)?.opacity ?? 9) - 0.25) < 1e-9)
}

@Test func trimmingTheStartKeepsKeyframesOnTheSameFrames() throws {
    var (imported, id) = try withOverlay(at: 0)
    imported = try #require(imported.togglingKeyframe(.scale, ofClip: id, at: 3))
    let trimmed = try #require(imported.trimming(clip: id, .start, toTimeline: 1))
    #expect(trimmed.clip(id)?.animation.scale.map(\.time) == [2], "3 s in the timeline is 2 s into the trimmed clip")
}

@Test func trimmingAnAnnotationsStartShiftsItsKeyframesToo() throws {
    var (annotated, id) = project().adding(annotation: box(), at: 2)
    annotated = try #require(annotated.togglingKeyframe(.opacity, ofClip: id, at: 4))
    let trimmed = try #require(annotated.trimming(clip: id, .start, toTimeline: 3))
    #expect(trimmed.annotationClip(id)?.animation.opacity.map(\.time) == [1])
}

@Test func revealingDrawsPartOfAnArrowLineOrStroke() {
    let arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 100, y: 0)), color: RGBA.presets[0], lineWidth: 4)
    guard case let .arrow(_, end) = arrow.revealed(0.25).kind else {
        Issue.record("not an arrow")
        return
    }
    #expect(end == CGPoint(x: 25, y: 0))
    #expect(arrow.revealed(1) == arrow && arrow.revealed(7) == arrow)
    let line = Annotation(kind: .line(from: .zero, to: CGPoint(x: 0, y: 80)), color: RGBA.presets[0], lineWidth: 4)
    guard case let .line(_, lineEnd) = line.revealed(0.5).kind else {
        Issue.record("not a line")
        return
    }
    #expect(lineEnd == CGPoint(x: 0, y: 40))
    let shape = box()
    #expect(shape.revealed(0.1) == shape, "shapes are drawn whole")
}

@Test func revealingAStrokeKeepsPointsToTheLengthAlongIt() {
    let stroke = Annotation(kind: .freehand([CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100)]), color: RGBA.presets[0], lineWidth: 4)
    guard case let .freehand(points) = stroke.revealed(0.75).kind else {
        Issue.record("not a stroke")
        return
    }
    #expect(points == [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 50)])
    guard case let .freehand(none) = stroke.revealed(0).kind else {
        Issue.record("not a stroke")
        return
    }
    #expect(none.first == CGPoint(x: 0, y: 0) && none.count == 2 && none.last == none.first)
}

private func savedExample(_ name: String) throws -> Project {
    switch name {
    case "annotated":
        return project().adding(annotation: box(), at: 2).project
    case "keyframed":
        let (imported, id) = try withOverlay()
        return try #require(imported.togglingKeyframe(.scale, ofClip: id, at: 3))
    case "sped up":
        return try #require(project().setting(speed: 2, over: 2 ..< 6)).project
    case "edge animated":
        let (annotated, id) = project().adding(annotation: box(), at: 2)
        return try #require(annotated.setting(EdgeAnimation(preset: .wipe, side: .top), on: .entrance, ofClip: id))
    case "styled":
        let plain = project()
        let id = plain.main.clips[0].id
        let shadowed = try #require(plain.setting(style: ObjectStyle(shadow: ShadowPreset.float.shadow(scale: 1)), of: id))
        return try #require(shadowed.setting(cornerRadius: 24, of: id))
    default:
        return project()
    }
}

@Test(arguments: ["plain", "annotated", "keyframed", "sped up", "edge animated", "styled"])
func everyKindOfEditRoundTripsThroughJSON(_ example: String) throws {
    let saved = try savedExample(example)
    let decoded = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(saved))
    #expect(decoded == saved)
}

@Test func eachKindOfClipKeysItsOwnProperties() {
    let base = project()
    #expect(base.keyableProperties(ofClip: base.main.clips[0].id) == [.position, .scale, .rotation, .opacity])
    #expect(base.keyableProperties(ofClip: base.tracks[1].clips[0].id) == [.volume])
    let arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 50, y: 0)), color: RGBA(1, 0, 0), lineWidth: 4)
    let drawn = base.adding(annotation: arrow, at: 1)
    #expect(drawn.project.keyableProperties(ofClip: drawn.clip) == [.position, .scale, .rotation, .opacity, .reveal])
    let box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 0, y: 0, width: 20, height: 20)), color: RGBA(1, 0, 0), lineWidth: 4)
    let boxed = base.adding(annotation: box, at: 1)
    #expect(boxed.project.keyableProperties(ofClip: boxed.clip) == [.position, .scale, .rotation, .opacity])
    #expect(base.keyableProperties(ofClip: UUID()).isEmpty)
}

@Test func everyPropertyReadsAndWritesThroughOneAccessor() {
    var values = PropertyValues()
    var animation = ClipAnimation()
    for (index, property) in AnimatedProperty.allCases.enumerated() {
        let value: PropertyValue = property == .position ? .size(CGSize(width: index, height: 1)) : .number(Double(index) / 10)
        values[property] = value
        #expect(values[property] == value)
        animation.set(property, at: Double(index), to: values)
        #expect(animation.hasKeyframe(property, at: Double(index)))
        #expect(animation.values(at: Double(index), base: PropertyValues())[property] == value)
    }
    #expect(animation.times == AnimatedProperty.allCases.indices.map(Double.init))
    #expect(animation.removingKeyframes(at: 0).hasKeyframes(.position) == false)
    let (before, after) = animation.splitting(at: 2.5)
    #expect(before.times.last == 2.5)
    #expect(after.times.first == 0)
}
