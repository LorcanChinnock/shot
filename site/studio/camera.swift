import AVFoundation
import CoreImage

struct Key: Decodable { let t, x, y, w: Double }
struct Shot: Decodable { let from, to, speed: Double; let keys: [Key] }
struct Plan: Decodable { let width, height: Int; let scale: Double; let fade: Double; let shots: [Shot] }

let arguments = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: arguments[1]))
let plan = try JSONDecoder().decode(Plan.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[2])))
let output = URL(fileURLWithPath: arguments[3])
try? FileManager.default.removeItem(at: output)

let track = try await asset.loadTracks(withMediaType: .video)[0]
let size = try await track.load(.naturalSize)
let generator = AVAssetImageGenerator(asset: asset)
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
generator.appliesPreferredTrackTransform = true

let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: plan.width,
    AVVideoHeightKey: plan.height,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: plan.width * plan.height * 3, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: plan.width,
    kCVPixelBufferHeightKey as String: plan.height,
])
writer.add(input)
writer.shouldOptimizeForNetworkUse = true
writer.startWriting()
writer.startSession(atSourceTime: .zero)

let context = CIContext()
let fps = 60.0
var frame = 0

func ease(_ p: Double) -> Double { p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2 }

func camera(_ keys: [Key], at t: Double) -> Key {
    guard let next = keys.firstIndex(where: { $0.t > t }) else { return keys.last! }
    if next == 0 { return keys[0] }
    let a = keys[next - 1], b = keys[next]
    let p = ease((t - a.t) / (b.t - a.t))
    return Key(t: t, x: a.x + (b.x - a.x) * p, y: a.y + (b.y - a.y) * p, w: a.w * pow(b.w / a.w, p))
}

var previous: CIImage?
var lastSource: CGImage?

for shot in plan.shots {
    let count = Int(((shot.to - shot.from) / shot.speed) * fps)
    let tail = previous
    for index in 0..<count {
        let t = shot.from + Double(index) / fps * shot.speed
        if let image = try? generator.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) { lastSource = image }
        let source = CIImage(cgImage: lastSource!)
        let view = camera(shot.keys, at: t)
        let width = min(view.w * plan.scale, size.width)
        let height = min(width * Double(plan.height) / Double(plan.width), size.height)
        let x = max(0, min(size.width - width, view.x * plan.scale - width / 2))
        let y = max(0, min(size.height - height, view.y * plan.scale - height / 2))
        let factor = Double(plan.width) / width
        var picture = source
            .transformed(by: CGAffineTransform(translationX: -x, y: -(size.height - y - height)))
            .clampedToExtent()
            .applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: factor])
            .cropped(to: CGRect(x: 0, y: 0, width: plan.width, height: plan.height))
        let mix = Double(index) / (plan.fade * fps)
        if let tail, mix < 1 {
            picture = tail.applyingFilter("CIDissolveTransition", parameters: [kCIInputTargetImageKey: picture, kCIInputTimeKey: ease(mix)])
                .cropped(to: CGRect(x: 0, y: 0, width: plan.width, height: plan.height))
        }
        while !input.isReadyForMoreMediaData { usleep(2000) }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
        context.render(picture, to: buffer!)
        adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
        frame += 1
        if index == count - 1 { previous = CIImage(cgImage: context.createCGImage(picture, from: CGRect(x: 0, y: 0, width: plan.width, height: plan.height))!) }
    }
}
input.markAsFinished()
await writer.finishWriting()
print("\(output.lastPathComponent) \(frame) frames", writer.status == .completed ? "ok" : String(describing: writer.error))
