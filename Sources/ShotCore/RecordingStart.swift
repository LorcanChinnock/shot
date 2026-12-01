public struct RecordingStart: Equatable, Sendable {
    public static let countdowns = [0, 3, 5, 10]

    public let showsSetup: Bool
    public let countdown: Int

    public init(showsSetup: Bool, countdown: Int) {
        self.showsSetup = showsSetup
        self.countdown = countdown
    }

    public static func after(adjustBeforeRecording: Bool, countdown: Int, optionHeld: Bool) -> RecordingStart {
        RecordingStart(showsSetup: adjustBeforeRecording || optionHeld, countdown: countdowns.contains(countdown) ? countdown : 0)
    }
}
