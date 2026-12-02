import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let voice = URL(fileURLWithPath: "/tmp/voice.m4a")

private func project(duration: Double = 10) -> Project {
    Project(source: recording, duration: duration, canvasSize: CGSize(width: 640, height: 360), hasAudio: true)
}

private func audio(_ duration: Double, loud: [Range<Double>]) -> [WaveformPeak] {
    (0 ..< Int(duration * 100)).map { index in
        let time = Double(index) / 100
        let level: Float = loud.contains { $0.contains(time) } ? 0.4 : 0.01
        return WaveformPeak(min: -level, max: level)
    }
}

private func rect() -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: CGRect(x: 10, y: 10, width: 50, height: 30)), color: RGBA.presets[0], lineWidth: 4)
}

private func near(_ value: Double, _ expected: Double) -> Bool {
    abs(value - expected) < 0.02
}

@Test func aGapOfASecondOrMoreBetweenSpeechIsAPauseWithABreathLeftOnEachSide() throws {
    let found = project().speechPauses(peaks: [recording: audio(10, loud: [1 ..< 3, 5 ..< 7, 7.5 ..< 9])])
    #expect(found.count == 1)
    let pause = try #require(found.first)
    #expect(near(pause.lowerBound, 3 + SpeechPauses.breath) && near(pause.upperBound, 5 - SpeechPauses.breath))
}

@Test func aShortWordSplitInTwoIsStillSpeechAndNeverCut() throws {
    let peaks = [recording: audio(10, loud: [1 ..< 2, 4 ..< 4.4, 7 ..< 8])]
    let whole = project().speechPauses(peaks: peaks)
    #expect(whole.count == 2)
    let split = try #require(project().splitting(at: 4.2))
    let found = split.speechPauses(peaks: peaks)
    #expect(found.count == 2)
    #expect(found.allSatisfy { $0.upperBound <= 4.0 || $0.lowerBound >= 4.4 })
}

@Test func theStillStartAndEndAreLeftToTrimIdle() {
    #expect(project().speechPauses(peaks: [recording: audio(10, loud: [4 ..< 6])]).isEmpty)
}

@Test func noSoundMeansNoPauses() {
    #expect(project().speechPauses(peaks: [:]).isEmpty)
    #expect(project().speechPauses(peaks: [recording: audio(10, loud: [])]).isEmpty)
}

@Test func aVoiceoverTalkingOverASilentRecordingIsNotAPause() throws {
    var combined = project()
    combined.tracks.append(Track(kind: .audio, clips: [Clip(source: voice, sourceDuration: 10, start: 0)]))
    let peaks = [recording: audio(10, loud: [1 ..< 2, 8 ..< 9]), voice: audio(10, loud: [2.5 ..< 7.5])]
    #expect(combined.speechPauses(peaks: peaks).isEmpty)
    let gappy = [recording: audio(10, loud: [1 ..< 2, 8 ..< 9]), voice: audio(10, loud: [2.5 ..< 4, 6 ..< 7.5])]
    let pause = try #require(combined.speechPauses(peaks: gappy).first)
    #expect(near(pause.lowerBound, 4 + SpeechPauses.breath) && near(pause.upperBound, 6 - SpeechPauses.breath))
}

@Test func aMutedLaneIsntListenedTo() {
    var muted = project()
    muted.tracks[1].isMuted = true
    #expect(muted.speechPauses(peaks: [recording: audio(10, loud: [1 ..< 2, 5 ..< 6])]).isEmpty)
}

@Test func onlyTheKeptPartOfARecordingIsListenedTo() throws {
    let cut = try #require(project().deleting(range: 3 ..< 5))
    let found = cut.speechPauses(peaks: [recording: audio(10, loud: [1 ..< 2, 3.5 ..< 4.5, 7 ..< 8])])
    #expect(found.count == 1)
    let pause = try #require(found.first)
    #expect(near(pause.lowerBound, 2 + SpeechPauses.breath) && near(pause.upperBound, 5 - SpeechPauses.breath), "7 s in the recording is 5 s on the timeline")
}

@Test func cuttingAPauseClosesTheGapOnEveryLane() throws {
    let (withNote, early) = project().adding(annotation: rect(), at: 1, duration: 1)
    let (annotated, late) = withNote.adding(annotation: rect(), at: 6, duration: 2)
    let cut = try #require(annotated.removing(gaps: [3 ..< 5]))
    #expect(near(cut.duration, 8))
    #expect(cut.main.clips.map(\.start) == [0, 3])
    #expect(near(cut.main.clips[1].sourceStart, 5))
    #expect(cut.tracks[1].clips.map(\.start) == [0, 3])
    #expect(cut.annotationClip(early)?.start == 1)
    #expect(near(cut.annotationClip(late)?.start ?? 0, 4))
    #expect(cut.annotationClip(late)?.duration == 2)
}

