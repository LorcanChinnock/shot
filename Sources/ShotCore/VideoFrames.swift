import AVFoundation
import Foundation

public struct VideoFrame {
    public let requestedTime: Double
    public let decoded: Result<(time: Double, image: CGImage), any Error>

    public init(requestedTime: Double, decoded: Result<(time: Double, image: CGImage), any Error>) {
        self.requestedTime = requestedTime
        self.decoded = decoded
    }
}

public struct VideoFrames {
    let asset: AVAsset
    let videoComposition: AVVideoComposition?
    public let duration: Double
    public let size: CGSize?

    public init(url: URL) async throws {
        let media = try await AVVideoReader.info(of: url)
        asset = AVURLAsset(url: url)
        videoComposition = nil
        duration = media.duration
        size = media.size
    }

    public init(_ composition: ProjectComposition) async throws {
        asset = composition.asset
        videoComposition = composition.videoComposition
        duration = try await composition.asset.load(.duration).seconds
        size = try await composition.asset.loadTracks(withMediaType: .video).isEmpty ? nil : composition.videoComposition.renderSize
    }

    func readFrames(at times: [Double], maxSize: CGSize, tolerance: Double?, _ body: (VideoFrame) throws -> Void) async throws {
        try await AVVideoReader.readFrames(of: asset, drawnBy: videoComposition, at: times, maxSize: maxSize, tolerance: tolerance, body)
    }
}
