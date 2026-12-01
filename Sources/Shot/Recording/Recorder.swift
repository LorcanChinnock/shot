import AppKit
import AVFoundation
import Observation
import os
import ScreenCaptureKit
import ShotCore

private let log = Logger.shot("recording")

@MainActor
@Observable
final class RecordingSessionModel {
    var isPaused = false
    var cameraOn = false
    var cameraAvailable = true
    var microphoneOn = false
    private(set) var microphoneMuted = false
    let meter = AudioMeter()
    private(set) var timeline = RecordingTimeline()
    private(set) var seconds = 0
    @ObservationIgnored var onSecond: ((Int?) -> Void)?
    @ObservationIgnored private var clock: Task<Void, Never>?

    func elapsed(at date: Date) -> TimeInterval {
        timeline.elapsed(at: date)
    }

    func run() {
        timeline.run(at: Date())
        tick()
    }

    func hold() {
        timeline.hold(at: Date())
        tick()
    }

    func startClock() {
        guard clock == nil else {
            return
        }
        clock = Task { [weak self] in
            while let wait = self.map({ RecordingClock.untilNextSecond($0.elapsed(at: Date())) }) {
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else {
                    return
                }
                self?.tick()
            }
        }
        tick(force: true)
    }

    func stopClock() {
        clock?.cancel()
        clock = nil
        onSecond?(nil)
    }

    private func tick(force: Bool = false) {
        let now = RecordingClock.seconds(elapsed(at: Date()))
        guard clock != nil, now != seconds || force else {
            return
        }
        seconds = now
        onSecond?(now)
    }

    func toggleMute() {
        timeline.toggleMute(at: Date())
        microphoneMuted = timeline.isMuted
    }

    func endMute() {
        timeline.endMute(at: Date())
    }
}

@MainActor
final class Recorder: NSObject {
    enum Phase {
        case idle, recording, paused, finishing
    }

    var onFinish: ((URL) -> Void)?
    var onError: ((Error) -> Void)?
    var onStopRequested: ((Bool) -> Void)?
    var onPhaseChange: ((Phase) -> Void)?
    var onSecond: ((Int?) -> Void)?

    private(set) var phase: Phase = .idle {
        didSet { onPhaseChange?(phase) }
    }

    var isRecording: Bool { phase == .recording || phase == .paused }
    var hasMicrophone: Bool { isRecording && session?.microphone == true }
    var isMicrophoneMuted: Bool { model.microphoneMuted }
    var canToggleCamera: Bool { isRecording && session?.windowID == nil }
    var isCameraOn: Bool { model.cameraOn }

    var outputURL: URL? { session?.finalURL }

    var elapsed: TimeInterval { model.elapsed(at: Date()) }

    struct Options {
        let camera: Bool
        let microphone: Bool
        let showsCursor: Bool
        let systemAudio: Bool
        let fps: Int
        let windowID: CGWindowID?
        let pageInsets: PageInsets?
    }

    private struct Session {
        let id = UUID()
        let screen: NSScreen
        let region: CGRect
        let windowID: CGWindowID?
        let pageInsets: PageInsets?
        let microphone: Bool
        let showsCursor: Bool
        let showsClicks: Bool
        var drawsClicks: Bool { showsClicks && ClickRing.drawnByShot(recordsWindow: windowID != nil) }
        let microphoneID: String?
        let fps: Int
        let systemAudio: Bool
        let finalURL: URL
        var outputPixels: CGSize?
    }

    private var session: Session?
    private var segments = RecordingSegments()
    private var stream: SCStream?
    private var streamConfig: SCStreamConfiguration?
    private var windowTracker: Task<Void, Never>?
    private var recordingOutput: SCRecordingOutput?
    private var segmentFinished: CheckedContinuation<Void, Never>?
    private var segmentTimeout: Task<Void, Never>?
    private var finishing: Task<Void, Never>?
    private var starting: Task<Void, Error>?
    private var border: RecordingBorderPanel?
    private var clickRings: ClickRings?
    private var clickLog: ClickLog?
    private var recordedClicks: [RecordedClick] = []
    private var controls: NSPanel?
    private var sampleSink = SampleSink(meter: AudioMeter())
    private var model = RecordingSessionModel()
    private var microphoneFailureShown = false