@Test func anAnnotationAcrossTheGapIsShortenedAndOneInsideItGoes() throws {
    let (withLong, long) = project().adding(annotation: rect(), at: 2, duration: 4)
    let (annotated, inside) = withLong.adding(annotation: rect(), at: 3.2, duration: 1)
    let cut = try #require(annotated.removing(gaps: [3 ..< 5]))
    #expect(near(cut.annotationClip(long)?.duration ?? 0, 2))
    #expect(cut.annotationClip(inside) == nil)
}

@Test func aGapInsideAnAnnotationIsCutOutOfItsKeyframesToo() throws {
    let (base, note) = project().adding(annotation: rect(), at: 1, duration: 8)
    let keyed = try #require(base.togglingKeyframe(.opacity, ofClip: note, at: 6)?.togglingKeyframe(.opacity, ofClip: note, at: 8))
    let faded = try #require(keyed.setting(values: PropertyValues(opacity: 0.8), ofClip: note, at: 6)?.setting(values: PropertyValues(opacity: 0.2), ofClip: note, at: 8))
    #expect(near(faded.values(ofClip: note, at: 7)?.opacity ?? -1, 0.5))
    let cut = try #require(faded.removing(gaps: [3 ..< 5]))
    #expect(near(cut.annotationClip(note)?.duration ?? 0, 6))
    #expect(near(cut.values(ofClip: note, at: 4)?.opacity ?? -1, 0.8))
    #expect(near(cut.values(ofClip: note, at: 5)?.opacity ?? -1, 0.5))
    #expect(near(cut.values(ofClip: note, at: 6)?.opacity ?? -1, 0.2))
}

@Test func anAddedClipAcrossTheGapIsSplitAndOneAfterItMovesBack() throws {
    var combined = project()
    let across = Clip(source: voice, sourceDuration: 10, start: 1)
    let after = Clip(source: voice, sourceDuration: 2, start: 6)
    combined.tracks.append(Track(kind: .audio, clips: [across, after]))
    let cut = try #require(combined.removing(gaps: [3 ..< 5]))
    let clips = cut.tracks[2].clips
    #expect(clips.count == 3)
    #expect(near(clips[0].start, 1) && near(clips[0].sourceEnd, 2))
    #expect(near(clips[1].start, 3) && near(clips[1].sourceStart, 4) && near(clips[1].end, 11 - 2))
    #expect(clips.contains { $0.id == after.id && near($0.start, 4) })
}

@Test func severalGapsAreCutFromTheLastToTheFirst() throws {
    let (annotated, note) = project().adding(annotation: rect(), at: 8, duration: 1)
    let cut = try #require(annotated.removing(gaps: [6 ..< 7, 2 ..< 4]))
    #expect(near(cut.duration, 7))
    #expect(near(cut.annotationClip(note)?.start ?? 0, 5))
    #expect(cut.main.clips.count == 3)
    #expect(zip(cut.main.clips, cut.tracks[1].clips).allSatisfy { $0.start == $1.start && $0.sourceStart == $1.sourceStart })
}

@Test func cuttingNothingChangesNothingAndCuttingEverythingFails() throws {
    let original = project()
    #expect(original.removing(gaps: []) == original)
    #expect(original.removing(gaps: [0 ..< 10]) == nil)
}

@Test func keepingAPauseLeavesItOutOfTheCut() {
    var preview = PausePreview(pauses: [2 ..< 3, 5 ..< 7])
    #expect(preview.cuts == [2 ..< 3, 5 ..< 7] && preview.savedLength == 3)
    preview = preview.toggling(0)
    #expect(preview.cuts == [5 ..< 7] && preview.savedLength == 2 && preview.isKept(0))
    preview = preview.toggling(0)
    #expect(preview.cuts.count == 2)
    #expect(preview.toggling(9) == preview)
}

@Test func aClickFindsThePauseUnderIt() {
    let preview = PausePreview(pauses: [2 ..< 3, 5 ..< 7])
    #expect(preview.index(at: 2.5) == 0)
    #expect(preview.index(at: 3.1) == nil)
    #expect(preview.index(at: 3.1, tolerance: 0.2) == 0)
    #expect(preview.index(at: 6) == 1)
}
