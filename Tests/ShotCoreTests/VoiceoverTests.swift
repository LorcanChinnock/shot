import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let firstTake = URL(fileURLWithPath: "/tmp/take-1.m4a")
private let secondTake = URL(fileURLWithPath: "/tmp/take-2.m4a")

private func project() -> Project {
    Project(source: recording, duration: 10, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: true)
}

@Test func theFirstTakeMakesOneVoiceoverLaneAtThePlayhead() throws {
    let (added, id) = try #require(project().addingVoiceover(source: firstTake, duration: 2, at: 3))
    #expect(added.tracks.map(\.kind) == [.video, .audio, .audio])
    #expect(added.voiceoverTrackIndex == 2)
    #expect(added.laneName(ofTrack: 2) == .voiceover)
    #expect(added.laneName(ofTrack: 1) == .sound)
    let take = try #require(added.clip(id))
    #expect(take.start == 3 && take.length == 2 && take.source == firstTake && take.linkedID == nil)
    #expect(added.trimEdit == nil)
}

@Test func laterTakesJoinTheSameLaneInTimeOrder() throws {
    let (one, _) = try #require(project().addingVoiceover(source: firstTake, duration: 2, at: 5))
    let (two, _) = try #require(one.addingVoiceover(source: secondTake, duration: 2, at: 1))
    #expect(two.tracks.count == 3)
    #expect(two.tracks[2].clips.map(\.source) == [secondTake, firstTake])
}

@Test func aTakeOverAnEarlierOneReplacesOnlyThePartItCovers() throws {
    let (one, firstID) = try #require(project().addingVoiceover(source: firstTake, duration: 6, at: 2))
    let (two, secondID) = try #require(one.addingVoiceover(source: secondTake, duration: 2, at: 4))
    let clips = two.tracks[2].clips
    #expect(clips.count == 3)
    #expect(clips[0].id == firstID && clips[0].start == 2 && clips[0].length == 2)
    #expect(clips[1].id == secondID && clips[1].start == 4 && clips[1].length == 2)
    #expect(clips[2].source == firstTake && clips[2].start == 6 && clips[2].sourceStart == 4 && clips[2].length == 2)
}

@Test func aTakeCoveringAnEarlierOneRemovesIt() throws {
    let (one, _) = try #require(project().addingVoiceover(source: firstTake, duration: 1, at: 4))
    let (two, _) = try #require(one.addingVoiceover(source: secondTake, duration: 4, at: 3))
    #expect(two.tracks[2].clips.map(\.source) == [secondTake])
}

@Test func aTakeStopsAtTheEndOfTheVideo() throws {
    let (added, id) = try #require(project().addingVoiceover(source: firstTake, duration: 3, at: 8.5))
    let take = try #require(added.clip(id))
    #expect(take.end == 10 && take.sourceDuration == 3)
    #expect(added.duration == 10)
}

@Test func aTooShortTakeOrOneAtTheEndAddsNothing() {
    #expect(project().addingVoiceover(source: firstTake, duration: 0.2, at: 2) == nil)
    #expect(project().addingVoiceover(source: firstTake, duration: 2, at: 10) == nil)
}

@Test func ordinarySoundLanesAreNeverMistakenForTheVoiceover() throws {
    let music = ImportedMedia(source: URL(fileURLWithPath: "/tmp/music.m4a"), duration: 4, size: nil, hasAudio: true)
    let (imported, _) = try #require(project().importing(music, at: 0))
    #expect(imported.voiceoverTrackIndex == nil)
    let (added, _) = try #require(imported.addingVoiceover(source: firstTake, duration: 1, at: 0))
    #expect(added.voiceoverTrackIndex == 3)
    #expect(added.tracks[2].clips.map(\.source) == [music.source])
}

@Test func aProjectSavedBeforeVoiceoversStillOpens() throws {
    let (added, _) = try #require(project().addingVoiceover(source: firstTake, duration: 1, at: 0))
    let encoded = try JSONEncoder().encode(added)
    let decoded = try JSONDecoder().decode(Project.self, from: encoded)
    #expect(decoded == added && decoded.voiceoverTrackIndex == 2)
    let older = try JSONEncoder().encode(project())
    #expect(!String(decoding: older, as: UTF8.self).contains("voiceover"))
    let reopened = try JSONDecoder().decode(Project.self, from: older)
    #expect(reopened.voiceoverTrackIndex == nil)
}

