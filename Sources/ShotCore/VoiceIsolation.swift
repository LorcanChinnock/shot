import AudioToolbox
import AVFoundation
import Foundation

public enum VoiceIsolation {
    public enum Failure: Error, Equatable, Sendable {
        case unavailable
        case renderFailed
    }

    static let chunk: AVAudioFrameCount = 4096
    static var codec: [String: Any] {
        [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 128_000,
        ]
    }

    public static func clean(_ url: URL) async throws {
        let cleaned = url.deletingLastPathComponent().appendingPathComponent("Cleaned \(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: cleaned) }
        try await Task.detached(priority: .userInitiated) {
            try render(from: url, to: cleaned)
        }.value
        _ = try FileManager.default.replaceItemAt(url, withItemAt: cleaned)
    }

    static func render(from input: URL, to output: URL, settings: [String: Any] = codec) throws {
        let source = try AVAudioFile(forReading: input)
        let format = source.processingFormat
        let effect = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
            componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_AUSoundIsolation,
            componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0
        ))
        guard AudioUnitSetParameter(effect.audioUnit, kAUSoundIsolationParam_SoundToIsolate, kAudioUnitScope_Global, 0, Float(kAUSoundIsolationSoundType_HighQualityVoice), 0) == noErr,
              AudioUnitSetParameter(effect.audioUnit, kAUSoundIsolationParam_WetDryMixPercent, kAudioUnitScope_Global, 0, 100, 0) == noErr else {
            throw Failure.unavailable
        }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.attach(effect)
        engine.connect(player, to: effect, format: format)
        engine.connect(effect, to: engine.mainMixerNode, format: format)
        do {
            try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: chunk)
            try engine.start()
        } catch {
            throw Failure.unavailable
        }
        defer { engine.stop() }
        player.scheduleFile(source, at: nil)
        player.play()

        var toSkip = AVAudioFramePosition((effect.auAudioUnit.latency * format.sampleRate).rounded())
        let wanted = source.length + toSkip
        let result = try AVAudioFile(forWriting: output, settings: settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: chunk) else {
            throw Failure.renderFailed
        }
        while engine.manualRenderingSampleTime < wanted {
            let count = AVAudioFrameCount(min(Int64(chunk), wanted - engine.manualRenderingSampleTime))
            guard try engine.renderOffline(count, to: buffer) != .error else {
                throw Failure.renderFailed
            }
            let skipped = AVAudioFrameCount(min(AVAudioFramePosition(buffer.frameLength), toSkip))
            toSkip -= AVAudioFramePosition(skipped)
            guard skipped < buffer.frameLength else {
                continue
            }
            if skipped > 0, let channels = buffer.floatChannelData {
                let kept = Int(buffer.frameLength - skipped)
                for channel in 0..<Int(format.channelCount) {
                    memmove(channels[channel], channels[channel] + Int(skipped), kept * MemoryLayout<Float>.size)
                }
                buffer.frameLength = AVAudioFrameCount(kept)
            }
            try result.write(from: buffer)
        }
    }
}
