import Foundation
import Testing
@testable import ShotCore

private let now = Date(timeIntervalSince1970: 1_000_000)
private let old = now.addingTimeInterval(-2 * VoiceoverTakes.grace)

@Test func oldTakesNoProjectNamesAreUnused() {
    let folder = URL(fileURLWithPath: "/tmp/Voiceovers")
    let kept = VoiceoverTakes.newFile(in: folder)
    let dropped = VoiceoverTakes.newFile(in: folder)
    let project = "{\"source\":\"\(kept.absoluteString)\"}"
    #expect(VoiceoverTakes.unused([(kept, old), (dropped, old)], projects: [project], now: now) == [dropped])
}

@Test func takesFromTheLastDayAreKeptForUndo() {
    let take = VoiceoverTakes.newFile(in: URL(fileURLWithPath: "/tmp/Voiceovers"))
    #expect(VoiceoverTakes.unused([(take, now.addingTimeInterval(-60))], projects: [], now: now).isEmpty)
}

@Test func filesThatArentTakesAreLeftAlone() {
    let other = URL(fileURLWithPath: "/tmp/Voiceovers/notes.m4a")
    let renamed = URL(fileURLWithPath: "/tmp/Voiceovers/Voiceover mine.m4a")
    #expect(VoiceoverTakes.unused([(other, old), (renamed, old)], projects: [], now: now).isEmpty)
}

@Test func aSavedProjectKeepsItsTakeOnDisk() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("takes-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let takes = root.appendingPathComponent("Voiceovers")
    try FileManager.default.createDirectory(at: takes, withIntermediateDirectories: true)
    let movie = root.appendingPathComponent("movie.mp4")
    try Data("movie".utf8).write(to: movie)
    let used = VoiceoverTakes.newFile(in: takes)
    let unused = VoiceoverTakes.newFile(in: takes)
    for take in [used, unused] {
        try Data("take".utf8).write(to: take)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: take.path)
    }
    let project = try #require(Project(source: movie, duration: 10, canvasSize: CGSize(width: 100, height: 100), hasAudio: false).addingVoiceover(source: used, duration: 2, at: 1)).project
    let store = ProjectStore(folder: root.appendingPathComponent("Projects"))
    try store.save(project, for: movie, id: nil)

    #expect(VoiceoverTakes.removeUnused(in: takes, projects: store, now: now) == 1)
    #expect(FileManager.default.fileExists(atPath: used.path))
    #expect(!FileManager.default.fileExists(atPath: unused.path))
}
