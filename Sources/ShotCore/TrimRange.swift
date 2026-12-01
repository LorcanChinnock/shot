import Foundation

public enum TrimHandle: Sendable {
    case start, end
}

public struct TrimRange: Equatable, Sendable {
    public static let minimumLength: Double = 0.1

    public private(set) var start: Double
    public private(set) var end: Double

    public init(duration: Double) {
        start = 0
        end = max(0, duration)
    }

    public init(start: Double, end: Double, duration: Double) {
        let clamped = [start, end].map { min(max($0, 0), max(0, duration)) }
        self.start = clamped.min()!
        self.end = clamped.max()!
    }

    public var length: Double { end - start }

    public func isFull(duration: Double) -> Bool {
        start <= 0 && end >= duration
    }

    public func moving(_ handle: TrimHandle, to time: Double, duration: Double) -> TrimRange {
        guard duration > Self.minimumLength else {
            return self
        }
        var moved = self
        switch handle {
        case .start:
            moved.start = min(max(time, 0), end - Self.minimumLength)
        case .end:
            moved.end = max(min(time, duration), start + Self.minimumLength)
        }
        return moved
    }

    public func playbackStart(from current: Double, endTolerance: Double = 0.01) -> Double {
        current >= start && current < end - endTolerance ? current : start
    }
}

public enum Timecode {
    public static func string(_ seconds: Double) -> String {
        let hundredths = Int((max(0, seconds) * 100).rounded(.down))
        let minutes = hundredths / 6000
        let secs = hundredths / 100 % 60
        return "\(minutes):" + String(format: "%02d.%02d", secs, hundredths % 100)
    }
}

public struct TrimTimeline: Sendable {
    public static let handleWidth: CGFloat = 8
    public static let slop: CGFloat = 6

    public let duration: Double
    public let minX: CGFloat
    public let width: CGFloat

    public init(duration: Double, minX: CGFloat, width: CGFloat) {
        self.duration = duration
        self.minX = minX
        self.width = width
    }

    public func x(for time: Double) -> CGFloat {
        guard duration > 0 else {
            return minX
        }
        return minX + width * CGFloat(min(max(time, 0), duration) / duration)
    }

    public func time(at x: CGFloat) -> Double {
        guard width > 0 else {
            return 0
        }
        return duration * Double(min(max((x - minX) / width, 0), 1))
    }

    public func handle(at x: CGFloat, range: TrimRange) -> TrimHandle? {
        let startX = self.x(for: range.start), endX = self.x(for: range.end)
        let toStart = distance(from: x, to: startX - Self.handleWidth...startX)
        let toEnd = distance(from: x, to: endX...endX + Self.handleWidth)
        guard min(toStart, toEnd) <= Self.slop else {
            return nil
        }
        return toStart <= toEnd ? .start : .end
    }

    private func distance(from x: CGFloat, to span: ClosedRange<CGFloat>) -> CGFloat {
        x < span.lowerBound ? span.lowerBound - x : max(0, x - span.upperBound)
    }

    public static func thumbnailCount(width: CGFloat, height: CGFloat, aspectRatio: CGFloat) -> Int {
        let frameWidth = height * aspectRatio
        guard frameWidth > 0 else {
            return 1
        }
        return max(1, Int((width / frameWidth).rounded(.up)))
    }

    public func thumbnailTimes(count: Int) -> [Double] {
        (0..<max(1, count)).map { duration * (Double($0) + 0.5) / Double(max(1, count)) }
    }
}
