import Foundation

public struct RecordingTimeline: Sendable {
    private var accumulated: TimeInterval = 0
    private var runningSince: Date?
    private var mutedSince: TimeInterval?
    public private(set) var mutes = CutList()

    public init() {}

    public var isMuted: Bool { mutedSince != nil }

    public func elapsed(at date: Date) -> TimeInterval {
        accumulated + (runningSince.map { date.timeIntervalSince($0) } ?? 0)
    }

    public mutating func run(at date: Date) {
        runningSince = date
    }

    public mutating func hold(at date: Date) {
        accumulated = elapsed(at: date)
        runningSince = nil
    }

    public mutating func toggleMute(at date: Date) {
        if isMuted {
            endMute(at: date)
        } else {
            mutedSince = elapsed(at: date)
        }
    }

    public mutating func endMute(at date: Date) {
        if let mutedSince {
            mutes = mutes.adding(mutedSince..<elapsed(at: date))
        }
        mutedSince = nil
    }
}
