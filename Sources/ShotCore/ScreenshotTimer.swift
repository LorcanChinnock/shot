public enum ScreenshotTimer {
    public static let delays = RecordingStart.countdowns.filter { $0 > 0 }
    public static let defaultDelay = 5
    public static let urlDelays = 1...60
}
