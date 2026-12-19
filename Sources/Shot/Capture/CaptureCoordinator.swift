import AppKit
import AVFoundation
import os
import ShotCore
import UniformTypeIdentifiers

private let log = Logger.shot("capture")

@MainActor
final class CaptureCoordinator {
    let state: AppState
    private var busy = false
    private let recorder = Recorder()
    private var setup: RecordingSetupController?
    private var recordingRegion = CGRect.zero
    private var gifExports: [URL: Task<Void, Never>] = [:]
    private var scrolling: ScrollingCaptureController?
    private var captureInterval: OSSignpostIntervalState?
    private var newCaptures: [URL] = []
    init(state: AppState) {
        self.state = state
        recorder.onFinish = { [weak self] url in
            self?.recordingFinished(url)
        }
        recorder.onPhaseChange = { [weak self] phase in
            self?.state.isRecording = phase == .recording || phase == .paused
            self?.state.isPaused = phase == .paused
        }
        recorder.onSecond = { [weak self] seconds in
            self?.state.recordingSeconds = seconds
        }
        recorder.onStopRequested = { [weak self] discard in
            self?.stopRecording(discard: discard)
        }
        recorder.onError = { [weak self] error in
            self?.report(error)
        }
    }

    func perform(_ action: ShotAction, target: CaptureTarget? = nil) {
        log.notice("Action received: \(action.rawValue, privacy: .public)")
        if action.isRecording, recorder.isRecording {
            stopRecording(discard: false)
            return
        }
        if action.isRecording, let setup {
            setup.confirm()
            return
        }
        if action == .pickColor {
            Task { await pickColor() }
            return
        }
        if action == .copyPath {
            Task { await copyLatestPath() }
            return
        }
        if action == .screenshot, let scrolling {
            scrolling.finish()
            return
        }
        if action == .screenshot || action == .record, let overlay = SelectionOverlayController.current, overlay.offersKindSwitch,
           overlay.recording != action.isRecording {
            overlay.switchKind()
            return
        }
        guard !busy else {
            return
        }
        busy = true
        if action == .screenshot, target == .screen {
            captureInterval = Perf.signposter.beginInterval("Capture to clipboard", id: Perf.signposter.makeSignpostID())
        }
        Task {
            defer {
                busy = false
                endCaptureInterval("not copied")
            }
            do {
                switch action {
                case .screenshot where target == .screen:
                    try await captureFullscreen()
                case .screenshot, .record:
                    try await capture(action, target: target)
                case .pickColor, .copyPath:
                    break
                }
            } catch {
                report(error)
            }
        }
    }

    func captureAfterCountdown(seconds: Int) {
        guard !busy else {
            return
        }
        busy = true
        Task {
            defer { busy = false }
            let screen = NSScreen.underPointer ?? NSScreen.screens[0]
            guard await ScreenshotCountdown(onTick: { [state] in state.countdown = $0 }).run(seconds: seconds, on: screen) else {
                return
            }
            do {
                try await captureFullscreen()
            } catch {
                report(error)
            }
        }
    }

    private func copyLatestPath() async {
        let prefs = Preferences()
        let folder = prefs.saveAfterCapture ? prefs.saveFolder : prefs.captureFolder, subfolders = prefs.saveAfterCapture
        let latest = await Task.detached {
            Gallery.latest(in: Gallery.items(in: folder, subfolders: subfolders))?.url
        }.value
        guard let latest else {
            Toast.show("No captures in \(folder.lastPathComponent) yet")
            return
        }
        Clipboard.copy(string: latest.path)
        Toast.done("Copied the path of \(latest.lastPathComponent)")
    }

    private func pickColor() async {
        guard let color = await ColorSampler.sample(for: .copy) else {
            return
        }
        Clipboard.copy(string: color.hex)
        Toast.done("Copied \(color.hex)")
    }

    func annotate(_ url: URL) {
        edit(EditorRoute(fileURL: url))
    }