@Test func onlyRecordingCountsAsRecording() {
    #expect(!VoiceoverPhase.idle.isActive)
    #expect(VoiceoverPhase.countingDown(3).isActive && !VoiceoverPhase.countingDown(3).isRecording)
    #expect(VoiceoverPhase.recording(from: 2).isRecording)
}

@Test func theVoiceoverLaneShowsEmptyAsSoonAsATakeBegins() {
    let live = project().showingLiveTake(from: 2, to: 2)
    #expect(live.voiceoverTrackIndex == 2)
    #expect(live.tracks[2].clips.isEmpty)
    #expect(live.laneName(ofTrack: 2) == .voiceover)
}

@Test func theLiveTakeClearsWhatItHasRecordedOverSoFar() throws {
    let (one, _) = try #require(project().addingVoiceover(source: firstTake, duration: 6, at: 2))
    let live = one.showingLiveTake(from: 3, to: 4)
    #expect(live.tracks[2].clips.map(\.start) == [2, 4])
    #expect(one.showingLiveTake(from: 3, to: 3).tracks[2].clips.count == 1)
}

@Test func theLiveWaveformGrowsAsSamplesArrive() {
    var live = LiveWaveform()
    #expect(live.waveform.peaks.isEmpty)
    live.add(Array(repeating: 0.5, count: 480), sampleRate: 48_000)
    #expect(live.waveform.peaks.count == 1)
    #expect(live.waveform.peaks[0].max == 0.5)
    live.add((0..<4800).map { $0.isMultiple(of: 2) ? -0.25 : 0.25 }, sampleRate: 48_000)
    #expect(live.waveform.peaks.count == 11)
    #expect(abs(live.waveform.duration - 0.11) < 1e-9)
    #expect(live.waveform.peaks[5] == WaveformPeak(min: -0.25, max: 0.25))
}

@Test func theLiveWaveformKeepsItsPeaksWhenTheSampleRateChanges() {
    var live = LiveWaveform()
    live.add(Array(repeating: 0.5, count: 960), sampleRate: 48_000)
    live.add(Array(repeating: 0.25, count: 441), sampleRate: 44_100)
    #expect(live.waveform.peaks.map(\.max) == [0.5, 0.5, 0.25])
}

@Test func speechAtOrdinaryLevelsFillsMostOfTheLane() {
    #expect(VoiceWaveform.level(of: WaveformPeak(min: 0, max: 0)) == 0)
    #expect(VoiceWaveform.level(of: WaveformPeak(min: -0.001, max: 0.001)) == 0)
    #expect(VoiceWaveform.level(of: WaveformPeak(min: -1, max: 1)) == 1)
    let quietSpeech = VoiceWaveform.level(of: WaveformPeak(min: -0.05, max: 0.03))
    #expect(quietSpeech > 0.4 && quietSpeech < 0.6)
}

@Test func newBarsGrowInAndThenStay() {
    #expect(VoiceWaveform.grown(age: 0) == 0)
    #expect(VoiceWaveform.grown(age: VoiceWaveform.growIn / 2) == 0.75)
    #expect(VoiceWaveform.grown(age: 5) == 1)
}

@Test func liveBarsKeepTheirPlaceAsTheTakeGrows() {
    var live = LiveWaveform()
    live.add((0..<4800).map { Float($0) / 4800 }, sampleRate: 48_000)
    let early = VoiceWaveform.bars(of: live.waveform, every: 0.02, through: 0.05)
    live.add(Array(repeating: 0.1, count: 4800), sampleRate: 48_000)
    let later = VoiceWaveform.bars(of: live.waveform, every: 0.02, through: 0.15)
    #expect(early.count == 2 && later.count == 7)
    #expect(Array(later.prefix(2)) == early)
    #expect(VoiceWaveform.bars(of: live.waveform, every: 0.02, through: 9).count == 10)
}

@Test func onlyTheEndOfTheVideoOrAFailedItemEndsATakeOnPause() {
    #expect(!VoiceoverPhase.pauseEndsTake(playhead: 4, duration: 10, canPlay: true))
    #expect(VoiceoverPhase.pauseEndsTake(playhead: 9.95, duration: 10, canPlay: true))
    #expect(VoiceoverPhase.pauseEndsTake(playhead: 10, duration: 10, canPlay: true))
    #expect(VoiceoverPhase.pauseEndsTake(playhead: 4, duration: 10, canPlay: false))
}
