public enum RecordingFrameRate {
    public static let all = [30, 60, 120]
    public static let `default` = 60
    public static let highestH264 = 60

    public static func offered(maximumDisplayRate: Int) -> [Int] {
        all.filter { $0 <= max(maximumDisplayRate, `default`) }
    }

    public static func selectable(maximumDisplayRate: Int, current: Int) -> [Int] {
        let rates = offered(maximumDisplayRate: maximumDisplayRate)
        guard all.contains(current), !rates.contains(current) else { return rates }
        return rates + [current]
    }

    public static func effective(setting: Int, displayRate: Int) -> Int {
        let chosen = all.contains(setting) ? setting : `default`
        return min(chosen, offered(maximumDisplayRate: displayRate).last ?? `default`)
    }

    public static func usesHEVC(fps: Int) -> Bool {
        fps > highestH264
    }
}
