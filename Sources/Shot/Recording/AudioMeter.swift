import AVFoundation
import os
import ShotCore
import SwiftUI

final class AudioMeter: Sendable {
    private let state = OSAllocatedUnfairLock(initialState: 0.0)

    var level: Double { state.withLock { $0 } }

    func reset() {
        state.withLock { $0 = 0 }
    }

    func measure(_ sampleBuffer: CMSampleBuffer) {
        guard let rms = Self.rms(of: sampleBuffer) else {
            return
        }
        let level = AudioLevel.meter(rms: rms)
        state.withLock { $0 = max(level, $0 * 0.9) }
    }

    static func monoSamples(of sampleBuffer: CMSampleBuffer) -> (values: [Float], sampleRate: Double)? {
        guard let description = sampleBuffer.formatDescription, sampleBuffer.numSamples > 0 else {
            return nil
        }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        let frames = AVAudioFrameCount(sampleBuffer.numSamples)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
            return nil
        }
        buffer.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList) == noErr else {
            return nil
        }
        let count = Int(frames), stride = buffer.stride
        let values: [Float]
        if let data = buffer.floatChannelData {
            values = (0..<count).map { data[0][$0 * stride] }
        } else if let data = buffer.int16ChannelData {
            values = (0..<count).map { Float(data[0][$0 * stride]) / Float(Int16.max) }
        } else if let data = buffer.int32ChannelData {
            values = (0..<count).map { Float(data[0][$0 * stride]) / Float(Int32.max) }
        } else {
            return nil
        }
        return (values, format.sampleRate)
    }

    private static func rms(of sampleBuffer: CMSampleBuffer) -> Float? {
        guard let description = sampleBuffer.formatDescription, sampleBuffer.numSamples > 0 else {
            return nil
        }
        let frames = AVAudioFrameCount(sampleBuffer.numSamples)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: AVAudioFormat(cmAudioFormatDescription: description), frameCapacity: frames) else {
            return nil
        }
        buffer.frameLength = frames
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList) == noErr else {
            return nil
        }
        let count = Int(frames) * buffer.stride
        if let data = buffer.floatChannelData {
            return AudioLevel.rms(UnsafeBufferPointer(start: data[0], count: count))
        }
        if let data = buffer.int16ChannelData {
            return AudioLevel.rms(UnsafeBufferPointer(start: data[0], count: count).lazy.map { Float($0) / Float(Int16.max) })
        }
        if let data = buffer.int32ChannelData {
            return AudioLevel.rms(UnsafeBufferPointer(start: data[0], count: count).lazy.map { Float($0) / Float(Int32.max) })
        }
        return nil
    }
}

struct LevelMeter: View {
    let meter: AudioMeter
    var muted = false
    private static let bars = 8
    private static let unlit = Color(light: Color(hex: 0x16161A).opacity(0.12), dark: .white.opacity(0.16))
    private static let unlitContrast = Color(light: Color(hex: 0x16161A).opacity(0.3), dark: .white.opacity(0.35))
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: muted)) { _ in
            let lit = muted ? 0 : LevelBars.lit(meter.level, of: Self.bars)
            HStack(spacing: 2) {
                ForEach(0..<Self.bars, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1, style: .circular)
                        .fill(index < lit ? color(index) : contrast == .increased ? Self.unlitContrast : Self.unlit)
                        .frame(width: 4, height: 10)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(Text(muted ? "Microphone level, muted" : "Microphone level"))
            .accessibilityValue(muted ? Text(verbatim: "") : value(lit: lit))
        }
    }

    private func value(lit: Int) -> Text {
        if lit == 0 {
            return Text("No sound")
        }
        return lit >= LevelBars.loudFrom(of: Self.bars) ? Text("Loud") : Text("Hearing sound")
    }

    private func color(_ index: Int) -> Color {
        index >= LevelBars.loudFrom(of: Self.bars) ? MicLevelBars.loud : Theme.success
    }
}

struct MicLevelBars: View {
    let meter: AudioMeter
    var active = true
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.textSize) private var textSize

    static let loud = Color(hex: 0xFFB648)

    var body: some View {
        let scale = CGFloat(textSize.scale)
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !active)) { _ in
            let lit = active ? LevelBars.lit(meter.level) : 0
            HStack(spacing: 2) {
                ForEach(0..<LevelBars.count, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1, style: .circular)
                        .fill(color(index, lit: index < lit))
                        .frame(width: (5 * scale).rounded(), height: (4 * scale).rounded())
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func color(_ index: Int, lit: Bool) -> Color {
        guard lit else {
            return Color.white.opacity(contrast == .increased ? 0.4 : 0.18)
        }
        return index >= LevelBars.loudFrom ? Self.loud : Theme.success
    }
}

struct MicLevelColumns: View {
    let meter: AudioMeter
    var active = true
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.textSize) private var textSize

    private static let heights: [CGFloat] = [5, 8, 11, 14]

    var body: some View {
        let scale = CGFloat(textSize.scale)
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !active)) { _ in
            let lit = active ? LevelBars.lit(meter.level, of: Self.heights.count) : 0
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(Self.heights.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1, style: .circular)
                        .fill(color(index, lit: index < lit))
                        .frame(width: (3 * scale).rounded(), height: (Self.heights[index] * scale).rounded())
                }
            }
            .frame(height: (14 * scale).rounded(), alignment: .bottom)
        }
        .accessibilityHidden(true)
    }

    private func color(_ index: Int, lit: Bool) -> Color {
        guard lit else {
            return Color.white.opacity(contrast == .increased ? 0.4 : 0.25)
        }
        return index == Self.heights.count - 1 ? MicLevelBars.loud : Theme.success
    }
}