    func edit(_ route: EditorRoute) {
        switch route {
        case let .image(url) where url.pathExtension.lowercased() == "gif" && VersionWriter.project(of: url, in: .app) != nil:
            log.notice("Video edit requested for a GIF with a project: \(url.path)")
            VideoEditorWindowController.open(url)
        case let .image(url):
            log.notice("Annotate requested: \(url.path)")
            EditorWindowController.open(url, newCaptureStyle: newCaptureStyle(opening: url))
        case let .video(url):
            log.notice("Video edit requested: \(url.path)")
            VideoEditorWindowController.open(url)
        }
    }

    private func captureFullscreen() async throws {
        guard let screen = NSScreen.underPointer else {
            throw CaptureError.displayNotFound
        }
        try await captureScreen(screen)
    }

    private func captureScreen(_ screen: NSScreen) async throws {
        let start = ContinuousClock.now
        guard let frozen = try await DisplayCapturer.captureAll(screens: [screen]).first else {
            throw CaptureError.displayNotFound
        }
        log.debug("Fullscreen capture took \(ContinuousClock.now - start, privacy: .public)")
        let visible = screen.fullCaptureFrame.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
        let pixels = Geometry.pixelRect(forViewRect: visible, viewHeight: frozen.frame.height, scale: frozen.scale)
        guard let image = frozen.image.cropping(to: pixels) else {
            throw CaptureError.encodingFailed
        }
        try await finish(image: image, scale: frozen.scale, from: screen.fullCaptureFrame, screenCorners: screen.fullCaptureCorners)
    }

    private func capture(_ action: ShotAction, target: CaptureTarget?) async throws {
        let remembering = target == nil
        var recording = action.isRecording
        var switchedTo: CaptureTarget?
        while true {
            let next: CaptureTarget?
            if recording {
                next = try await startRecording(
                    mode: switchedTo ?? target ?? Preferences().recordTarget, remembering: remembering, opensOverlayOnScreen: remembering || switchedTo != nil
                )
            } else {
                next = try await captureWithOverlay(target: switchedTo ?? target ?? Preferences().screenshotTarget, remembering: remembering)
            }
            guard let next else {
                return
            }
            switchedTo = next
            recording.toggle()
        }
    }

    private func captureWithOverlay(target: CaptureTarget, remembering: Bool) async throws -> CaptureTarget? {
        let start = ContinuousClock.now
        let windows = WindowCapturer.onScreenWindows()
        let frozen = try await DisplayCapturer.captureAll()
        log.debug("Freeze capture of \(frozen.count) displays took \(ContinuousClock.now - start, privacy: .public)")
        let displays = frozen.map { OverlayDisplay(frame: $0.frame, scale: $0.scale, image: $0.image) }
        let result = await SelectionOverlayController.select(
            displays: displays, target: target, offersDelay: true, offersScrolling: true, offersKindSwitch: !recorder.isRecording, windows: windows
        )
        if remembering {
            Preferences().screenshotTarget = result.target
        }
        if result.switchesKind {
            return result.target
        }
        guard let selection = result.selection else {
            return nil
        }
        if result.scrolling, let scroll = scrollRegion(of: selection, frozen: frozen) {
            try await captureScrolling(on: scroll.screen, region: scroll.region)
            return nil
        }
        if result.delay > 0 {
            try await captureAfterDelay(result.delay, selection: selection, frozen: frozen, windowShadow: result.windowShadow)
            return nil
        }
        let picked = try await picture(of: selection, frozen: frozen, windowShadow: result.windowShadow)
        try await finish(image: picked.image, scale: picked.scale, from: picked.frame, windowShadow: picked.windowShadow, screenCorners: picked.screenCorners)
        return nil
    }

