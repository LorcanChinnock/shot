import AVFoundation
import Cocoa
import ScreenCaptureKit

final class Recorder: NSObject, SCStreamOutput, @unchecked Sendable {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    private(set) var frames = 0
    private var started = false

    init(output: URL, width: Int, height: Int) throws {
        try? FileManager.default.removeItem(at: output)
        writer = try AVAssetWriter(outputURL: output, fileType: .mov)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.proRes422,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
        writer.startWriting()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]]
        guard let raw = info?.first?[.status] as? Int, raw == SCFrameStatus.complete.rawValue, input.isReadyForMoreMediaData else { return }
        if !started {
            started = true
            writer.startSession(atSourceTime: buffer.presentationTimeStamp)
        }
        if input.append(buffer) { frames += 1 }
    }
}

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    print("usage: record <out.mov> [--x 0 --y 0 --width 1920 --height 1243]   (points on the main display; stop with Ctrl-C)")
    exit(2)
}
func option(_ name: String, _ fallback: Double) -> Double {
    arguments.firstIndex(of: "--\(name)").flatMap { Double(arguments[$0 + 1]) } ?? fallback
}

let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
let display = content.displays.first { $0.displayID == CGMainDisplayID() }!
let scale = NSScreen.main?.backingScaleFactor ?? 2
let region = CGRect(x: option("x", 0), y: option("y", 0), width: option("width", Double(display.width)), height: option("height", Double(display.height)))
let configuration = SCStreamConfiguration()
configuration.sourceRect = region
configuration.width = Int(region.width * scale)
configuration.height = Int(region.height * scale)
configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
configuration.pixelFormat = kCVPixelFormatType_32BGRA
configuration.colorSpaceName = CGColorSpace.sRGB
configuration.showsCursor = true
configuration.queueDepth = 8

let recorder = try Recorder(output: URL(fileURLWithPath: arguments[1]), width: configuration.width, height: configuration.height)
let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: configuration, delegate: nil)
try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: DispatchQueue(label: "frames"))
try await stream.startCapture()
print("recording \(configuration.width)x\(configuration.height)")
fflush(stdout)

let stop = AsyncStream<Void> { continuation in
    signal(SIGINT, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
    source.setEventHandler { continuation.yield() }
    source.resume()
    objc_setAssociatedObject(recorder, "signal", source, .OBJC_ASSOCIATION_RETAIN)
}
for await _ in stop { break }
try await stream.stopCapture()
recorder.input.markAsFinished()
await recorder.writer.finishWriting()
print("saved \(recorder.frames) frames")
