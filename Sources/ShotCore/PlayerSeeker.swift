import AVFoundation

@MainActor
public final class PlayerSeeker {
    private static let stuckSeekWait: Duration = .milliseconds(300)
    private static let mostRetries = 3

    private let player: AVPlayer
    private var restingTime = CMTime.zero
    private weak var seekingItem: AVPlayerItem?
    private var latest = 0
    private var isSeeking = false

    public init(_ player: AVPlayer) {
        self.player = player
    }

    public func seek(to time: CMTime) {
        if !isSeeking || seekingItem !== player.currentItem {
            restingTime = player.currentTime()
            seekingItem = player.currentItem
        }
        latest += 1
        start(time, seek: latest, retriesLeft: Self.mostRetries)
    }

    private func start(_ time: CMTime, seek: Int, retriesLeft: Int) {
        isSeeking = true
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] landed in
            Task { @MainActor in
                if landed, self?.latest == seek {
                    self?.isSeeking = false
                }
            }
        }
        guard retriesLeft > 0 else {
            return
        }
        Task { [weak self] in
            try? await Task.sleep(for: Self.stuckSeekWait)
            guard let self, isSeeking, latest == seek, player.rate == 0, let item = player.currentItem, item === seekingItem, item.status == .readyToPlay else {
                return
            }
            _ = await player.seek(to: restingTime, toleranceBefore: .zero, toleranceAfter: .zero)
            guard latest == seek, item === player.currentItem else {
                return
            }
            start(time, seek: seek, retriesLeft: retriesLeft - 1)
        }
    }
}
