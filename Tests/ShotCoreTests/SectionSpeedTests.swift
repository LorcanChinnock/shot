import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let voice = URL(fileURLWithPath: "/tmp/voice.m4a")

private func project(duration: Double = 10, hasAudio: Bool = true) -> Project {
    Project(source: recording, duration: duration, canvasSize: CGSize(width: 640, height: 360), hasAudio: hasAudio)
}

private func rect() -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: CGRect(x: 10, y: 10, width: 50, height: 30)), color: RGBA.presets[0], lineWidth: 4)
}

private func near(_ value: Double, _ expected: Double) -> Bool {
    abs(value - expected) < 0.001
}

@Test func aClipWithoutASpeedPlaysAtNormalSpeedAndWritesNothingNew() throws {
    let clip = Clip(source: recording, sourceDuration: 10)
    #expect(clip.speed == 1 && clip.length == 10)
    let json = try String(decoding: JSONEncoder().encode(clip), as: UTF8.self)
    #expect(!json.contains("rate"))
}

@Test func aSavedProjectFromBeforeSpeedsOpensAtNormalSpeed() throws {
    let original = project()
    let saved = try JSONEncoder().encode(original)
    #expect(!String(decoding: saved, as: UTF8.self).contains("rate"))
    let reopened = try JSONDecoder().decode(Project.self, from: saved)
    #expect(reopened == original)
    #expect(reopened.duration == 10 && reopened.main.clips.allSatisfy { $0.speed == 1 })
}

@Test func aSpeedSurvivesSavingAndOpening() throws {
    let fast = try #require(project().setting(speed: 2, over: 2 ..< 6)).project
    let reopened = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(fast))
    #expect(reopened == fast)
    #expect(reopened.main.clips.map(\.speed) == [1, 2, 1])
}

@Test func aSpeedMakesTheClipPlayForLessOrMoreTime() {
    var clip = Clip(source: recording, sourceDuration: 10, sourceStart: 2, sourceEnd: 6, start: 1)
    clip.speed = 2
    #expect(clip.length == 2 && clip.end == 3)
    #expect(clip.sourceTime(atTimeline: 2) == 4)
    #expect(clip.timeline(ofSource: 4) == 2)
    clip.speed = 0.5
    #expect(clip.length == 8 && clip.sourceTime(atTimeline: 3) == 3)
}

@Test func speedingUpASectionShortensTheTimelineAndKeepsTheSoundInStep() throws {
    let (fast, range) = try #require(project().setting(speed: 2, over: 2 ..< 6))
    #expect(near(fast.duration, 8) && near(range.upperBound, 4) && range.lowerBound == 2)
    #expect(fast.main.clips.map(\.speed) == [1, 2, 1])
    #expect(zip(fast.main.clips, fast.tracks[1].clips).allSatisfy { near($0.start, $1.start) && near($0.end, $1.end) && $0.speed == $1.speed })
    #expect(near(fast.main.clips[2].start, 4) && near(fast.main.clips[2].sourceStart, 6))
    #expect(fast.trimEdit == nil)
}

@Test func slowingASectionDownMakesItLonger() throws {
    let slow = try #require(project().setting(speed: 0.5, over: 4 ..< 6)).project
    #expect(near(slow.duration, 12))
    #expect(near(slow.main.clips[2].start, 8))
}

@Test func anOrdinaryEditStaysATrimEditUntilASpeedIsSet() throws {
    let original = project()
    #expect(original.trimEdit != nil)
    let back = try #require(original.setting(speed: 1, over: 2 ..< 6)).project
    #expect(back == original)
    let fast = try #require(original.setting(speed: 4, over: 2 ..< 6)).project
    #expect(fast.trimEdit == nil)
}

@Test func resettingASectionToNormalRestoresItsLength() throws {
    let (fast, range) = try #require(project().setting(speed: 4, over: 2 ..< 6))
    #expect(near(range.upperBound, 3))
    let (normal, restored) = try #require(fast.setting(speed: 1, over: range))
    #expect(near(normal.duration, 10) && near(restored.upperBound, 6))
    #expect(normal.main.clips.allSatisfy { $0.speed == 1 })
    #expect(normal.trimEdit != nil)
}

@Test func changingASpeedAgainRescalesFromWhereItIs() throws {
    let (twice, range) = try #require(project().setting(speed: 2, over: 2 ..< 6))
    let (four, _) = try #require(twice.setting(speed: 4, over: range))
    #expect(near(four.duration, 7))
    #expect(four.main.clips.map(\.speed) == [1, 4, 1])
}

@Test func theAnnotationsAfterASectionMoveAndOnesInsideItScale() throws {
    let (early, before) = project().adding(annotation: rect(), at: 0.5, duration: 1)
    let (inside, within) = early.adding(annotation: rect(), at: 3, duration: 2)
    let (annotated, after) = inside.adding(annotation: rect(), at: 8, duration: 1)
    let fast = try #require(annotated.setting(speed: 2, over: 2 ..< 6)).project
    #expect(fast.annotationClip(before)?.start == 0.5 && fast.annotationClip(before)?.duration == 1)
    #expect(near(fast.annotationClip(within)?.start ?? 0, 2.5) && near(fast.annotationClip(within)?.duration ?? 0, 1))
    #expect(near(fast.annotationClip(after)?.start ?? 0, 6) && fast.annotationClip(after)?.duration == 1)
}

