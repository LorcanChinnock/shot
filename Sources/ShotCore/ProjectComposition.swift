import AVFoundation
import CoreImage
import Synchronization

public struct ProjectComposition: @unchecked Sendable {
    public let asset: AVMutableComposition
    public let videoComposition: AVVideoComposition
    public let audioMix: AVAudioMix?
    public let duration: Double
    public let live: LiveAnnotations
}

extension CompositionBuilder {
    static let maximumFrameRate: Float = 120

    public static func build(_ project: Project) async throws -> ProjectComposition {
        let composition = AVMutableComposition()
        var assets: [URL: AVURLAsset] = [:]
        func asset(_ url: URL) -> AVURLAsset {
            if let known = assets[url] {
                return known
            }
            let new = AVURLAsset(url: url)
            assets[url] = new
            return new
        }

        var layers: [UUID: ClipLayer] = [:]
        var frameRate: Float = 30
        for track in project.videoTracks {
            guard let target = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw BuildError.cannotInsert(String(localized: "the video"))
            }
            for clip in track.clips.sorted(by: { $0.start < $1.start }) {
                guard let source = try await asset(clip.source).loadTracks(withMediaType: .video).first else {
                    throw BuildError.noVideo(clip.source.lastPathComponent)
                }
                let (naturalSize, transform, rate) = try await source.load(.naturalSize, .preferredTransform, .nominalFrameRate)
                do {
                    try insert(clip, of: source, into: target)
                } catch {
                    throw BuildError.cannotInsert(clip.source.lastPathComponent)
                }
                frameRate = max(frameRate, min(rate, maximumFrameRate))
                let bounds = CGRect(origin: .zero, size: naturalSize).applying(transform)
                layers[clip.id] = ClipLayer(
                    trackID: target.trackID,
                    orientation: transform.concatenating(CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY)),
                    clip: clip,
                    canvas: project.canvasSize
                )
            }
        }

        var parameters: [AVMutableAudioMixInputParameters] = []
        let duck = project.voiceoverDuck
        for track in project.tracks where track.kind == .audio && !track.isMuted {
            guard let target = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw BuildError.cannotInsert(String(localized: "the sound"))
            }
            let mix = AVMutableAudioMixInputParameters(track: target)
            for clip in track.clips.sorted(by: { $0.start < $1.start }) {
                guard let source = try await asset(clip.source).loadTracks(withMediaType: .audio).first else {
                    continue
                }
                try insert(clip, of: source, into: target)
                setVolume(of: clip, in: mix, ducking: track.isVoiceover ? nil : duck)
            }
            parameters.append(mix)
        }

        let duration = composition.duration
        let canvas = evenSize(project.canvasSize)
        let output = project.outputRect
        let live = LiveAnnotations()
        let notes = Dictionary(uniqueKeysWithValues: project.annotationClips.map { ($0.id, $0) })
        var instructions: [ProjectInstruction] = []
        let segments = project.videoSegments()
        for (index, segment) in segments.enumerated() {
            let start = time(segment.range.lowerBound)
            let end = index == segments.count - 1 ? max(duration, start) : time(segment.range.upperBound)
            let stack = segment.layers.compactMap { layer -> ProjectInstruction.Layer? in
                switch layer {
                case let .clip(id): layers[id].map(ProjectInstruction.Layer.picture)
                case let .annotation(id): notes[id].map(ProjectInstruction.Layer.annotation)
                }
            }
            instructions.append(ProjectInstruction(timeRange: CMTimeRange(start: start, end: end), layers: stack, live: live, canvas: canvas, output: output))
        }

        let video = AVMutableVideoComposition()
        video.customVideoCompositorClass = ProjectCompositor.self
        video.renderSize = output.size
        video.frameDuration = CMTime(value: 1, timescale: CMTimeScale(frameRate.rounded()))
        video.instructions = instructions
        let audioMix: AVAudioMix? = parameters.isEmpty ? nil : {
            let mix = AVMutableAudioMix()
            mix.inputParameters = parameters
            return mix
        }()
        return ProjectComposition(asset: composition, videoComposition: video, audioMix: audioMix, duration: duration.seconds, live: live)
    }

    private static func insert(_ clip: Clip, of source: AVAssetTrack, into target: AVMutableCompositionTrack) throws {
        let start = time(clip.start)
        try target.insertTimeRange(timeRange(clip.sourceStart, clip.sourceLength), of: source, at: start)
        if clip.speed != 1 {
            target.scaleTimeRange(CMTimeRange(start: start, duration: time(clip.sourceLength)), toDuration: time(clip.end) - start)
        }
    }

    private static func setVolume(of clip: Clip, in mix: AVMutableAudioMixInputParameters, ducking: VoiceoverDucking.Envelope?) {
        let schedule = clip.volumeSchedule(ducking: ducking)
        mix.setVolume(Float(schedule.initial), at: time(clip.start))
        for ramp in schedule.ramps {
            mix.setVolumeRamp(fromStartVolume: Float(ramp.from), toEndVolume: Float(ramp.to), timeRange: CMTimeRange(start: time(ramp.start), end: time(ramp.end)))
        }
        if let last = schedule.ramps.last, last.end < clip.end - 1e-3 {
            mix.setVolume(Float(last.to), at: time(last.end))
        }
    }

    static func evenSize(_ size: CGSize) -> CGSize {
        LayerGeometry.evenSize(size)
    }

    private static func time(_ seconds: Double) -> CMTime {
        CMTime(seconds: seconds, preferredTimescale: VideoTimescale.standard)
    }

    private static func timeRange(_ start: Double, _ length: Double) -> CMTimeRange {
        CMTimeRange(start: time(start), duration: time(length))
    }
}

