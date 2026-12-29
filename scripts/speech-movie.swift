import AVFoundation
import CoreVideo

let speech = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
let movie = URL(fileURLWithPath: CommandLine.arguments[2])
let size = (width: 1280, height: 720)
let frameRate: Int32 = 10

enum MovieError: Error {
    case noSpeech
    case noFrame
    case failed(String)
}

guard let track = try await speech.loadTracks(withMediaType: .audio).first else {
    throw MovieError.noSpeech
}
let duration = try await speech.load(.duration)

try? FileManager.default.removeItem(at: movie)
let writer = try AVAssetWriter(outputURL: movie, fileType: .mp4)
let picture = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: size.width,
    AVVideoHeightKey: size.height,
])
let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [
    AVFormatIDKey: kAudioFormatMPEG4AAC,
    AVSampleRateKey: 44100,
    AVNumberOfChannelsKey: 1,
])
let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: picture, sourcePixelBufferAttributes: nil)
writer.add(picture)
writer.add(sound)

let reader = try AVAssetReader(asset: speech)
let samples = AVAssetReaderTrackOutput(track: track, outputSettings: [
    AVFormatIDKey: kAudioFormatLinearPCM,
    AVSampleRateKey: 44100,
    AVNumberOfChannelsKey: 1,
])
reader.add(samples)

var made: CVPixelBuffer?
CVPixelBufferCreate(nil, size.width, size.height, kCVPixelFormatType_32BGRA, nil, &made)
guard let frame = made else {
    throw MovieError.noFrame
}
CVPixelBufferLockBaseAddress(frame, [])
memset(CVPixelBufferGetBaseAddress(frame), 0x60, CVPixelBufferGetDataSize(frame))
CVPixelBufferUnlockBaseAddress(frame, [])

reader.startReading()
writer.startWriting()
writer.startSession(atSourceTime: .zero)

let frameCount = Int64((duration.seconds * Double(frameRate)).rounded(.up))
var nextFrame: Int64 = 0
var soundEnded = false
while nextFrame < frameCount || !soundEnded {
    var waited = true
    if nextFrame < frameCount, picture.isReadyForMoreMediaData {
        frames.append(frame, withPresentationTime: CMTime(value: nextFrame, timescale: frameRate))
        nextFrame += 1
        waited = false
        if nextFrame == frameCount {
            picture.markAsFinished()
        }
    }
    if !soundEnded, sound.isReadyForMoreMediaData {
        if let sample = samples.copyNextSampleBuffer() {
            sound.append(sample)
        } else {
            sound.markAsFinished()
            soundEnded = true
        }
        waited = false
    }
    if writer.status == .failed {
        throw MovieError.failed(String(describing: writer.error))
    }
    if waited {
        try await Task.sleep(for: .milliseconds(5))
    }
}
await writer.finishWriting()
guard writer.status == .completed else {
    throw MovieError.failed(String(describing: writer.error))
}
