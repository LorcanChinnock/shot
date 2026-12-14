public struct VoiceOverPace: Sendable {
    public static let gridBuildsTileAllowance: Duration = .milliseconds(80)
    public static let repeatingKeysPause: Duration = .milliseconds(200)
    public static let voiceOverFinishesMoveAllowance: Duration = .milliseconds(400)

    private var lastChange: ContinuousClock.Instant?
    private var lastMove: ContinuousClock.Instant?

    public init() {}

    public mutating func nextMove(after change: ContinuousClock.Instant) -> ContinuousClock.Instant {
        let isRepeating = lastChange.map { change - $0 <= Self.voiceOverFinishesMoveAllowance } ?? false
        lastChange = change
        let settled = change + (isRepeating ? Self.repeatingKeysPause : Self.gridBuildsTileAllowance)
        guard let lastMove else {
            return settled
        }
        return max(settled, lastMove + Self.voiceOverFinishesMoveAllowance)
    }

    public mutating func moved(at instant: ContinuousClock.Instant) {
        lastMove = instant
    }
}
