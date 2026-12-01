import Observation

@MainActor
@Observable
final class AppState {
    var isRecording = false {
        didSet { menuBar.recordingChanged(isRecording && !isPaused) }
    }

    var isPaused = false {
        didSet { menuBar.recordingChanged(isRecording && !isPaused) }
    }

    var recordingSeconds: Int?

    var countdown: Int? {
        didSet { menuBar.countdownChanged(from: oldValue, to: countdown) }
    }

    let menuBar = MenuBarAnimation()
}
