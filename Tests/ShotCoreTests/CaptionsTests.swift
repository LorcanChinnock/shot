import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let take = URL(fileURLWithPath: "/tmp/take-1.m4a")

private func project() -> Project {
    Project(source: recording, duration: 10, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: true)
}

private func words(_ spoken: [(String, Double, Double)]) -> [CaptionWord] {
    spoken.map { CaptionWord(text: $0.0, start: $0.1, end: $0.2) }
}

@Test func speechBeforeAPauseIsKeptWhenTheRecogniserStartsAgain() {
    let first = words([("The", 1, 1.2), ("parcel", 1.2, 1.8)])
    let second = words([("The", 5, 5.2), ("train", 5.2, 5.7)])
    let third = words([("Tomatoes", 9, 9.8)])
    var transcript = CaptionTranscript()
    transcript.hear(first, endsUtterance: true)
    transcript.hear(second, endsUtterance: true)
    transcript.hear(third, endsUtterance: true)
    #expect(transcript.words == first + second + third)
}

@Test func speechBeforeAPauseIsKeptWithoutAnEndMark() {
    let first = words([("The", 1, 1.2), ("parcel", 1.2, 1.8)])
    let second = words([("The", 5, 5.2)])
    var transcript = CaptionTranscript()
    transcript.hear(first, endsUtterance: false)
    transcript.hear(second, endsUtterance: false)
    transcript.finish()
    #expect(transcript.words == first + second)
}

@Test func aResultThatHoldsEverythingDoesNotRepeatWords() {
    let first = words([("The", 1, 1.2), ("parcel", 1.2, 1.8)])
    let all = first + words([("arrived", 5, 5.6)])
    var transcript = CaptionTranscript()
    transcript.hear(first, endsUtterance: true)
    transcript.hear(all, endsUtterance: true)
    transcript.hear(Array(all.suffix(1)), endsUtterance: true)
    #expect(transcript.words == all)
}

@Test func anEmptyOrUntimedResultLeavesTheWordsAlone() {
    let first = words([("The", 1, 1.2), ("parcel", 1.2, 1.8)])
    var transcript = CaptionTranscript()
    transcript.hear(first, endsUtterance: true)
    transcript.hear(words([("Hm", 0, 0)]), endsUtterance: false)
    transcript.hear([], endsUtterance: true)
    transcript.finish()
    #expect(transcript.words == first)
}

@Test func wordsBecomeOneLineWhileTheyFlowAndSplitAtAPause() {
    let lines = Captions.lines(from: words([("Hello", 0, 0.4), ("there", 0.5, 0.9), ("and", 2.5, 2.7), ("welcome", 2.8, 3.2)]))
    #expect(lines.map(\.text) == ["Hello there", "and welcome"])
    #expect(lines[0].start == 0)
    #expect(lines[1].start == 2.5)
}

@Test func aLineStaysUnderTheWidthLimit() {
    let spoken = (0..<30).map { ("word\($0)", Double($0) * 0.3, Double($0) * 0.3 + 0.25) }
    let lines = Captions.lines(from: words(spoken))
    #expect(lines.count > 1)
    #expect(lines.allSatisfy { Captions.displayWidth(of: $0.text) <= CaptionRules.standard.maxWidth })
    #expect(lines.map(\.text).joined(separator: " ") == spoken.map(\.0).joined(separator: " "))
}

@Test func aLineStaysUnderTheDurationLimit() {
    let spoken = (0..<8).map { ("a", Double($0) * 1.2, Double($0) * 1.2 + 1.1) }
    let lines = Captions.lines(from: words(spoken))
    #expect(lines.count > 1)
    #expect(lines.allSatisfy { $0.end - $0.start <= CaptionRules.standard.maxDuration + CaptionRules.standard.linger + 1e-9 })
}

