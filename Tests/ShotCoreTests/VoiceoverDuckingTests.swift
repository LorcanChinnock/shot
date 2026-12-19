import AVFoundation
import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let take = URL(fileURLWithPath: "/tmp/take.m4a")

private let original = Project(source: recording, duration: 10, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: true)

private func project() -> Project {
    original
}

private func voiced(_ spans: [(start: Double, length: Double)], in base: Project = project()) throws -> Project {
    var result = base
    for span in spans {
        result = try #require(result.addingVoiceover(source: take, duration: span.length, at: span.start)).project
    }
    return result
}

@Test func voiceoversCloserThanTwoFadesShareOneDuck() {
    let spans = VoiceoverDucking.spans(of: [4.0..<5.0, 1.0..<2.0, 2.3..<3.0])
    #expect(spans == [1.0..<3.0, 4.0..<5.0])
}

@Test func theDuckFadesDownBeforeTheVoiceAndBackUpAfter() throws {
    let envelope = try #require(VoiceoverDucking.envelope(over: [4.0..<6.0], drop: 0.7))
    #expect(envelope.gain(at: 3) == 1)
    #expect(envelope.gain(at: 4 - VoiceoverDucking.fade) == 1)
    #expect(abs(envelope.gain(at: 4 - VoiceoverDucking.fade / 2) - 0.65) < 1e-9)
    #expect(abs(envelope.gain(at: 4) - 0.3) < 1e-9)
    #expect(abs(envelope.gain(at: 5) - 0.3) < 1e-9)
    #expect(abs(envelope.gain(at: 6) - 0.3) < 1e-9)
    #expect(abs(envelope.gain(at: 6 + VoiceoverDucking.fade / 2) - 0.65) < 1e-9)
    #expect(envelope.gain(at: 6 + VoiceoverDucking.fade) == 1)
    #expect(envelope.gain(at: 9) == 1)
}

@Test func theRecordingComesBackBetweenVoiceoversThatAreFarApart() throws {
    let envelope = try #require(VoiceoverDucking.envelope(over: [1.0..<2.0, 4.0..<5.0], drop: 0.5))
    #expect(envelope.gain(at: 1.5) == 0.5)
    #expect(envelope.gain(at: 3) == 1)
    #expect(envelope.gain(at: 4.5) == 0.5)
}

@Test func aShortGapKeepsTheRecordingLowThroughout() throws {
    let envelope = try #require(VoiceoverDucking.envelope(over: [1.0..<2.0, 2.3..<3.0], drop: 0.5))
    #expect(envelope.gain(at: 2.15) == 0.5)
}

@Test func aVoiceoverAtTheVeryStartHasNoTimeToFadeIn() throws {
    let envelope = try #require(VoiceoverDucking.envelope(over: [0.0..<2.0], drop: 0.7))
    #expect(abs(envelope.gain(at: 0) - 0.3) < 1e-9)
    let late = try #require(VoiceoverDucking.envelope(over: [0.1..<2.0], drop: 0.7))
    #expect(late.gain(at: 0) > 0.3 && late.gain(at: 0) < 1)
}

@Test func noDropMeansNoDuck() {
    #expect(VoiceoverDucking.envelope(over: [1.0..<2.0], drop: 0) == nil)
    #expect(VoiceoverDucking.envelope(over: [], drop: 0.7) == nil)
}

@Test func theDropIsKeptBetweenNothingAndSilence() throws {
    let silent = try #require(VoiceoverDucking.envelope(over: [1.0..<2.0], drop: 5))
    #expect(silent.gain(at: 1.5) == 0)
    #expect(VoiceoverDucking.envelope(over: [1.0..<2.0], drop: -1) == nil)
}