    private func captureAfterDelay(_ seconds: Int, selection: OverlaySelection, frozen: [FrozenDisplay], windowShadow: Bool) async throws {
        let index: Int
        switch selection {
        case let .area(display, _, _), let .fullDisplay(display):
            index = display
        case let .window(info), let .page(info, _):
            index = frozen.firstIndex { $0.frame.intersects(Geometry.flip(info.frame, primaryHeight: NSScreen.screens.first?.frame.height ?? 0)) } ?? 0
        }
        let screen = NSScreen.screens.first { $0.frame == frozen[index].frame } ?? NSScreen.underPointer ?? NSScreen.screens[0]
        guard await ScreenshotCountdown(onTick: { [state] in state.countdown = $0 }).run(seconds: seconds, on: screen) else {
            return
        }
        switch selection {
        case let .area(_, rect, _):
            guard let fresh = try await DisplayCapturer.captureAll(screens: [screen]).first else {
                throw CaptureError.displayNotFound
            }
            let pixels = Geometry.pixelRect(forViewRect: rect, viewHeight: fresh.frame.height, scale: fresh.scale)
            guard let image = fresh.image.cropping(to: pixels) else {
                throw CaptureError.encodingFailed
            }
            try await finish(image: image, scale: fresh.scale, from: rect.offsetBy(dx: fresh.frame.minX, dy: fresh.frame.minY))
        case .window, .page:
            let picked = try await picture(of: selection, frozen: frozen, windowShadow: windowShadow)
            try await finish(image: picked.image, scale: picked.scale, from: picked.frame, windowShadow: picked.windowShadow, screenCorners: picked.screenCorners)
        case .fullDisplay:
            try await captureScreen(screen)
        }
    }

    private func picture(of selection: OverlaySelection, frozen: [FrozenDisplay], windowShadow: Bool) async throws -> (image: CGImage, scale: CGFloat, frame: CGRect, windowShadow: Bool, screenCorners: CornerRadii?) {
        switch selection {
        case let .area(index, rect, _):
            let display = frozen[index]
            let pixels = Geometry.pixelRect(forViewRect: rect, viewHeight: display.frame.height, scale: display.scale)
            guard let cropped = display.image.cropping(to: pixels) else {
                throw CaptureError.encodingFailed
            }
            return (cropped, display.scale, rect.offsetBy(dx: display.frame.minX, dy: display.frame.minY), false, nil)
        case let .window(info):
            let result = try await WindowCapturer.capture(windowID: info.windowID, includeShadow: windowShadow)
            return (result.image, result.scale, Geometry.flip(info.frame, primaryHeight: NSScreen.screens.first?.frame.height ?? 0), windowShadow, nil)
        case let .page(info, insets):
            let page = try await WindowCapturer.capturePage(of: info, insets: insets)
            return (page.image, page.scale, Geometry.flip(insets.page(in: info.frame), primaryHeight: NSScreen.screens.first?.frame.height ?? 0), false, nil)
        case let .fullDisplay(index):
            let display = frozen[index]
            guard let screen = NSScreen.screens.first(where: { $0.frame == display.frame }) else {
                return (display.image, display.scale, display.frame, false, nil)
            }
            let visible = screen.fullCaptureFrame.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
            let pixels = Geometry.pixelRect(forViewRect: visible, viewHeight: display.frame.height, scale: display.scale)
            guard let cropped = display.image.cropping(to: pixels) else {
                throw CaptureError.encodingFailed
            }
            return (cropped, display.scale, screen.fullCaptureFrame, false, screen.fullCaptureCorners)
        }
    }

    private func scrollRegion(of selection: OverlaySelection, frozen: [FrozenDisplay]) -> (screen: NSScreen, region: CGRect)? {
        switch selection {
        case let .area(index, rect, _):
            guard let screen = NSScreen.screens.first(where: { $0.frame == frozen[index].frame }) else {
                return nil
            }
            return (screen, rect.offsetBy(dx: screen.frame.minX, dy: screen.frame.minY))
        case let .window(info):
            return RecordingSetupController.region(of: info)
        case let .page(info, insets):
            return RecordingSetupController.region(of: info, insets: insets)
        case let .fullDisplay(index):
            guard let screen = NSScreen.screens.first(where: { $0.frame == frozen[index].frame }) else {
                return nil
            }
            return (screen, screen.fullCaptureFrame)
        }
    }

