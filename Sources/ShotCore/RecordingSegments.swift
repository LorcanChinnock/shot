import Foundation

public struct RecordingSegments: Sendable {
    public private(set) var videos: [URL] = []
    public private(set) var audio: [VideoConcatenator.SegmentAudio] = []

    public init() {}

    public var joinableAudio: [VideoConcatenator.SegmentAudio] {
        audio.count == videos.count ? audio : []
    }

    public mutating func append(_ video: URL, audio segmentAudio: VideoConcatenator.SegmentAudio?) {
        videos.append(video)
        if let segmentAudio {
            audio.append(segmentAudio)
        }
    }

    public mutating func removeLast() -> (video: URL, audio: VideoConcatenator.SegmentAudio?)? {
        guard let video = videos.popLast() else {
            return nil
        }
        return (video, audio.count > videos.count ? audio.popLast() : nil)
    }

    public static func files(in folder: URL, id: String, microphone: Bool, systemAudio: Bool) -> (video: URL, audio: VideoConcatenator.SegmentAudio?) {
        let audio = microphone && systemAudio
            ? VideoConcatenator.SegmentAudio(system: folder.appendingPathComponent("\(id)-system.mov"), microphone: folder.appendingPathComponent("\(id)-microphone.mov"))
            : nil
        return (folder.appendingPathComponent("\(id).mp4"), audio)
    }
}
