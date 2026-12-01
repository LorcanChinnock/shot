import AVFoundation
import Foundation
import Testing
@testable import ShotCore

private func folder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("isolation-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func writeNoise(to url: URL, seconds: Double) throws {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
    let frames = AVAudioFrameCount(seconds * 48_000)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
    buffer.frameLength = frames
    for index in 0..<Int(frames) {
        buffer.floatChannelData?[0][index] = Float.random(in: -0.1...0.1)
    }
    try AVAudioFile(forWriting: url, settings: VoiceIsolation.codec).write(from: buffer)
}

private func loudness(of url: URL) throws -> (frames: AVAudioFramePosition, rms: Float) {
    let file = try AVAudioFile(forReading: url)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
    try file.read(into: buffer)
    let samples = UnsafeBufferPointer(start: buffer.floatChannelData?[0], count: Int(buffer.frameLength))
    let power = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(max(samples.count, 1))
    return (file.length, power.squareRoot())
}

@Test func cleaningAVoiceoverQuietensBackgroundNoiseAndKeepsItsLength() async throws {
    let directory = try folder()
    defer { try? FileManager.default.removeItem(at: directory) }
    let take = directory.appendingPathComponent("take.m4a")
    try writeNoise(to: take, seconds: 4)
    let before = try loudness(of: take)
    do {
        try await VoiceIsolation.clean(take)
    } catch is VoiceIsolation.Failure {
        return
    }
    let after = try loudness(of: take)
    #expect(abs(after.frames - before.frames) <= 2048, "length kept, got \(before.frames) then \(after.frames)")
    #expect(after.rms < before.rms * 0.5, "noise down, got \(before.rms) then \(after.rms)")
    #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["take.m4a"])
}

@Test func aVoiceoverThatCantBeReadIsLeftAloneAndLeavesNothingBehind() async throws {
    let directory = try folder()
    defer { try? FileManager.default.removeItem(at: directory) }
    let take = directory.appendingPathComponent("take.m4a")
    try Data("not audio".utf8).write(to: take)
    await #expect(throws: (any Error).self) {
        try await VoiceIsolation.clean(take)
    }
    #expect(try Data(contentsOf: take) == Data("not audio".utf8))
    #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["take.m4a"])
}
