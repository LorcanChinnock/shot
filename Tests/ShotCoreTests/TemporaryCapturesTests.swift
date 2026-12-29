import Foundation
import Testing
@testable import ShotCore

@Test func sweepingTemporaryCapturesDeletesOnlyOldFilesAtTheTop() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let old = Date().addingTimeInterval(-2 * TemporaryCaptures.maxAge)
    let stale = folder.appendingPathComponent("old.png")
    let fresh = folder.appendingPathComponent("new.png")
    let segments = folder.appendingPathComponent("segments")
    let segment = segments.appendingPathComponent("part.mp4")
    try FileManager.default.createDirectory(at: segments, withIntermediateDirectories: true)
    for file in [stale, fresh, segment] {
        try Data([1, 2, 3]).write(to: file)
    }
    for item in [stale, segments, segment] {
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: item.path)
    }

    #expect(TemporaryCaptures.sweep(folder) == 1)
    #expect(!FileManager.default.fileExists(atPath: stale.path))
    #expect(FileManager.default.fileExists(atPath: fresh.path))
    #expect(FileManager.default.fileExists(atPath: segment.path))
}

@Test func aSharedPictureKeepsItsNameAndLeavesTheCaptureAloneUntilItIsSwept() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let capture = folder.appendingPathComponent("Shot at 14.02.11.png")
    try Data([1]).write(to: capture)

    let first = try TemporaryCaptures.writeShared(Data([2]), namedAfter: capture, in: folder)
    let second = try TemporaryCaptures.writeShared(Data([3]), namedAfter: capture.deletingPathExtension().appendingPathExtension("jpeg"), in: folder)
    #expect(first.lastPathComponent == "Shot at 14.02.11.png")
    #expect(second.lastPathComponent == "Shot at 14.02.11.png")
    #expect(try Data(contentsOf: capture) == Data([1]))
    #expect(try Data(contentsOf: first) == Data([2]))

    let old = Date().addingTimeInterval(-2 * TemporaryCaptures.maxAge)
    try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: first.deletingLastPathComponent().path)
    #expect(TemporaryCaptures.sweep(folder) == 1)
    #expect(!FileManager.default.fileExists(atPath: first.path))
    #expect(FileManager.default.fileExists(atPath: second.path))
}

@Test func sweepingAMissingTemporaryFolderDoesNothing() {
    let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    #expect(TemporaryCaptures.sweep(missing) == 0)
}

@Test func onlyFilesDirectlyInTheTemporaryFolderAreTemporary() {
    let folder = URL(fileURLWithPath: "/tmp/shot-temporary-test", isDirectory: true)
    #expect(TemporaryCaptures.isTemporary(folder.appendingPathComponent("a.png"), in: folder))
    #expect(!TemporaryCaptures.isTemporary(folder.appendingPathComponent("segments/a.mp4"), in: folder))
    #expect(!TemporaryCaptures.isTemporary(URL(fileURLWithPath: "/tmp/other/a.png"), in: folder))
}