@Test func aProjectDucksOnlyWhileItHasAVoiceoverThatIsNotMuted() throws {
    #expect(project().voiceoverDuck == nil)
    var withVoice = try voiced([(2, 2)])
    let envelope = try #require(withVoice.voiceoverDuck)
    #expect(abs(envelope.gain(at: 3) - (1 - VoiceoverDucking.defaultDrop)) < 1e-9)
    withVoice.voiceoverDrop = 0
    #expect(withVoice.voiceoverDuck == nil)
    withVoice.voiceoverDrop = 0.5
    withVoice.tracks[withVoice.voiceoverTrackIndex!].isMuted = true
    #expect(withVoice.voiceoverDuck == nil)
}

@Test func deletingTheLastVoiceoverClipTurnsTheDuckOff() throws {
    let withVoice = try voiced([(2, 2)])
    let id = try #require(withVoice.tracks[withVoice.voiceoverTrackIndex!].clips.first?.id)
    #expect(withVoice.isVoiceoverClip(id))
    #expect(!withVoice.isVoiceoverClip(withVoice.main.clips[0].id))
    let removed = try #require(withVoice.deleting(clip: id))
    #expect(removed.voiceoverDuck == nil)
}

@Test func theDropDefaultsAndIsStoredOnlyWhenChanged() throws {
    var saved = project()
    #expect(saved.voiceoverDrop == VoiceoverDucking.defaultDrop)
    saved.voiceoverDrop = 0.4
    #expect(saved.voiceoverDrop == 0.4)
    saved.voiceoverDrop = VoiceoverDucking.defaultDrop
    #expect(saved == project())
    saved.voiceoverDrop = 9
    #expect(saved.voiceoverDrop == 1)
}

@Test func aProjectSavedBeforeDuckingStillOpensWithTheDefaultDrop() throws {
    let older = try JSONEncoder().encode(project())
    #expect(!String(decoding: older, as: UTF8.self).contains("duckDrop"))
    let reopened = try JSONDecoder().decode(Project.self, from: older)
    #expect(reopened.voiceoverDrop == VoiceoverDucking.defaultDrop)
    #expect(reopened == project())
}

@Test func aChosenDropSurvivesSavingAndOpening() throws {
    var chosen = try voiced([(2, 2)])
    chosen.voiceoverDrop = 0.35
    let reopened = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(chosen))
    #expect(reopened.voiceoverDrop == 0.35 && reopened == chosen)
}

@Test func aClipWithNoKeyframesAndNoDuckKeepsOneFixedVolume() {
    var clip = Clip(source: recording, sourceDuration: 4, start: 1)
    clip.volume = 0.8
    #expect(clip.volumeSchedule() == VolumeSchedule(initial: 0.8, ramps: []))
}

@Test func aDuckedClipFadesDownAndBackUpAroundTheVoiceover() throws {
    let clip = Clip(source: recording, sourceDuration: 10)
    let envelope = try #require(VoiceoverDucking.envelope(over: [4.0..<6.0], drop: 0.7))
    let schedule = clip.volumeSchedule(ducking: envelope)
    #expect(schedule.initial == 1)
    #expect(schedule.ramps.count == 2)
    let down = schedule.ramps[0], up = schedule.ramps[1]
    #expect(abs(down.start - (4 - VoiceoverDucking.fade)) < 1e-9 && down.end == 4 && down.from == 1 && abs(down.to - 0.3) < 1e-9)
    #expect(up.start == 6 && abs(up.end - (6 + VoiceoverDucking.fade)) < 1e-9 && abs(up.from - 0.3) < 1e-9 && up.to == 1)
}

@Test func theDuckMultipliesTheClipsOwnVolume() throws {
    var clip = Clip(source: recording, sourceDuration: 10)
    clip.volume = 0.5
    let envelope = try #require(VoiceoverDucking.envelope(over: [4.0..<6.0], drop: 0.5))
    let schedule = clip.volumeSchedule(ducking: envelope)
    #expect(schedule.initial == 0.5)
    #expect(abs(schedule.ramps[0].to - 0.25) < 1e-9)
}

