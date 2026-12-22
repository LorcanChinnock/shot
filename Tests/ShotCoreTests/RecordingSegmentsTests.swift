import Foundation
import Testing
@testable import ShotCore

private func url(_ name: String) -> URL {
    URL(fileURLWithPath: "/tmp/\(name)")
}

private func audio(_ name: String) -> VideoConcatenator.SegmentAudio {
    VideoConcatenator.SegmentAudio(system: url("\(name)-system.mov"), microphone: url("\(name)-microphone.mov"))
}

@Test(arguments: [([true, true], true), ([true, false], false), ([false], false)])
func audioIsJoinedOnlyWhenEverySegmentHasSome(hasAudio: [Bool], joins: Bool) {
    var segments = RecordingSegments()
    let names = hasAudio.indices.map { "segment\($0)" }
    for (name, withAudio) in zip(names, hasAudio) {
        segments.append(url("\(name).mp4"), audio: withAudio ? audio(name) : nil)
    }
    #expect(segments.videos == names.map { url("\($0).mp4") })
    #expect(segments.joinableAudio.map(\.system) == (joins ? names.map { url("\($0)-system.mov") } : []))
}

@Test func removingTheLastSegmentTakesOnlyItsOwnAudio() {
    var withAudio = RecordingSegments()
    withAudio.append(url("a.mp4"), audio: audio("a"))
    withAudio.append(url("b.mp4"), audio: audio("b"))
    let removed = withAudio.removeLast()
    #expect(removed?.video == url("b.mp4"))
    #expect(removed?.audio?.microphone == url("b-microphone.mov"))
    #expect(withAudio.videos == [url("a.mp4")])
    #expect(withAudio.audio.count == 1)

    var lastSilent = RecordingSegments()
    lastSilent.append(url("a.mp4"), audio: audio("a"))
    lastSilent.append(url("b.mp4"), audio: nil)
    let silent = lastSilent.removeLast()
    #expect(silent?.video == url("b.mp4"))
    #expect(silent?.audio == nil)
    #expect(lastSilent.audio.count == 1)

    var empty = RecordingSegments()
    #expect(empty.removeLast() == nil)
}

@Test(arguments: [(true, true, true), (true, false, false), (false, true, false), (false, false, false)])
func aSegmentGetsSeparateAudioFilesOnlyWithTheMicrophoneAndSystemAudioBoth(microphone: Bool, systemAudio: Bool, separate: Bool) {
    let folder = URL(fileURLWithPath: "/tmp/segments")
    let files = RecordingSegments.files(in: folder, id: "x", microphone: microphone, systemAudio: systemAudio)
    #expect(files.video == folder.appendingPathComponent("x.mp4"))
    #expect((files.audio != nil) == separate)
    if separate {
        #expect(files.audio?.system == folder.appendingPathComponent("x-system.mov"))
        #expect(files.audio?.microphone == folder.appendingPathComponent("x-microphone.mov"))
    }
}