@Test func aSentenceEndStartsANewLineOnceTheLineHasSomeLength() {
    let lines = Captions.lines(from: words([("Thanks", 0, 0.3), ("for", 0.3, 0.5), ("watching", 0.5, 0.9), ("this.", 0.9, 1.2), ("Next", 1.2, 1.5), ("up", 1.5, 1.7)]))
    #expect(lines.map(\.text) == ["Thanks for watching this.", "Next up"])
    let short = Captions.lines(from: words([("Yes.", 0, 0.3), ("Sure", 0.3, 0.6)]))
    #expect(short.map(\.text) == ["Yes. Sure"])
}

@Test func linesLingerButNeverRunIntoTheNextOne() {
    let lines = Captions.lines(from: words([("Hi", 0, 0.2), ("again", 1.0, 1.2)]))
    #expect(abs(lines[0].end - lines[1].start) < 1e-9, "the first line lingers up to the next and no further")
    #expect(lines[1].end - lines[1].start >= 1 - 1e-9)
}

@Test func wordsWithoutSpacesJoinWithoutOne() {
    let spoken = [CaptionWord(text: "こんにちは", leading: "", start: 0, end: 0.5), CaptionWord(text: "世界", leading: "", start: 0.5, end: 0.9)]
    #expect(Captions.lines(from: spoken).map(\.text) == ["こんにちは世界"])
}

@Test func noWordsMakeNoLines() {
    #expect(Captions.lines(from: []).isEmpty)
    #expect(Captions.lines(from: words([(" ", 0, 1)])).isEmpty)
}

@Test func recordingSpeechMapsThroughATrimAndACut() throws {
    let cut = try #require(project().deleting(range: 2..<4))
    let trimmed = try #require(cut.deleting(range: 0..<1))
    let spoken = words([("early", 0.2, 0.6), ("kept", 1.2, 1.6), ("cutout", 2.5, 3.0), ("after", 5.0, 5.4)])
    let mapped = trimmed.captionWords(from: [recording: spoken])
    #expect(mapped.map(\.text) == ["kept", "after"])
    #expect(abs(mapped[0].start - 0.2) < 0.01)
    #expect(abs(mapped[1].start - (5.0 - 3)) < 0.01)
}

@Test func aWordHalfInsideTheCutIsKeptOrDroppedByItsMiddle() throws {
    let cut = try #require(project().deleting(range: 2..<4))
    let mapped = cut.captionWords(from: [recording: words([("edge", 1.5, 2.3), ("other", 3.8, 4.4), ("gone", 2.4, 3.2)])])
    #expect(mapped.map(\.text) == ["edge", "other"])
    try #require(mapped.count == 2)
    #expect(mapped[0].end <= 2 + 0.01)
    #expect(abs(mapped[1].start - 2) < 0.01)
}

@Test func aVoiceoverReplacesTheRecordingsOwnSpeechWhereItPlays() throws {
    let (withVoice, _) = try #require(project().addingVoiceover(source: take, duration: 2, at: 3))
    let mapped = withVoice.captionWords(from: [
        recording: words([("ours", 1, 1.4), ("underneath", 3.2, 3.6), ("later", 6, 6.4)]),
        take: words([("voice", 0.3, 0.7)])
    ])
    #expect(mapped.map(\.text) == ["ours", "voice", "later"])
    #expect(abs(mapped[1].start - 3.3) < 0.01)
}

@Test func mutedOrSilentSoundMakesNoCaptions() {
    var muted = project()
    muted.tracks[1].isMuted = true
    #expect(muted.captionSources.isEmpty)
    #expect(project().captionSources == [recording])
    let silent = Project(source: recording, duration: 10, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: false)
    #expect(silent.captionSources.isEmpty)
}