struct ClipLayer: Sendable {
    var trackID: CMPersistentTrackID
    var orientation: CGAffineTransform
    var clip: Clip
    var canvas: CGSize
}

final class ProjectInstruction: NSObject, AVVideoCompositionInstructionProtocol, @unchecked Sendable {
    let timeRange: CMTimeRange
    let enablePostProcessing = false
    let containsTweening = true
    let requiredSourceTrackIDs: [NSValue]?
    let passthroughTrackID = kCMPersistentTrackID_Invalid
    enum Layer {
        case picture(ClipLayer)
        case annotation(AnnotationClip)
    }

    let layers: [Layer]
    let live: LiveAnnotations
    let canvas: CGSize
    let output: CGRect

    init(timeRange: CMTimeRange, layers: [Layer], live: LiveAnnotations, canvas: CGSize, output: CGRect? = nil) {
        self.timeRange = timeRange
        self.layers = layers
        self.live = live
        self.canvas = canvas
        self.output = output ?? CGRect(origin: .zero, size: canvas)
        let tracks = layers.compactMap { if case let .picture(layer) = $0 { layer.trackID } else { nil } }
        requiredSourceTrackIDs = Array(Set(tracks)).sorted().map { NSNumber(value: $0) }
        super.init()
    }
}

final class RequestLog: Sendable {
    enum Event: Equatable, Sendable, CustomStringConvertible {
        case started(Double)
        case finished(Double)
        case cancelled(Double)
        case failed(Double)
        case cancelAll

        var description: String {
            switch self {
            case let .started(time): "started \(time)"
            case let .finished(time): "finished \(time)"
            case let .cancelled(time): "cancelled \(time)"
            case let .failed(time): "failed \(time)"
            case .cancelAll: "cancel all"
            }
        }
    }

    private let state = Mutex<[Event]?>(nil)

    func start() {
        state.withLock { $0 = [] }
    }

    func record(_ event: Event) {
        state.withLock { $0?.append(event) }
    }

    var events: [Event] {
        state.withLock { $0 ?? [] }
    }
}