@Test func anAnnotationAcrossTheSelectionEdgeKeepsItsKeyframesOnTheContent() throws {
    var (annotated, id) = project().adding(annotation: rect(), at: 0, duration: 10)
    var animation = ClipAnimation()
    animation.opacity = [Keyframe(time: 2, value: 0.2), Keyframe(time: 8, value: 0.8)]
    let index = try #require(annotated.tracks.firstIndex { $0.annotations.contains { $0.id == id } })
    annotated.tracks[index].annotations[0].animation = animation
    let fast = try #require(annotated.setting(speed: 2, over: 5 ..< 10)).project
    let times = try #require(fast.annotationClip(id)).animation.opacity.map(\.time)
    #expect(near(times[0], 2) && near(times[1], 6.5))
}

@Test func addedClipsAndVoiceoverInTheSectionAreSpedUpWithIt() throws {
    var combined = project()
    combined.tracks.append(Track(kind: .audio, clips: [Clip(source: voice, sourceDuration: 10, start: 1), Clip(source: voice, sourceDuration: 1, start: 8)]))
    let fast = try #require(combined.setting(speed: 2, over: 2 ..< 6)).project
    let clips = fast.tracks[2].clips.sorted { $0.start < $1.start }
    #expect(clips.map(\.speed) == [1, 2, 1, 1])
    #expect(near(clips[0].start, 1) && near(clips[1].start, 2) && near(clips[2].start, 4))
    #expect(near(clips[3].start, 6) && clips[3].sourceStart == 0)
}

@Test func cuttingAndSplittingAfterASpeedStayInStepWithTheSource() throws {
    let fast = try #require(project().setting(speed: 2, over: 2 ..< 6)).project
    let split = try #require(fast.splitting(at: 3))
    #expect(split.main.clips.map(\.speed) == [1, 2, 2, 1])
    #expect(near(split.main.clips[1...2].reduce(0) { $0 + $1.sourceLength }, 4))
    #expect(near(split.main.clips[1].sourceEnd, 4) && near(split.main.clips[2].sourceStart, 4))
    let cut = try #require(fast.deleting(range: 3 ..< 4))
    #expect(near(cut.duration, 7))
    #expect(near(cut.main.clips[1].sourceEnd, 4) && near(cut.main.clips[2].sourceStart, 6))
}

@Test func theSourceAndTimelineTimesFollowTheSpeed() throws {
    let fast = try #require(project().setting(speed: 4, over: 2 ..< 6)).project
    #expect(near(fast.timelinePosition(ofSource: 4), 2.5))
    #expect(near(fast.sourceTime(atTimeline: 2.5), 4))
    #expect(near(fast.timelinePosition(ofSource: 8), 5))
}

@Test func theSpeedBadgesJoinNeighbouringSectionsOfTheSameSpeed() throws {
    let (first, range) = try #require(project().setting(speed: 2, over: 2 ..< 4))
    let second = try #require(first.setting(speed: 2, over: range.upperBound ..< range.upperBound + 1)).project
    #expect(second.speedMarks.count == 1 && near(second.speedMarks[0].range.lowerBound, 2) && near(second.speedMarks[0].range.upperBound, 3.5))
    let mixed = try #require(second.setting(speed: 4, over: 6 ..< 7)).project
    #expect(mixed.speedMarks.map(\.speed) == [2, 4])
    #expect(project().speedMarks.isEmpty)
}

@Test func theSpeedOverASelectionIsKnownOnlyWhenItIsTheSameThroughout() throws {
    let fast = try #require(project().setting(speed: 2, over: 2 ..< 6)).project
    #expect(fast.speed(over: 0 ..< 1) == 1)
    #expect(fast.speed(over: 2.5 ..< 3.5) == 2)
    #expect(fast.speed(over: 1 ..< 3) == nil)
}

@Test func pausesAreFoundAndMeasuredOnTheTimelineNotTheSource() throws {
    let fast = try #require(project().setting(speed: 2, over: 2 ..< 6)).project
    let peaks = (0 ..< 1000).map { index -> WaveformPeak in
        let time = Double(index) / 100
        let loud = (1 ..< 2.5).contains(time) || (5.5 ..< 7).contains(time)
        return WaveformPeak(min: loud ? -0.4 : -0.01, max: loud ? 0.4 : 0.01)
    }
    let pause = try #require(fast.speechPauses(peaks: [recording: peaks]).first)
    #expect(abs(pause.lowerBound - 2.4) < 0.03 && abs(pause.upperBound - 3.6) < 0.03)
    #expect(project().speechPauses(peaks: [recording: peaks]).first.map { $0.upperBound - $0.lowerBound > 2.5 } == true)
}

@Test func theSummaryNamesAChangedSpeed() throws {
    let fast = try #require(project().setting(speed: 2, over: 2 ..< 6)).project
    #expect(VideoEditSummary(project: fast, recording: recording).parts == [.speedChanged])
}

@Test func aSectionTooShortToSetIsRefused() {
    #expect(project().setting(speed: 2, over: 3 ..< 3) == nil)
    #expect(project().setting(speed: 0, over: 3 ..< 5) == nil)
}

@Test func trimmingAClipEdgeMovesTheSourceBySpeedTimesTheDrag() throws {
    var combined = project()
    var clip = Clip(source: voice, sourceDuration: 10, sourceStart: 0, sourceEnd: 8, start: 0)
    clip.speed = 2
    combined.tracks.append(Track(kind: .audio, clips: [clip]))
    let trimmed = try #require(combined.trimming(clip: clip.id, .start, toTimeline: 1))
    let result = try #require(trimmed.clip(clip.id))
    #expect(near(result.sourceStart, 2) && near(result.start, 1) && near(result.length, 3))
}
