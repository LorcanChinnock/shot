import Foundation
import Testing
@testable import ShotCore

private struct Layers: Codable, Equatable, Sendable {
    var voiceover: URL
}

private func write(_ text: String, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
}

@Test(arguments: [
    ("com.lorcanwashere.Shot", "dev.lorcan.Shot"),
    ("com.lorcanwashere.Shot.dev", "dev.lorcan.Shot.dev"),
    ("com.lorcanwashere.Shotgun", nil),
    ("dev.lorcan.Shot", nil),
])
func eachBuildTakesOverFromItsOwnEarlierID(current: String, earlier: String?) {
    #expect(EarlierBundleID(replacedBy: current)?.earlier == earlier)
}

@Test func settingsAreCarriedOverOnceAndNeverReplaceNewerOnes() {
    let earlier: [String: Any] = ["saveFolder": "/old", "playSound": false]
    let carried = EarlierBundleID.settingsToCarry(from: earlier, into: ["saveFolder": "/new"])
    #expect(carried["saveFolder"] == nil)
    #expect(carried["playSound"] as? Bool == false)

    #expect(EarlierBundleID.settingsToCarry(from: earlier, into: carried).isEmpty)
}

@Test func keptOriginalsAndVoiceoversSurviveTheMove() throws {
    let root = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: root) }
    let support = root.appendingPathComponent("Application Support", isDirectory: true)
    let ids = try #require(EarlierBundleID(replacedBy: "com.lorcanwashere.Shot"))
    let old = support.appendingPathComponent(ids.earlier, isDirectory: true), new = support.appendingPathComponent(ids.current, isDirectory: true)

    let capture = root.appendingPathComponent("Shot.gif")
    try write("capture", to: capture)
    let take = VoiceoverTakes.newFile(in: old.appendingPathComponent("Voiceovers"))
    try write("take", to: take)
    let before = ProjectStore(folder: old.appendingPathComponent("Projects", isDirectory: true))
    let original = try before.keepOriginal(copying: capture)
    try before.save(Layers(voiceover: take), for: capture, id: nil, original: original)

    #expect(try ids.moveFiles(in: support))

    #expect(!FileManager.default.fileExists(atPath: old.path))
    let after = ProjectStore(folder: new.appendingPathComponent("Projects", isDirectory: true))
    after.prune()
    let entry = try #require(after.entry(for: capture))
    let kept = URL(fileURLWithPath: try #require(entry.original?.path))
    #expect(after.keeps(kept))
    #expect(try String(contentsOf: kept, encoding: .utf8) == "capture")
    let stored = try #require(after.storedTexts()?.first)
    #expect(stored.contains("/Application%20Support/com.lorcanwashere.Shot/Voiceovers/"))
    #expect(!stored.contains("dev.lorcan.Shot"))
}

@Test func aMoveJoinsAFolderThatAlreadyExistsAndKeepsItsFiles() throws {
    let support = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: support) }
    let ids = try #require(EarlierBundleID(replacedBy: "com.lorcanwashere.Shot"))
    let old = support.appendingPathComponent(ids.earlier), new = support.appendingPathComponent(ids.current)
    try write("old", to: old.appendingPathComponent("text-index.json"))
    try write("old", to: old.appendingPathComponent("Stickers/a.png"))
    try write("new", to: new.appendingPathComponent("text-index.json"))
    try write("new", to: new.appendingPathComponent("Stickers/b.png"))

    #expect(try ids.moveFiles(in: support))

    #expect(try String(contentsOf: new.appendingPathComponent("text-index.json"), encoding: .utf8) == "new")
    #expect(try String(contentsOf: new.appendingPathComponent("Stickers/a.png"), encoding: .utf8) == "old")
    #expect(try String(contentsOf: new.appendingPathComponent("Stickers/b.png"), encoding: .utf8) == "new")
}

@Test func nothingMovesWithoutAnEarlierFolder() throws {
    let support = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: support) }
    let ids = try #require(EarlierBundleID(replacedBy: "com.lorcanwashere.Shot"))
    #expect(try !ids.moveFiles(in: support))
}