    private func captureScrolling(on screen: NSScreen, region: CGRect) async throws {
        let controller = ScrollingCaptureController(screen: screen, region: region)
        scrolling = controller
        defer { scrolling = nil }
        guard case let .finished(image, scale) = try await controller.run() else {
            return
        }
        try await finish(image: image, scale: scale, from: region)
    }

    func togglePause() {
        Task {
            await recorder.togglePause()
        }
    }

    var isRecording: Bool { recorder.isRecording }

    func finishRecording(within timeout: Duration) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.recorder.stop(discard: false) }
            group.addTask { try? await Task.sleep(for: timeout) }
            await group.next()
            group.cancelAll()
        }
    }

    func stopRecording(discard: Bool) {
        Task {
            await recorder.stop(discard: discard)
        }
    }

    var recordingHasMicrophone: Bool { recorder.hasMicrophone }
    var isMicrophoneMuted: Bool { recorder.isMicrophoneMuted }
    var canToggleRecordingCamera: Bool { recorder.canToggleCamera }
    var isRecordingCameraOn: Bool { recorder.isCameraOn }

    func toggleMute() {
        recorder.toggleMute()
    }

    func toggleCamera() {
        Task {
            await recorder.toggleCamera()
        }
    }

    private func startRecording(mode: CaptureTarget, remembering: Bool, opensOverlayOnScreen: Bool) async throws -> CaptureTarget? {
        let pick: RecordingSetupController.Pick
        switch await RecordingSetupController.pickRegion(mode: mode, remembering: remembering, opensOverlayOnScreen: opensOverlayOnScreen, offersKindSwitch: true) {
        case let .picked(picked):
            pick = picked
        case let .switchKind(target):
            return target
        case .cancelled:
            return nil
        }
        let prefs = Preferences()
        let start = RecordingStart.after(adjustBeforeRecording: prefs.adjustBeforeRecording, countdown: pick.delay, optionHeld: pick.optionHeld)
        let controller = RecordingSetupController(mode: pick.target, screen: pick.screen, region: pick.region, windowID: pick.windowID, pageInsets: pick.pageInsets, ratio: pick.ratio, devices: pick.devices, start: start) { [state] in
            state.countdown = $0
        }
        setup = controller
        let result = await controller.run()
        setup = nil
        guard case let .start(screen, region, options) = result else {
            return nil
        }
        recordingRegion = region
        try await recorder.start(screen: screen, region: region, options: options)
        return nil
    }

    private func recordingFinished(_ url: URL) {
        let prefs = Preferences()
        let plan = AfterCapture.plan(prefs: prefs, isVideo: true)
        if plan.copies {
            Clipboard.copy(fileURL: url)
        }
        switch plan.next {
        case .quickAccess:
            Task {
                let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 480, height: 480)
                let thumbnail = try? await generator.image(at: .zero).image
                QuickAccessController.shared.add(videoURL: url, thumbnail: thumbnail, copied: plan.copies)
            }
        case let .toast(message):
            Toast.done(message)
        case .editor:
            VideoEditorWindowController.open(url)
        case .nothing:
            break
        }
    }

    func exportGIF(_ videoURL: URL) {
        guard gifExports[videoURL] == nil else {
            Toast.error("That video's GIF is already exporting")
            return
        }
        let prefs = Preferences()
        let options = prefs.videoExportOptions
        let gifURL = FileNaming.uniqueURL(in: videoURL.deletingLastPathComponent(), date: Date(), pathExtension: "gif", prefix: prefs.filePrefix)
        let cancel: @MainActor @Sendable () -> Void = { [weak self] in self?.gifExports[videoURL]?.cancel() }
        Toast.show("Exporting GIF…", duration: nil, cancel: cancel)
        let progress = PercentProgress { [weak self] percent in
            Task { @MainActor in
                guard let export = self?.gifExports[videoURL], !export.isCancelled else {
                    return
                }
                Toast.progress("Exporting GIF…", fraction: Double(percent) / 100)
            }
        }
        gifExports[videoURL] = Task {
            defer { gifExports[videoURL] = nil }
            do {
                let result = try await GIFExporter.export(videoURL: videoURL, to: gifURL, fps: Double(options.gifFrameRate), maxWidth: options.gifMaxWidth, progress: progress.report)
                if result.truncated {
                    Toast.done("Saved \(gifURL.lastPathComponent) (first \(Int(GIFExporter.maxDuration)) s only).\(TemporaryCaptures.toastNote(for: gifURL))", duration: .seconds(3))
                } else {
                    Toast.done("Saved \(gifURL.lastPathComponent).\(TemporaryCaptures.toastNote(for: gifURL))", duration: .seconds(3))
                }
            } catch where Task.isCancelled {
                try? FileManager.default.removeItem(at: gifURL)
                Toast.show("Export cancelled")
            } catch {
                try? FileManager.default.removeItem(at: gifURL)
                Toast.error("Couldn't export the GIF: \(error.localizedDescription)")
            }
        }
    }

    func finish(image original: CGImage, scale originalScale: CGFloat, from frame: CGRect, windowShadow: Bool = false, screenCorners: CornerRadii? = nil) async throws {
        let prefs = Preferences()
        if prefs.playSound {
            Sound.capture()
        }
        let plan = AfterCapture.plan(prefs: prefs, isVideo: false)
        let copies = plan.copies
        let encoded = try await encode(original, scale: originalScale, windowShadow: windowShadow, clipboard: copies, prefs: prefs)
        let image = encoded.image
        let scale = encoded.scale
        let format = prefs.imageFormat
        if copies, let png = encoded.png {
            Clipboard.copy(png: png)
            endCaptureInterval("copied")
        }
        if plan.next != .editor {
            playSnap(over: frame, capture: original, scale: originalScale, screenCorners: screenCorners)
        }
        var savedURL: URL?
        var thumbnail: CGImage?
        if plan.writesFile {
            let saved = try await write(encoded.file, prefs: prefs, thumbnail: plan.next == .quickAccess)
            savedURL = saved.url
            thumbnail = saved.thumbnail
            newCaptures = Array((newCaptures + [saved.url]).suffix(QuickAccessController.maxCards))
        }
        var card: URL?
        switch plan.next {
        case .editor:
            let editor = savedURL.flatMap { EditorWindowController.open($0, newCaptureStyle: newCaptureStyle(opening: $0)) }
            playSnap(over: frame, capture: original, scale: originalScale, screenCorners: screenCorners, beneath: editor)
        case .quickAccess:
            if let savedURL {
                let size = NSSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
                QuickAccessController.shared.add(fileURL: savedURL, thumbnail: thumbnail ?? image, size: size, copied: copies)
                card = savedURL
            }
        case let .toast(message):
            Toast.done(message, drawsTick: false)
        case .nothing:
            break
        }
        if let newCaptureStyle = prefs.newCaptureStyle, copies || card != nil {
            style(
                image, scale: scale, with: newCaptureStyle, background: EditorDocument.defaultBackground(for: format), windowShadow: windowShadow,
                copy: copies, card: card
            )
        }
        WelcomeWindow.captureFinished()
    }

    private func playSnap(over frame: CGRect, capture: CGImage, scale: CGFloat, screenCorners: CornerRadii?, beneath cover: NSWindow? = nil) {
        let picture = SendableImage(capture)
        Task {
            let corners: CornerRadii
            if let screenCorners {
                corners = screenCorners
            } else {
                corners = await Task.detached { CornerRadii.measured(in: picture.image, scale: scale) }.value
            }
            ViewfinderSnap.play(over: frame, corners: corners, beneath: cover)
        }
    }

    private struct EncodedCapture {
        let file: Data
        let png: Data?
        let image: CGImage
        let scale: CGFloat
    }

    private func encode(
        _ original: CGImage, scale originalScale: CGFloat, windowShadow: Bool, clipboard copies: Bool, prefs: Preferences
    ) async throws -> EncodedCapture {
        let downscale = prefs.downscaleRetina && originalScale > 1
        let format = prefs.imageFormat
        let sendable = SendableImage(original)
        let encoded = await Task.detached { () -> (file: Data?, png: Data?, image: SendableImage) in
            let image = downscale ? ImageCodec.downscaled(sendable.image, scale: originalScale) : sendable.image
            let scale = downscale ? 1 : originalScale
            let file = ImageCodec.data(from: image, scale: scale, format: format, windowShadow: windowShadow)
            let png = format == .png ? file : copies ? ImageCodec.data(from: image, scale: scale) : nil
            return (file, png, SendableImage(image))
        }.value
        guard let file = encoded.file, !copies || encoded.png != nil else {
            throw CaptureError.encodingFailed
        }
        return EncodedCapture(file: file, png: encoded.png, image: encoded.image.image, scale: downscale ? 1 : originalScale)
    }

    private func write(_ data: Data, prefs: Preferences, thumbnail showsCard: Bool) async throws -> (url: URL, thumbnail: CGImage?) {
        let folder = prefs.captureFolder
        let fileExtension = prefs.imageFormat.fileExtension, prefix = prefs.filePrefix
        let (url, thumbnail) = try await Task.detached { () throws -> (URL, SendableImage?) in
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: folder.appendingPathComponent(UUID().uuidString), options: [.atomic, .withoutOverwriting])
            let url = try FileNaming.writeNew(data, in: folder) {
                FileNaming.uniqueURL(in: folder, date: Date(), pathExtension: fileExtension, prefix: prefix)
            }
            return (url, showsCard ? ImageCodec.thumbnail(from: data, maxPixelSize: 480).map(SendableImage.init) : nil)
        }.value
        log.notice("Saved \(url.path)")
        return (url, thumbnail?.image)
    }

    private func newCaptureStyle(opening url: URL) -> CopiedStyle? {
        guard let index = newCaptures.firstIndex(of: url) else {
            return nil
        }
        newCaptures.remove(at: index)
        return Preferences().newCaptureStyle
    }

    private func style(_ image: CGImage, scale: CGFloat, with style: CopiedStyle, background: RGBA?, windowShadow: Bool, copy: Bool, card: URL?) {
        let copied = NSPasteboard.general.changeCount
        let source = SendableImage(image)
        Task {
            let start = ContinuousClock.now
            let desktop = style.canvas?.fill == .desktop ? await DesktopPicture.current().map(SendableImage.init) : nil
            let styled = await Task.detached { () -> (png: Data, thumbnail: SendableImage?, size: CGSize)? in
                guard let styled = style.styledCapture(source.image, scale: scale, background: background, windowShadow: windowShadow, desktopPicture: desktop?.image),
                      let png = ImageCodec.data(from: styled, scale: scale)
                else {
                    return nil
                }
                let size = CGSize(width: CGFloat(styled.width) / scale, height: CGFloat(styled.height) / scale)
                return (png, ImageCodec.thumbnail(from: png, maxPixelSize: 480).map(SendableImage.init), size)
            }.value
            guard let styled else {
                return
            }
            if copy, NSPasteboard.general.changeCount == copied {
                Clipboard.copy(png: styled.png)
            }
            if let card, let thumbnail = styled.thumbnail {
                await QuickAccessController.shared.setStyled(styled.png, thumbnail: thumbnail.image, size: styled.size, of: card)
            }
            log.debug("Styled capture took \(ContinuousClock.now - start, privacy: .public)")
        }
    }

    private func endCaptureInterval(_ outcome: StaticString) {
        if let captureInterval {
            Perf.signposter.endInterval("Capture to clipboard", captureInterval, "\(String(describing: outcome), privacy: .public)")
            self.captureInterval = nil
        }
    }

    func report(_ error: Error) {
        log.error("Action failed: \(error.localizedDescription, privacy: .public)")
        if !Permissions.hasScreenCapture {
            WelcomeWindow.showIfNeeded()
        }
        Toast.error(error.localizedDescription)
    }
}