    nonisolated static var segmentsFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Shot/segments")
    }

    func start(screen: NSScreen, region: CGRect, options: Options) async throws {
        let prefs = Preferences()
        var microphone = options.microphone
        if microphone, !(await AVCaptureDevice.requestAccess(for: .audio)) {
            microphone = false
            Toast.error("Recording without the microphone. Turn it on in System Settings › Privacy & Security › Microphone.")
        }
        let camera = options.camera && options.windowID == nil
        CameraBubble.shared.showsHandle = false
        if camera, !CameraBubble.shared.isVisible {
            await CameraBubble.shared.showFromPreferences(in: region)
        } else if !camera {
            CameraBubble.shared.hide()
        }
        let folder = prefs.captureFolder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let finalURL = FileNaming.uniqueURL(in: folder, date: Date(), pathExtension: "mp4", prefix: prefs.filePrefix)
        let microphoneID = CaptureDevices.device(id: prefs.microphoneDeviceID, for: .audio)?.uniqueID
        session = Session(screen: screen, region: region, windowID: options.windowID, pageInsets: options.pageInsets, microphone: microphone, showsCursor: options.showsCursor, showsClicks: prefs.recordShowsClicks, microphoneID: microphoneID, fps: RecordingFrameRate.effective(setting: options.fps, displayRate: screen.maximumFramesPerSecond), systemAudio: options.systemAudio, finalURL: finalURL)
        segments = RecordingSegments()
        recordedClicks = []
        microphoneFailureShown = false
        model = RecordingSessionModel()
        model.cameraOn = CameraBubble.shared.isVisible
        model.cameraAvailable = options.windowID == nil
        model.microphoneOn = microphone
        showPanels(screen: screen, region: region, border: prefs.showRecordingBorder, clicks: session?.drawsClicks ?? false)
        do {
            try await startSegment()
        } catch {
            hidePanels()
            CameraBubble.shared.hide()
            session = nil
            throw error
        }
        trackWindow()
        model.run()
        phase = .recording
    }

    func pause() async {
        guard phase == .recording else {
            return
        }
        phase = .paused
        model.isPaused = true
        model.hold()
        border?.setStyle(.paused)
        await finishSegment()
        model.meter.reset()
        log.notice("Recording paused after \(self.segments.videos.count) segments")
    }

    func resume() async {
        guard phase == .paused, starting == nil else {
            return
        }
        await finishing?.value
        guard phase == .paused, starting == nil else {
            return
        }
        let task = Task { try await self.startSegment() }
        starting = task
        defer {
            if starting == task {
                starting = nil
            }
        }
        do {
            try await task.value
            guard phase == .paused else {
                return
            }
            phase = .recording
            model.isPaused = false
            model.run()
            border?.setStyle(.recording)
            log.notice("Recording resumed")
        } catch is CancellationError {
            log.notice("Resume abandoned; the recording ended while its segment started")
        } catch {
            failed(error)
        }
    }

    func togglePause() async {
        if phase == .paused {
            await resume()
        } else {
            await pause()
        }
    }

    func stop(discard: Bool = false) async {
        guard isRecording else {
            return
        }
        phase = .finishing
        model.endMute()
        hidePanels()
        _ = try? await starting?.value
        await finishSegment()
        CameraBubble.shared.hide()
        await complete(discard: discard)
    }

    private func complete(discard: Bool) async {
        reportAudio(await sampleSink.finish())
        let parts = segments.videos
        let audio = segments.joinableAudio
        let finalURL = session?.finalURL
        let muted = model.timeline.mutes
        let clicks = recordedClicks
        recordedClicks = []
        segments = RecordingSegments()
        session = nil
        phase = .idle
        if discard {
            let pending = PendingAction(
                commit: {
                    for url in parts + audio.flatMap(\.files) {
                        try? FileManager.default.removeItem(at: url)
                    }
                    log.notice("Recording discarded")
                },
                undo: { [weak self] in
                    log.notice("Discard undone")
                    Task { await self?.join(parts, audio: audio, to: finalURL, muting: muted, clicks: clicks) }
                }
            )
            Toast.show("Recording discarded", duration: .seconds(5), undoable: pending)
            return
        }
        await join(parts, audio: audio, to: finalURL, muting: muted, clicks: clicks)
    }

    @discardableResult
    private func join(_ parts: [URL], audio: [VideoConcatenator.SegmentAudio], to finalURL: URL?, muting muted: CutList, clicks: [RecordedClick]) async -> Bool {
        guard let finalURL, !parts.isEmpty else {
            return false
        }
        do {
            try await VideoConcatenator.concatenate(parts, audio: audio, to: finalURL, muting: muted)
            do {
                try RecordedClicks(clicks: clicks).write(for: finalURL)
            } catch {
                log.error("Saving the clicks failed: \(error.localizedDescription, privacy: .public)")
            }
            let size = (try? FileManager.default.attributesOfItem(atPath: finalURL.path)[.size] as? Int) ?? 0
            log.notice("Recording finished: \(finalURL.path), \(parts.count) segments, \(size) bytes")
            onFinish?(finalURL)
            return true
        } catch {
            log.error("Joining segments failed: \(error.localizedDescription, privacy: .public)")
            if let kept = await Self.keepAsIs(parts, date: Date()) {
                log.notice("Kept the segments as \(kept.count) files in \(kept[0].deletingLastPathComponent().path, privacy: .public)")
                Toast.show("Couldn't join the recording. Its parts are saved in your save folder.", duration: .seconds(8), reveal: kept[0])
            } else {
                log.error("Couldn't keep the segments; they stay in \(parts.first?.deletingLastPathComponent().path ?? "", privacy: .public)")
                onError?(error)
            }
            return false
        }
    }

    func toggleMute() {
        guard isRecording, session?.microphone == true else {
            return
        }
        model.toggleMute()
        log.notice("Microphone \(self.model.microphoneMuted ? "muted" : "unmuted")")
    }

    func toggleCamera() async {
        guard let session, session.windowID == nil else {
            return
        }
        let wasVisible = CameraBubble.shared.isVisible
        if wasVisible {
            CameraBubble.shared.hide()
        } else {
            await CameraBubble.shared.showFromPreferences(in: session.region)
        }
        model.cameraOn = CameraBubble.shared.isVisible
        guard await refreshFilter() else {
            if wasVisible {
                await CameraBubble.shared.showFromPreferences(in: session.region)
            } else {
                CameraBubble.shared.hide()
            }
            model.cameraOn = CameraBubble.shared.isVisible
            Toast.error(wasVisible ? "Couldn't hide the camera bubble in the recording" : "Couldn't show the camera bubble in the recording")
            return
        }
    }

    private func refreshFilter() async -> Bool {
        guard phase == .recording, let stream, let session else {
            return true
        }
        do {
            try await stream.updateContentFilter(try await makeFilter(session))
            return true
        } catch {
            log.error("updateContentFilter failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    private func applyWindowGeometry(to config: SCStreamConfiguration, windowSize: CGSize, pageInsets: PageInsets?, output: CGSize) {
        let window = CGRect(origin: .zero, size: windowSize)
        let source = pageInsets?.page(in: window) ?? window
        config.sourceRect = source
        config.destinationRect = AspectFit.rect(for: source.size, in: output)
    }

    private func trackWindow() {
        guard let windowID = session?.windowID else {
            return
        }
        windowTracker = Task { [weak self] in
            var last: CGRect?
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let frame = Self.frame(ofWindow: windowID), frame != last else {
                    continue
                }
                last = frame
                self?.windowChanged(to: frame)
            }
        }
    }

    private func windowChanged(to frame: CGRect) {
        guard let session else {
            return
        }
        let page = session.pageInsets?.page(in: frame) ?? frame
        border?.setRegion(Geometry.flip(page, primaryHeight: NSScreen.screens.first?.frame.height ?? 0))
        guard let stream, let streamConfig, let output = session.outputPixels else {
            return
        }
        applyWindowGeometry(to: streamConfig, windowSize: frame.size, pageInsets: session.pageInsets, output: output)
        Task {
            do {
                try await stream.updateConfiguration(streamConfig)
            } catch {
                log.error("Following the window failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func clickPage(region: CGRect) -> ClickLog.Page? {
        guard let session, let windowID = session.windowID else {
            return ClickLog.Page(rect: region, outputSize: nil)
        }
        guard let frame = Self.frame(ofWindow: windowID), let output = session.outputPixels else {
            return nil
        }
        let page = session.pageInsets?.page(in: frame) ?? frame
        return ClickLog.Page(rect: Geometry.flip(page, primaryHeight: NSScreen.screens.first?.frame.height ?? 0), outputSize: output)
    }

    private nonisolated static func frame(ofWindow id: CGWindowID) -> CGRect? {
        let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]]
        guard let bounds = list?.first?[kCGWindowBounds as String] as? NSDictionary else {
            return nil
        }
        return CGRect(dictionaryRepresentation: bounds)
    }

    private static let clickRingListingAttempts = 10
    private static let clickRingListingInterval: Duration = .milliseconds(30)

    private func shareableContentListingClickRings() async throws -> SCShareableContent {
        var content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        var attempts = 0
        while let rings = clickRings, !content.windows.contains(where: { $0.windowID == rings.windowID }), attempts < Self.clickRingListingAttempts {
            attempts += 1
            try await Task.sleep(for: Self.clickRingListingInterval)
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        }
        return content
    }

    private func makeFilter(_ session: Session) async throws -> SCContentFilter {
        let content = try await shareableContentListingClickRings()
        if let windowID = session.windowID {
            guard let window = content.windows.first(where: { $0.windowID == windowID }) else {
                throw CaptureError.windowNotFound
            }
            return SCContentFilter(desktopIndependentWindow: window)
        }
        guard let display = content.displays.first(where: { $0.displayID == session.screen.displayID }) else {
            throw CaptureError.displayNotFound
        }
        let ownApps = content.applications.filter { $0.bundleIdentifier == Bundle.main.bundleIdentifier }
        let cameraWindows = content.windows.filter { $0.windowID == CameraBubble.shared.windowID }
        let mainWindows = content.windows.filter { ShotWindows.capturable.contains($0.windowID) }
        let clickWindows = clickRings.map { rings in content.windows.filter { $0.windowID == rings.windowID } } ?? []
        if clickRings != nil, clickWindows.isEmpty {
            log.error("Click ring window not found in shareable content")
        }
        if CameraBubble.shared.isVisible, cameraWindows.isEmpty {
            log.error("Camera bubble window not found in shareable content")
        }
        return SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: cameraWindows + mainWindows + clickWindows)
    }

    private func startSegment() async throws {
        guard let session else {
            return
        }
        let filter = try await makeFilter(session)
        guard self.session?.id == session.id else {
            throw CancellationError()
        }
        let config = SCStreamConfiguration()
        if session.windowID != nil {
            let scale = CGFloat(filter.pointPixelScale)
            let window = CGRect(origin: .zero, size: filter.contentRect.size)
            let output = self.session?.outputPixels ?? CGSize(
                width: Geometry.evenFloor((session.pageInsets?.page(in: window) ?? window).width * scale),
                height: Geometry.evenFloor((session.pageInsets?.page(in: window) ?? window).height * scale)
            )
            self.session?.outputPixels = output
            config.width = Int(output.width)
            config.height = Int(output.height)
            applyWindowGeometry(to: config, windowSize: window.size, pageInsets: session.pageInsets, output: output)
        } else {
            let scale = session.screen.backingScaleFactor
            let local = Geometry.displayLocalTopLeft(session.region, screenFrame: session.screen.frame)
            config.sourceRect = local
            config.width = Geometry.evenFloor(local.width * scale)
            config.height = Geometry.evenFloor(local.height * scale)
        }
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(session.fps))
        config.showsCursor = session.showsCursor
        config.showMouseClicks = session.showsClicks && !session.drawsClicks
        config.captureMicrophone = session.microphone
        config.microphoneCaptureDeviceID = session.microphoneID
        config.capturesAudio = session.systemAudio
        config.excludesCurrentProcessAudio = true

        let folder = Self.segmentsFolder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let id = UUID().uuidString
        let (url, audio) = RecordingSegments.files(in: folder, id: id, microphone: session.microphone, systemAudio: session.systemAudio)
        let sink = SampleSink(meter: model.meter, audio: audio)
        let outputConfig = SCRecordingOutputConfiguration()
        outputConfig.outputURL = url
        outputConfig.outputFileType = .mp4
        outputConfig.videoCodecType = RecordingFrameRate.usesHEVC(fps: session.fps) ? .hevc : .h264

        streamConfig = config
        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        try stream.addStreamOutput(sink, type: .screen, sampleHandlerQueue: sink.queue)
        if session.microphone {
            try stream.addStreamOutput(sink, type: .microphone, sampleHandlerQueue: sink.queue)
        }
        if audio != nil {
            try stream.addStreamOutput(sink, type: .audio, sampleHandlerQueue: sink.queue)
        }
        let output = SCRecordingOutput(configuration: outputConfig, delegate: self)
        try stream.addRecordingOutput(output)
        try await stream.startCapture()
        guard self.session?.id == session.id else {
            try? await stream.stopCapture()
            _ = await sink.finish()
            for file in [url] + (audio?.files ?? []) {
                try? FileManager.default.removeItem(at: file)
            }
            throw CancellationError()
        }
        sampleSink = sink
        self.stream = stream
        recordingOutput = output
        segments.append(url, audio: audio)
        log.notice("Segment \(self.segments.videos.count) started: \(config.width)x\(config.height) at \(session.fps) fps, mic \(session.microphone), system audio \(session.systemAudio), camera \(CameraBubble.shared.isVisible)")
    }

    private func reportAudio(_ failures: SampleSink.Failures) {
        if let message = failures.system {
            log.error("System audio file failed: \(message, privacy: .public)")
        }
        if let message = failures.microphone {
            log.error("Microphone file failed: \(message, privacy: .public)")
            if !microphoneFailureShown {
                microphoneFailureShown = true
                Toast.error("The microphone couldn't be recorded: \(message)")
            }
        }
    }

    private func finishSegment() async {
        if let stream {
            self.stream = nil
            recordingOutput = nil
            let sink = sampleSink
            finishing = Task {
                await stopCapture(stream)
                reportAudio(await sink.finish())
            }
        }
        await finishing?.value
        finishing = nil
    }

    private func stopCapture(_ stream: SCStream) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            segmentFinished = continuation
            segmentTimeout = Task {
                guard (try? await Task.sleep(for: .seconds(5))) != nil, self.segmentFinished != nil else {
                    return
                }
                log.error("No finish callback 5 s after stop; using the segment as is")
                self.resolveSegment()
            }
            Task {
                do {
                    try await stream.stopCapture()
                } catch {
                    log.error("stopCapture failed: \(error.localizedDescription, privacy: .public)")
                    self.resolveSegment()
                }
            }
        }
    }

    private func resolveSegment() {
        segmentTimeout?.cancel()
        segmentTimeout = nil
        segmentFinished?.resume()
        segmentFinished = nil
    }

    private func showPanels(screen: NSScreen, region: CGRect, border showsBorder: Bool, clicks drawsClicks: Bool) {
        if showsBorder {
            let border = RecordingBorderPanel(region: region, style: .recording)
            border.orderFrontRegardless()
            self.border = border
        }
        if drawsClicks {
            let rings = ClickRings(region: region) { [weak self] in self?.phase == .recording }
            rings.start()
            clickRings = rings
        }
        let actions = RecordingControlPanel.Actions(
            togglePause: { [weak self] in Task { await self?.togglePause() } },
            toggleMute: { [weak self] in self?.toggleMute() },
            toggleCamera: { [weak self] in Task { await self?.toggleCamera() } },
            stop: { [weak self] discard in self?.onStopRequested?(discard) }
        )
        let clickLog = ClickLog(
            elapsed: { [weak self] in self?.phase == .recording ? self?.model.elapsed(at: Date()) : nil },
            page: { [weak self] in self?.clickPage(region: region) }
        )
        clickLog.start()
        self.clickLog = clickLog
        let controls = RecordingControlPanel(region: region, screen: screen, model: model, actions: actions)
        controls.orderFrontRegardless()
        self.controls = controls
        model.onSecond = { [weak self] seconds in self?.onSecond?(seconds) }
        model.startClock()
    }

    private func hidePanels() {
        windowTracker?.cancel()
        windowTracker = nil
        model.stopClock()
        border?.orderOut(nil)
        border = nil
        clickRings?.stop()
        clickRings = nil
        recordedClicks = clickLog?.stop() ?? []
        clickLog = nil
        controls?.orderOut(nil)
        controls = nil
    }

    private func keepOrDrop(_ video: URL, audio: VideoConcatenator.SegmentAudio?) async {
        if await Self.isPlayable(video) {
            segments.append(video, audio: audio)
            log.notice("Kept the segment whose recording failed")
        } else {
            for url in [video] + (audio?.files ?? []) {
                try? FileManager.default.removeItem(at: url)
            }
            log.notice("Left out the segment whose recording failed")
        }
    }

    private func failed(_ error: Error, output: ObjectIdentifier? = nil) {
        guard isRecording else {
            return
        }
        log.error("Recording failed: \(error.localizedDescription, privacy: .public)")
        phase = .finishing
        model.endMute()
        hidePanels()
        let stopping = stream
        var truncated: (video: URL, audio: VideoConcatenator.SegmentAudio?)?
        if let output, output == recordingOutput.map(ObjectIdentifier.init), let failed = segments.removeLast() {
            truncated = failed
        }
        stream = nil
        recordingOutput = nil
        resolveSegment()
        CameraBubble.shared.hide()
        onError?(error)
        Task {
            try? await stopping?.stopCapture()
            if let truncated {
                await keepOrDrop(truncated.video, audio: truncated.audio)
            }
            await complete(discard: false)
        }
    }
}

