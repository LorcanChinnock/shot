import Foundation

public enum SegmentRecovery {
    public static let settleTime: TimeInterval = 600

    public struct File: Equatable, Sendable {
        public let name: String
        public let modified: Date

        public init(name: String, modified: Date) {
            self.name = name
            self.modified = modified
        }
    }

    public struct Segment: Equatable, Sendable {
        public let id: String
        public let video: String
        public let system: String?
        public let microphone: String?
        public let modified: Date

        public var files: [String] { [video] + [system, microphone].compactMap { $0 } }
    }

    public struct Plan: Equatable, Sendable {
        public let segments: [Segment]
        public let orphans: [String]
    }

    public struct Leftover: Equatable, Sendable {
        public let segments: [Segment]
        public let seconds: Int

        public init(segments: [Segment], durations: [TimeInterval]) {
            self.segments = segments
            let total = durations.filter(\.isFinite).reduce(0, +)
            seconds = max(Int(total.rounded()), 1)
        }

        public var parts: Int { segments.count }
        public var length: String { RecordingClock.label(seconds) }
        public var files: [String] { segments.flatMap(\.files) }
    }

    private static let videoSuffix = ".mp4"
    private static let systemSuffix = "-system.mov"
    private static let microphoneSuffix = "-microphone.mov"

    public static func plan(_ files: [File], now: Date = Date()) -> Plan {
        let cutoff = now.addingTimeInterval(-settleTime)
        var videos: [String: File] = [:]
        var system: [String: File] = [:]
        var microphone: [String: File] = [:]
        var orphans: [String] = []
        for file in files where file.modified < cutoff {
            if file.name.hasSuffix(systemSuffix) {
                system[String(file.name.dropLast(systemSuffix.count))] = file
            } else if file.name.hasSuffix(microphoneSuffix) {
                microphone[String(file.name.dropLast(microphoneSuffix.count))] = file
            } else if file.name.hasSuffix(videoSuffix) {
                videos[String(file.name.dropLast(videoSuffix.count))] = file
            } else {
                orphans.append(file.name)
            }
        }
        let segments = videos.map { id, video in
            Segment(id: id, video: video.name, system: system[id]?.name, microphone: microphone[id]?.name, modified: video.modified)
        }
        .sorted { ($0.modified, $0.id) < ($1.modified, $1.id) }
        orphans += system.filter { videos[$0.key] == nil }.values.map(\.name)
        orphans += microphone.filter { videos[$0.key] == nil }.values.map(\.name)
        return Plan(segments: segments, orphans: orphans.sorted())
    }

    public static func audio(of segments: [Segment]) -> [(system: String, microphone: String)]? {
        var pairs: [(system: String, microphone: String)] = []
        for segment in segments {
            guard let system = segment.system, let microphone = segment.microphone else {
                return nil
            }
            pairs.append((system, microphone))
        }
        return pairs.isEmpty ? nil : pairs
    }
}