@Test func captionsGoOnTheirOwnLaneAtTheBottomOfTheVideo() throws {
    let lines = [CaptionLine(text: "Hello there", start: 1, end: 3), CaptionLine(text: "Second", start: 4, end: 5)]
    let captioned = try #require(project().settingCaptions(lines))
    let index = try #require(captioned.captionsTrackIndex)
    #expect(captioned.tracks[index].kind == .overlay)
    #expect(captioned.laneName(ofTrack: index) == .captions)
    #expect(captioned.captionClips.map(\.start) == [1, 4])
    let clip = try #require(captioned.captionClips.first)
    let box = try #require(clip.annotation.textBox)
    let output = captioned.outputRect
    #expect(abs(box.midX - output.midX) < 1)
    #expect(box.maxY < output.maxY && box.maxY > output.maxY - output.height * 0.15)
    #expect(clip.annotation.fill != nil && clip.annotation.alignment == .center)
}

@Test func aLongCaptionWrapsInsideTheVideo() throws {
    let text = String(repeating: "wide caption words ", count: 8)
    let captioned = try #require(project().settingCaptions([CaptionLine(text: text, start: 0, end: 4)]))
    let clip = try #require(captioned.captionClips.first)
    let box = try #require(clip.annotation.textBox)
    #expect(clip.annotation.textWidth != nil)
    #expect(box.width <= captioned.outputRect.width)
    #expect(box.minX >= 0)
}

@Test func captionsFollowACroppedFrame() throws {
    var cropped = project()
    cropped.frameCrop = CGRect(x: 400, y: 100, width: 800, height: 600)
    let captioned = try #require(cropped.settingCaptions([CaptionLine(text: "Hi", start: 0, end: 2)]))
    let box = try #require(captioned.captionClips[0].annotation.textBox)
    #expect(cropped.outputRect.contains(box))
}

@Test func makingCaptionsAgainReplacesTheLaneInPlace() throws {
    let first = try #require(project().settingCaptions([CaptionLine(text: "One", start: 0, end: 2)]))
    let second = try #require(first.settingCaptions([CaptionLine(text: "Two", start: 1, end: 3)]))
    #expect(second.tracks.count == first.tracks.count)
    #expect(second.captionClips.map { $0.annotation.text } == ["Two"])
    #expect(second.removingCaptions.captionsTrackIndex == nil)
    #expect(second.removingCaptions.tracks.count == first.tracks.count - 1)
}

@Test func drawnTextNeverLandsOnTheCaptionsLane() throws {
    let captioned = try #require(project().settingCaptions([CaptionLine(text: "One", start: 0, end: 2)]))
    let text = Annotation(kind: .text("Note", origin: .zero, fontSize: 20), color: RGBA(1, 0, 0), lineWidth: 3)
    let (added, id) = captioned.adding(annotation: text, at: 5)
    let lane = try #require(added.tracks.firstIndex { $0.annotations.contains { $0.id == id } })
    #expect(!added.tracks[lane].isCaptions)
    #expect(added.captionClips.count == 1)
}

@Test func aCaptionCantLeaveItsLaneAndOtherClipsCantJoinIt() throws {
    let captioned = try #require(project().settingCaptions([CaptionLine(text: "One", start: 0, end: 2), CaptionLine(text: "Two", start: 5, end: 7)]))
    let captionLane = try #require(captioned.captionsTrackIndex)
    let text = Annotation(kind: .text("Note", origin: .zero, fontSize: 20), color: RGBA(1, 0, 0), lineWidth: 3)
    let (withNote, noteID) = captioned.adding(annotation: text, at: 3)
    let captionID = try #require(withNote.captionClips.first?.id)
    let moved = try #require(withNote.moving(clip: captionID, toStart: 3, onto: .insert(withNote.tracks.count)))
    #expect(moved.tracks.firstIndex { $0.annotations.contains { $0.id == captionID } } == captionLane)
    let joined = try #require(withNote.moving(clip: noteID, toStart: 3, onto: .onto(captionLane)))
    #expect(joined.tracks[captionLane].annotations.allSatisfy { $0.id != noteID })
}