extension Recorder: SCStreamDelegate, SCRecordingOutputDelegate {
    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in self.failed(error) }
    }

    nonisolated func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        log.notice("Recording output started")
    }

    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        let output = ObjectIdentifier(recordingOutput)
        Task { @MainActor in self.failed(error, output: output) }
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in self.resolveSegment() }
    }
}

private final class SampleSink: NSObject, SCStreamOutput, @unchecked Sendable {
    let queue = DispatchQueue(label: "Shot.samples")
    private let meter: AudioMeter
    private let system: AudioFileWriter?
    private let microphone: AudioFileWriter?
    private var reported = false

    init(meter: AudioMeter, audio: VideoConcatenator.SegmentAudio? = nil) {
        self.meter = meter
        system = audio.map { AudioFileWriter(url: $0.system) }
        microphone = audio.map { AudioFileWriter(url: $0.microphone) }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        switch type {
        case .screen:
            guard system != nil, Self.isComplete(sampleBuffer) else {
                return
            }
            system?.start(at: sampleBuffer.presentationTimeStamp)
            microphone?.start(at: sampleBuffer.presentationTimeStamp)
        case .audio:
            system?.append(sampleBuffer)
        case .microphone:
            meter.measure(sampleBuffer)
            microphone?.append(sampleBuffer)
        @unknown default:
            break
        }
    }

    struct Failures: Sendable {
        var system: String?
        var microphone: String?
    }

    func finish() async -> Failures {
        await system?.finish()
        await microphone?.finish()
        let first = queue.sync {
            defer { reported = true }
            return !reported
        }
        return first ? Failures(system: system?.failure?.localizedDescription, microphone: microphone?.failure?.localizedDescription) : Failures()
    }

    private static func isComplete(_ frame: CMSampleBuffer) -> Bool {
        let attachments = CMSampleBufferGetSampleAttachmentsArray(frame, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]]
        return attachments?.first?[.status] as? Int == SCFrameStatus.complete.rawValue
    }
}
