public struct ThumbnailCache<Frame> {
    private let limit: Int
    private var frames: [(time: Double, frame: Frame)] = []

    public init(limit: Int = 600) {
        self.limit = limit
    }

    public mutating func insert(_ frame: Frame, at time: Double) {
        frames.removeAll { $0.time == time }
        frames.append((time, frame))
        if frames.count > limit {
            frames.removeFirst(frames.count - limit)
        }
    }

    public func frames(for times: [Double], spacing: Double) -> [Frame?] {
        times.map { time in
            guard let nearest = frames.min(by: { abs($0.time - time) < abs($1.time - time) }), abs(nearest.time - time) <= spacing / 4 else {
                return nil
            }
            return nearest.frame
        }
    }
}
