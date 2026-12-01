import Foundation

public enum RecordingClock {
    public static func seconds(_ elapsed: TimeInterval) -> Int {
        max(Int(elapsed.rounded(.down)), 0)
    }

    public static func label(_ seconds: Int) -> String {
        let total = max(seconds, 0)
        let hours = total / 3600, minutes = total / 60 % 60, secs = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, secs) : String(format: "%d:%02d", minutes, secs)
    }

    public static func placeholder(_ label: String) -> String {
        let zeroed = String(label.map { $0.isNumber ? "0" : $0 })
        return zeroed.count < 5 ? "00:00" : zeroed
    }

    public static func untilNextSecond(_ elapsed: TimeInterval) -> TimeInterval {
        let fraction = elapsed - elapsed.rounded(.down)
        return 1 - fraction + 0.01
    }
}