@Test func theDuckOnlyCoversTheClipItIsAppliedTo() throws {
    let clip = Clip(source: recording, sourceDuration: 2, start: 5)
    let envelope = try #require(VoiceoverDucking.envelope(over: [1.0..<2.0], drop: 0.7))
    #expect(clip.volumeSchedule(ducking: envelope) == VolumeSchedule(initial: 1, ramps: []))
    let overlapping = try #require(VoiceoverDucking.envelope(over: [6.0..<9.0], drop: 0.7))
    let schedule = clip.volumeSchedule(ducking: overlapping)
    #expect(abs(schedule.initial - 1) < 1e-9)
    #expect(schedule.ramps.map(\.end).allSatisfy { $0 <= 7 })
}

@Test func keyframedVolumeStillStepsInTenthsOfASecondWhileDucked() throws {
    var clip = Clip(source: recording, sourceDuration: 4)
    clip.animation.volume = [Keyframe(time: 0, value: 1), Keyframe(time: 2, value: 0)]
    let plain = clip.volumeSchedule()
    #expect(plain.ramps.count == 20)
    #expect(plain.ramps.allSatisfy { $0.end - $0.start <= 0.1 + 1e-9 })
    let envelope = try #require(VoiceoverDucking.envelope(over: [1.0..<1.5], drop: 0.5))
    let ducked = clip.volumeSchedule(ducking: envelope)
    #expect(ducked.ramps.allSatisfy { $0.end - $0.start <= 0.1 + 1e-9 })
    let halfway = try #require(ducked.ramps.first { $0.start <= 1.25 && $0.end >= 1.25 })
    #expect(halfway.from < 0.5 * 0.55 + 0.01)
}

@Test func theMixDucksOtherSoundButNotTheVoiceover() async throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("duck-\(UUID().uuidString).mp4")
    defer { try? FileManager.default.removeItem(at: base) }
    try await writeScreenRecording(to: base, seconds: 4, audio: true)
    var project = Project(source: base, duration: 4, canvasSize: CGSize(width: 640, height: 400), hasAudio: true)
    project = try #require(project.addingVoiceover(source: base, duration: 2, at: 1)).project
    let mix = try #require(try await CompositionBuilder.build(project).audioMix)
    #expect(mix.inputParameters.count == 2)
    func volume(_ parameters: AVAudioMixInputParameters, at seconds: Double) -> Float {
        var from: Float = 0, to: Float = 0
        var range = CMTimeRange.zero
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        guard parameters.getVolumeRamp(for: time, startVolume: &from, endVolume: &to, timeRange: &range), seconds >= range.start.seconds, range.duration.seconds.isFinite else {
            return from
        }
        return from + (to - from) * Float((seconds - range.start.seconds) / range.duration.seconds)
    }
    #expect(abs(volume(mix.inputParameters[0], at: 2) - 0.3) < 0.01)
    #expect(abs(volume(mix.inputParameters[0], at: 0.2) - 1) < 0.01)
    #expect(abs(volume(mix.inputParameters[1], at: 2) - 1) < 0.01)
}

@Test func nothingIsDuckedWhenTheVoiceoverIsMuted() async throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("duck-\(UUID().uuidString).mp4")
    defer { try? FileManager.default.removeItem(at: base) }
    try await writeScreenRecording(to: base, seconds: 4, audio: true)
    var project = Project(source: base, duration: 4, canvasSize: CGSize(width: 640, height: 400), hasAudio: true)
    project = try #require(project.addingVoiceover(source: base, duration: 2, at: 1)).project
    project.tracks[try #require(project.voiceoverTrackIndex)].isMuted = true
    let mix = try #require(try await CompositionBuilder.build(project).audioMix)
    #expect(mix.inputParameters.count == 1)
    var from: Float = 0, to: Float = 0
    var range = CMTimeRange.zero
    #expect(mix.inputParameters[0].getVolumeRamp(for: CMTime(seconds: 2, preferredTimescale: 600), startVolume: &from, endVolume: &to, timeRange: &range))
    #expect(from == 1 && to == 1)
}

@Test func theDropReadsAsAWholePercent() {
    #expect(VideoInspectorPanel.dropLabel(VoiceoverDucking.defaultDrop) == "70%")
    #expect(VideoInspectorPanel.dropLabel(0) == "0%")
}