final class ProjectFrameDrawer: @unchecked Sendable {
    static let pixelFormat = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]

    private let context = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])
    private let overlays = OverlayCache()
    private let shadows = ClipShadowCache()
    private let edges = ClipEdgeCache()

    func draw(
        _ instruction: ProjectInstruction, at time: Double, into output: CVPixelBuffer, isCancelled: () -> Bool = { false }, frame: (ClipLayer) -> CVPixelBuffer?
    ) -> Bool {
        let canvas = CGRect(origin: .zero, size: instruction.canvas)
        var image = CIImage(color: .black).cropped(to: canvas)
        var firstFrame: CVPixelBuffer?
        let (hidden, drawn, clipStyles) = instruction.live.snapshot()
        let stack = instruction.layers.compactMap { layer -> FrameLayers.Source<(layer: ClipLayer, frame: CVPixelBuffer)>? in
            switch layer {
            case let .annotation(clip): .annotation(clip)
            case let .picture(layer): frame(layer).map { .picture((layer, $0), layer.clip) }
            }
        }
        let layers = FrameLayers.layers(of: stack, at: time, canvas: instruction.canvas, hidden: hidden, drawn: drawn, clipStyles: clipStyles)
        for layer in layers {
            if isCancelled() {
                return false
            }
            switch layer {
            case let .annotations(items):
                image = AnnotationFrame.apply(items, to: image, canvas: canvas, context: self.context, cache: self.overlays)
            case let .picture((layer, frame), clip, edge):
                firstFrame = firstFrame ?? frame
                let under = edge.wipe == nil ? image : CIImage.empty()
                let drawnClip = self.draw(layer, frame: frame, as: clip, edge: edge, at: time, over: under, canvasHeight: canvas.height)
                if let wipe = edge.wipe {
                    let extent = drawnClip.extent
                    let bounds = CGRect(x: extent.minX, y: canvas.height - extent.maxY, width: extent.width, height: extent.height)
                    image = wipe.crop(drawnClip, showing: bounds, canvasHeight: canvas.height).composited(over: image)
                } else {
                    image = drawnClip
                }
            }
        }
        if isCancelled() {
            return false
        }
        let shown = CGRect(x: instruction.output.minX, y: canvas.height - instruction.output.maxY, width: instruction.output.width, height: instruction.output.height)
        let framed = shown.origin == .zero ? image.cropped(to: shown) : image.cropped(to: shown).transformed(by: CGAffineTransform(translationX: -shown.minX, y: -shown.minY))
        self.context.render(framed, to: output, bounds: CGRect(origin: .zero, size: shown.size), colorSpace: nil)
        if let tags = firstFrame.flatMap({ CVBufferCopyAttachments($0, .shouldPropagate) }) {
            CVBufferSetAttachments(output, tags, .shouldPropagate)
        }
        return true
    }

    private func draw(
        _ layer: ClipLayer, frame: CVPixelBuffer, as clip: Clip, edge: EdgeState, at time: Double, over image: CIImage, canvasHeight: CGFloat
    ) -> CIImage {
        let source = CIImage(cvPixelBuffer: frame)
        var picture = source
        var placed = clip
        let fit = placed.size.width > 0 && placed.size.height > 0 ? min(layer.canvas.width / placed.size.width, layer.canvas.height / placed.size.height) : 0
        var geometry = LayerGeometry.transform(for: placed, canvas: layer.canvas)
        let sourceHeight = CGFloat(CVPixelBufferGetHeight(frame))
        if placed.crop != nil, placed.size.width > 0, placed.size.height > 0 {
            let kept = LayerGeometry.keptRect(of: placed)
            let flipSource = CGAffineTransform(scaleX: 1, y: -1).concatenating(CGAffineTransform(translationX: 0, y: sourceHeight))
            let flipUpright = CGAffineTransform(scaleX: 1, y: -1).concatenating(CGAffineTransform(translationX: 0, y: placed.size.height))
            let cut = CGRect(x: kept.minX, y: placed.size.height - kept.maxY, width: kept.width, height: kept.height)
            picture = picture.transformed(by: flipSource.concatenating(layer.orientation).concatenating(flipUpright))
                .cropped(to: cut)
                .transformed(by: CGAffineTransform(translationX: -cut.minX, y: -cut.minY))
            geometry = LayerGeometry.keptTransform(for: placed, canvas: layer.canvas)
            placed.size = kept.size
            picture = picture.transformed(by: LayerGeometry.imageTransform(orientation: .identity, geometry: geometry, sourceHeight: kept.height, canvasHeight: canvasHeight))
        } else {
            picture = picture.transformed(by: LayerGeometry.imageTransform(orientation: layer.orientation, geometry: geometry, sourceHeight: sourceHeight, canvasHeight: canvasHeight))
        }
        if placed.isStyled, placed.size.width > 0, placed.size.height > 0 {
            let placement = LayerGeometry.imageTransform(orientation: .identity, geometry: geometry, sourceHeight: placed.size.height, canvasHeight: canvasHeight)
            let lift = max(placed.animation.lift(at: time - placed.start), edge.lift)
            return ClipStyler.composite(
                picture, of: placed, frame: source, time: time - placed.start, placement: placement, fit: fit, lift: lift,
                over: image, shadows: shadows, edges: edges, context: context
            )
        }
        if placed.transform.opacity < 1 {
            picture = picture.applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(max(0, placed.transform.opacity)))])
        }
        return picture.composited(over: image)
    }
}

final class ProjectCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    private let drawer = ProjectFrameDrawer()
    private let queue = DispatchQueue(label: "Shot.compositor", attributes: .concurrent)
    private let cancels = Mutex(0)
    private let drawing = DispatchGroup()
    let requests = RequestLog()

    var sourcePixelBufferAttributes: [String: any Sendable]? { ProjectFrameDrawer.pixelFormat }
    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] { ProjectFrameDrawer.pixelFormat }

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {}

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        let asked = cancels.withLock { $0 }
        let time = request.compositionTime.seconds
        requests.record(.started(time))
        drawing.enter()
        queue.async {
            defer { self.drawing.leave() }
            func cancelled() -> Bool {
                guard self.cancels.withLock({ $0 }) != asked else {
                    return false
                }
                request.finishCancelledRequest()
                self.requests.record(.cancelled(time))
                return true
            }
            guard let instruction = request.videoCompositionInstruction as? ProjectInstruction, let output = request.renderContext.newPixelBuffer() else {
                request.finish(with: CocoaError(.fileReadUnknown))
                self.requests.record(.failed(time))
                return
            }
            guard self.drawer.draw(instruction, at: time, into: output, isCancelled: cancelled, frame: { request.sourceFrame(byTrackID: $0.trackID) }) else {
                return
            }
            request.finish(withComposedVideoFrame: output)
            self.requests.record(.finished(time))
        }
    }

    func cancelAllPendingVideoCompositionRequests() {
        cancels.withLock { $0 += 1 }
        drawing.wait()
        requests.record(.cancelAll)
    }
}
