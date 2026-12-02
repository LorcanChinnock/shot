import Foundation

public struct WaveformPeak: Equatable, Sendable {
    public var min: Float
    public var max: Float

    public init(min: Float, max: Float) {
        self.min = min
        self.max = max
    }
}

public struct Waveform: Equatable, Sendable {
    public static let peaksPerSecond = 100

    public let peaks: [WaveformPeak]
    public let duration: Double

    public init(peaks: [WaveformPeak], duration: Double) {
        self.peaks = peaks
        self.duration = duration
    }

    public func peaks(in range: Range<Double>, count: Int) -> [WaveformPeak] {
        guard count > 0, !peaks.isEmpty, range.upperBound > range.lowerBound else {
            return []
        }
        let perSecond = Double(peaks.count) / max(duration, .leastNonzeroMagnitude)
        return (0..<count).map { index in
            let from = range.lowerBound + (range.upperBound - range.lowerBound) * Double(index) / Double(count)
            let to = range.lowerBound + (range.upperBound - range.lowerBound) * Double(index + 1) / Double(count)
            let first = min(max(Int((from * perSecond).rounded(.down)), 0), peaks.count - 1)
            let last = min(max(Int((to * perSecond).rounded(.up)) - 1, first), peaks.count - 1)
            return peaks[first...last].reduce(WaveformPeak(min: 0, max: 0)) { WaveformPeak(min: min($0.min, $1.min), max: max($0.max, $1.max)) }
        }
    }

    public static func peaks(of samples: some Sequence<Float>, sampleRate: Double) -> [WaveformPeak] {
        var reducer = PeakReducer(sampleRate: sampleRate)
        samples.forEach { reducer.add($0) }
        return reducer.finish()
    }

    public static func load(_ url: URL) async throws -> Waveform? {
        let media = try await AVVideoReader.info(of: url)
        guard media.hasAudio else {
            return nil
        }
        return try await Task.detached(priority: .utility) {
            let sampleRate = 8000.0
            var reducer = PeakReducer(sampleRate: sampleRate)
            try await AVVideoReader.readMonoSamples(of: url, sampleRate: sampleRate) { samples in
                try Task.checkCancellation()
                samples.forEach { reducer.add($0) }
            }
            return Waveform(peaks: reducer.finish(), duration: media.duration)
        }.value
    }
}

struct PeakReducer: Sendable {
    private let perPeak: Int
    private var peaks: [WaveformPeak] = []
    private var current = WaveformPeak(min: 0, max: 0)
    private var seen = 0

    init(sampleRate: Double) {
        perPeak = max(1, Int((sampleRate / Double(Waveform.peaksPerSecond)).rounded()))
    }

    mutating func add(_ sample: Float) {
        current.min = min(current.min, sample)
        current.max = max(current.max, sample)
        seen += 1
        if seen == perPeak {
            peaks.append(current)
            current = WaveformPeak(min: 0, max: 0)
            seen = 0
        }
    }

    var completed: [WaveformPeak] { peaks }

    mutating func finish() -> [WaveformPeak] {
        if seen > 0 {
            peaks.append(current)
        }
        return peaks
    }
}

public struct LiveWaveform: Sendable {
    private var reducer: PeakReducer?
    private var sampleRate = 0.0
    private var peaks: [WaveformPeak] = []

    public init() {}

    public mutating func add(_ samples: some Sequence<Float>, sampleRate: Double) {
        guard sampleRate > 0 else {
            return
        }
        if reducer == nil || sampleRate != self.sampleRate {
            if let finished = reducer?.finish() {
                peaks += finished
            }
            reducer = PeakReducer(sampleRate: sampleRate)
            self.sampleRate = sampleRate
        }
        for sample in samples {
            reducer?.add(sample)
        }
    }

    public var waveform: Waveform {
        let all = peaks + (reducer?.completed ?? [])
        return Waveform(peaks: all, duration: Double(all.count) / Double(Waveform.peaksPerSecond))
    }
}