@Test func fixingAWordKeepsTheCaptionCenteredWhereItWas() throws {
    let captioned = try #require(project().settingCaptions([CaptionLine(text: "Helo there", start: 0, end: 2)]))
    let clip = try #require(captioned.captionClips.first)
    var edited = clip.annotation
    edited.setText("Hello there, everyone")
    let fixed = try #require(captioned.setting(annotation: edited, ofClip: clip.id))
    let before = try #require(clip.annotation.textBox), after = try #require(fixed.captionClips[0].annotation.textBox)
    #expect(fixed.captionClips[0].annotation.text == "Hello there, everyone")
    #expect(abs(before.midX - after.midX) < 1)
    #expect(abs(before.maxY - after.maxY) < 1)
    #expect(after.width > before.width)
}

@Test func retimingACaptionStaysOnItsOwnLane() throws {
    let captioned = try #require(project().settingCaptions([CaptionLine(text: "One", start: 0, end: 2), CaptionLine(text: "Two", start: 5, end: 7)]))
    let id = try #require(captioned.captionClips.first?.id)
    let moved = try #require(captioned.moving(clip: id, toStart: 1.5))
    #expect(moved.captionClips.map(\.start) == [1.5, 5])
    #expect(moved.captionsTrackIndex == captioned.captionsTrackIndex)
}

@Test func srtListsEachCaptionWithItsTimes() throws {
    let long = Project(source: recording, duration: 4000, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: true)
    let captioned = try #require(long.settingCaptions([CaptionLine(text: "Hello there", start: 1.5, end: 3.25), CaptionLine(text: "Over an hour", start: 3725.0049, end: 3727)]))
    let file = try #require(captioned.captionFile)
    #expect(file == "1\n00:00:01,500 --> 00:00:03,250\nHello there\n\n2\n01:02:05,005 --> 01:02:07,000\nOver an hour\n")
}

@Test func srtFollowsFixesAndSkipsBlankCaptions() throws {
    let captioned = try #require(project().settingCaptions([CaptionLine(text: "One", start: 0, end: 1), CaptionLine(text: "Two", start: 2, end: 3), CaptionLine(text: "Three", start: 4, end: 5)]))
    let ids = captioned.captionClips.map(\.id)
    var blank = try #require(captioned.annotationClip(ids[1])?.annotation)
    blank.setText("  ")
    var multi = try #require(captioned.annotationClip(ids[2])?.annotation)
    multi.setText("Line one\n\n  \nLine two")
    let blanked = try #require(captioned.setting(annotation: blank, ofClip: ids[1]))
    let edited = try #require(blanked.setting(annotation: multi, ofClip: ids[2]))
    #expect(edited.captionFile == "1\n00:00:00,000 --> 00:00:01,000\nOne\n\n2\n00:00:04,000 --> 00:00:05,000\nLine one\nLine two\n")
    #expect(project().captionFile == nil)
}

@Test func timestampsRoundToWholeMilliseconds() {
    #expect(Captions.timestamp(Captions.milliseconds(0.9996)) == "00:00:01,000")
    #expect(Captions.timestamp(Captions.milliseconds(-1)) == "00:00:00,000")
}

@Test func projectsSavedBeforeCaptionsStillOpen() throws {
    let plain = project()
    let data = try JSONEncoder().encode(plain)
    #expect(!String(decoding: data, as: UTF8.self).contains("captions"))
    let reopened = try JSONDecoder().decode(Project.self, from: data)
    #expect(reopened == plain)
    #expect(reopened.tracks.allSatisfy { !$0.isCaptions })
}

@Test func theCaptionsLaneSurvivesSavingAndReopening() throws {
    let captioned = try #require(project().settingCaptions([CaptionLine(text: "One", start: 0, end: 2)]))
    let reopened = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(captioned))
    #expect(reopened == captioned)
    #expect(reopened.captionsTrackIndex != nil)
}
