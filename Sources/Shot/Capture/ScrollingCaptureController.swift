import AppKit
import os
import ScreenCaptureKit
import ShotCore
import SwiftUI

private let log = Logger.shot("scrolling")

@MainActor
@Observable
final class ScrollCaptureModel {
    var status: ScrollCaptureStatus = .ready
    var size = CGSize.zero
    var viewport = CGRect.zero
    var preview: CGImage?
    var framesKept = 0
    var hasStickyHeader = false
    var frontier = ScrollFrontier.bottom
}

@MainActor
final class ScrollingCaptureController: NSObject {
    enum Result: @unchecked Sendable {
        case finished(image: CGImage, scale: CGFloat)
        case cancelled
    }

    private let screen: NSScreen
    private let region: CGRect
    private let scale: Int
    private let model = ScrollCaptureModel()
    private var border: RecordingBorderPanel?
    private var panel: ScrollCapturePanel?
    private var stream: SCStream?
    private var sink: ScrollFrameSink?
    private var hotkeys: TemporaryHotkeys?
    private var continuation: CheckedContinuation<Result, Never>?
    private var ending = false

    init(screen: NSScreen, region: CGRect) {
        self.screen = screen
        self.region = region
        scale = max(1, Int(screen.backingScaleFactor.rounded()))
    }

    func run() async throws -> Result {
        let width = Int((region.width * CGFloat(scale)).rounded()), height = Int((region.height * CGFloat(scale)).rounded())
        guard width >= 16, height >= 16 else {
            throw ScrollCaptureError.tooSmall
        }
        let sink = ScrollFrameSink(scale: scale, model: model)
        self.sink = sink
        showPanels()
        do {
            try await startStream(sink, width: width, height: height)
        } catch {
            hidePanels()
            throw error
        }
        let returnKey = KeyCombo(key: .returnKey, modifiers: 0), enterKey = KeyCombo(key: .keypadEnter, modifiers: 0), escape = KeyCombo(key: .escape, modifiers: 0)
        hotkeys = HotkeyCenter.shared.registerTemporary(combos: [returnKey, enterKey, escape]) { [weak self] combo in
            if combo == escape {
                self?.cancel()
            } else {
                self?.finish()
            }
        }
        log.notice("Scrolling capture started: \(width)x\(height) at \(self.scale)x")
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
        }
    }

    func finish() {
        end(discard: false)
    }

    func cancel() {
        end(discard: true)
    }

    private func end(discard: Bool) {
        guard !ending, let continuation else {
            return
        }
        ending = true
        self.continuation = nil
        hotkeys?.unregister()
        hotkeys = nil
        hidePanels()
        let stream = stream
        self.stream = nil
        let sink = sink
        let scale = CGFloat(scale)
        Task {
            do {
                try await stream?.stopCapture()
            } catch {
                log.error("stopCapture failed: \(error.localizedDescription, privacy: .public)")
            }
            if discard {
                log.notice("Scrolling capture cancelled")
                continuation.resume(returning: .cancelled)
                return
            }
            guard let image = await sink?.result() else {
                Toast.error("Nothing was captured. Try again.")
                continuation.resume(returning: .cancelled)
                return
            }
            log.notice("Scrolling capture finished: \(image.image.width)x\(image.image.height)")
            continuation.resume(returning: .finished(image: image.image, scale: scale))
        }
    }

    private func startStream(_ sink: ScrollFrameSink, width: Int, height: Int) async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == screen.displayID }) else {
            throw CaptureError.displayNotFound
        }
        let ownApps = content.applications.filter { $0.bundleIdentifier == Bundle.main.bundleIdentifier }
        let mainWindows = content.windows.filter { ShotWindows.capturable.contains($0.windowID) }
        let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: mainWindows)
        let config = SCStreamConfiguration()
        config.sourceRect = Geometry.displayLocalTopLeft(region, screenFrame: screen.frame)
        config.width = width
        config.height = height
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        config.showsCursor = false
        config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        config.queueDepth = 3
        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        try stream.addStreamOutput(sink, type: .screen, sampleHandlerQueue: sink.queue)
        try await stream.startCapture()
        self.stream = stream
    }

    private func showPanels() {
        let border = RecordingBorderPanel(region: region, style: .scrolling)
        border.orderFrontRegardless()
        self.border = border
        let panel = ScrollCapturePanel(model: model, region: region, screen: screen, actions: .init(
            done: { [weak self] in self?.finish() },
            cancel: { [weak self] in self?.cancel() }
        ))
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func hidePanels() {
        border?.orderOut(nil)
        border = nil
        panel?.orderOut(nil)
        panel = nil
    }
}

extension ScrollingCaptureController: SCStreamDelegate {
    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            log.error("Scrolling capture stream stopped: \(error.localizedDescription, privacy: .public)")
            Toast.error("The capture stopped: \(error.localizedDescription)")
            self.stream = nil
            cancel()
        }
    }
}

enum ScrollCaptureError: LocalizedError {
    case tooSmall

    var errorDescription: String? {
        switch self {
        case .tooSmall: String(localized: "That area is too small to capture. Drag out a bigger one.")
        }
    }
}

private final class ScrollFrameSink: NSObject, SCStreamOutput, @unchecked Sendable {
    let queue = DispatchQueue(label: "Shot.scrolling", qos: .userInteractive)
    private let scale: Int
    private let model: ScrollCaptureModel
    private var stitcher: ScrollStitcher?
    private var previewShown = ContinuousClock.now
    private var previewStale = false
    private var frames = 0

    init(scale: Int, model: ScrollCaptureModel) {
        self.scale = scale
        self.model = model
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, Self.isComplete(sampleBuffer), let buffer = sampleBuffer.imageBuffer else {
            return
        }
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else {
            return
        }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer), bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        guard width >= 16, height >= 16 else {
            return
        }
        if stitcher == nil {
            stitcher = ScrollStitcher(width: width, height: height, scale: scale, byteOrder: .bgra)
        }
        guard let stitcher else {
            return
        }
        let frame = ScrollFrame(width: width, height: height, bytesPerRow: bytesPerRow, pixels: UnsafeRawBufferPointer(start: base, count: bytesPerRow * height))
        let start = ContinuousClock.now
        let update = stitcher.process(frame)
        frames += 1
        if frames % 30 == 0 {
            log.debug("Frame \(self.frames) took \(ContinuousClock.now - start, privacy: .public): \(String(describing: update.status), privacy: .public) \(Int(update.size.width))x\(Int(update.size.height))")
        }
        previewStale = previewStale || update.changed
        var preview: SendableImage?
        if previewStale, ContinuousClock.now - previewShown > .milliseconds(120), let image = stitcher.preview() {
            preview = SendableImage(image)
            previewShown = ContinuousClock.now
            previewStale = false
        }
        Task { @MainActor [model] in
            model.status = update.status
            model.frontier = ScrollFrontier.after(model.frontier, oldSize: model.size, newSize: update.size, viewport: update.viewport)
            model.size = update.size
            model.framesKept = update.framesKept
            model.hasStickyHeader = update.hasStickyHeader
            model.viewport = update.viewport
            if let preview {
                model.preview = preview.image
            }
        }
    }

    func result() async -> SendableImage? {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.stitcher?.image(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)).map(SendableImage.init))
            }
        }
    }

    private static func isComplete(_ frame: CMSampleBuffer) -> Bool {
        let attachments = CMSampleBufferGetSampleAttachmentsArray(frame, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]]
        return attachments?.first?[.status] as? Int == SCFrameStatus.complete.rawValue
    }
}

private final class ScrollCapturePanel: FloatingPanelWindow {
    struct Actions {
        let done: @MainActor () -> Void
        let cancel: @MainActor () -> Void
    }

    private let region: CGRect
    private let room: CGRect

    @MainActor
    init(model: ScrollCaptureModel, region: CGRect, screen: NSScreen, actions: Actions) {
        self.region = region
        room = screen.visibleFrame
        let size = NSSize(width: ScrollCaptureView.width, height: 420)
        super.init(contentRect: NSRect(origin: ScrollCapturePanelPlacement.origin(for: size, region: region, visible: screen.visibleFrame), size: size))
        level = .statusBar
        isMovableByWindowBackground = true
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = NSView(hosting: ScrollCaptureView(model: model, actions: actions) { [weak self] size in
            self?.fit(size)
        })
    }

    override var canBecomeKey: Bool { false }

    private func fit(_ size: CGSize) {
        let wanted = NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        guard wanted != frame.size, wanted.width > 0, wanted.height > 0 else {
            return
        }
        setFrame(NSRect(origin: ScrollCapturePanelPlacement.origin(for: wanted, region: region, visible: room), size: wanted), display: true)
    }
}

private struct ScrollCaptureView: View {
    static let width: CGFloat = 300
    static let radius: CGFloat = 16

    let model: ScrollCaptureModel
    let actions: ScrollCapturePanel.Actions
    let onSize: (CGSize) -> Void
    @Environment(\.textSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            header
            Theme.separator.frame(height: 1)
            HStack(alignment: .top, spacing: 12) {
                ScrollPreview(model: model)
                facts
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            Theme.separator.frame(height: 1)
            footer
        }
        .frame(width: (Self.width * textSize.scale).rounded())
        .modifier(ScrollPanelSurface(shape: RoundedRectangle(cornerRadius: Self.radius, style: .circular)))
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Scrolling capture"))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize($0) }
        .onChange(of: model.status) { _, status in
            if let warning = status.warning {
                AccessibilityNotification.Announcement("\(warning.title). \(warning.advice)").post()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                StatusDot(live: model.status == .live)
                Text(model.status.heading)
                    .font(.scaled(14, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            Text(model.status.detail)
                .font(.scaled(12))
                .foregroundStyle(Theme.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 14) {
            Fact(label: "Size") {
                Text(sizeText).font(Theme.numbers)
            }
            Fact(label: "Frames kept") {
                Text(model.framesKept.formatted()).font(Theme.numbers)
            }
            Fact(label: "Sticky header") {
                Text(model.hasStickyHeader ? "Kept once" : "None found").font(.scaled(12, weight: .semibold))
            }
            Spacer(minLength: 0)
            if let warning = model.status.warning {
                WarningCard(title: warning.title, advice: warning.advice)
            }
        }
        .padding(.top, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text("Esc discards")
                .font(Theme.caption)
                .foregroundStyle(Theme.tertiaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Cancel") { actions.cancel() }
                .buttonStyle(ThemeButtonStyle())
                .themeTip("Discard the capture", key: "Esc")
            Button {
                actions.done()
            } label: {
                HStack(spacing: 8) {
                    Text("Done")
                    Text(verbatim: "↩").font(.scaled(11)).opacity(0.7).accessibilityHidden(true)
                }
                .fixedSize()
            }
            .buttonStyle(ThemeButtonStyle(.main))
            .accessibilityLabel(Text("Done"))
            .themeTip("Save and copy", key: "↩")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var sizeText: String {
        "\(Int(model.size.width).formatted()) × \(Int(model.size.height).formatted())"
    }
}

private let scrollPanelFill = Color(light: Color(red: 250 / 255, green: 249 / 255, blue: 246 / 255), dark: Color(hex: 0x2C2C30))

private struct ScrollPanelSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let increased = contrast == .increased
        content
            .background(scrollPanelFill, in: shape)
            .inkBorder(shape, width: 0.5, color: Color(light: .black.opacity(increased ? 0.5 : 0.25), dark: .white.opacity(increased ? 0.4 : 0.14)))
    }
}

private struct StatusDot: View {
    let live: Bool

    var body: some View {
        Circle()
            .fill(live ? Theme.success : Theme.tertiaryText)
            .frame(width: 8, height: 8)
            .background(Circle().fill(Theme.success.opacity(live ? 0.22 : 0)).frame(width: 14, height: 14))
            .accessibilityHidden(true)
    }
}

private struct Fact<Value: View>: View {
    let label: LocalizedStringResource
    @ViewBuilder let value: Value

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.scaled(12))
                .foregroundStyle(Theme.tertiaryText)
            value
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WarningCard: View {
    let title: String
    let advice: String
    @Environment(\.colorSchemeContrast) private var contrast

    private static let fill = Color(light: Color(hex: 0xFFF4D6), dark: Color(hex: 0xF2CC4A).opacity(0.14))
    private static let text = Color(light: Color(hex: 0x6B4F00), dark: Color(hex: 0xF2CC4A))

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        let edge = contrast == .increased ? 0.6 : 0.25
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.scaled(12, weight: .semibold))
            Text(advice).font(.scaled(12)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Self.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Self.fill, in: shape)
        .inkBorder(shape, width: 1, color: Color(light: Color(hex: 0x8A6A00).opacity(edge), dark: Color(hex: 0xF2CC4A).opacity(edge + 0.1)))
        .accessibilityElement(children: .combine)
    }
}

private struct ScrollPreview: View {
    let model: ScrollCaptureModel

    static let size = CGSize(width: 150, height: 280)
    private static let reserve: CGFloat = 40

    var body: some View {
        let layout = ScrollPreviewLayout(size: model.size, viewport: model.viewport, frontier: model.frontier, box: Self.size, reserve: Self.reserve, growing: model.status != .sizeLimit)
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        ZStack(alignment: .topLeading) {
            Hatching()
            if let image = model.preview {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.medium)
                    .frame(width: layout.image.width, height: layout.image.height)
                    .offset(x: layout.image.minX, y: layout.image.minY)
            }
            if let notYet = layout.notYet, notYet.height >= 22, notYet.width >= 52 {
                Text("Not yet")
                    .font(.scaled(10, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.window, in: RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular))
                    .frame(width: notYet.width, height: notYet.height)
                    .offset(x: notYet.minX, y: notYet.minY)
            }
            if let edge = layout.edge {
                Theme.accent
                    .inkBorder(Rectangle(), width: 0.5, color: Theme.line)
                    .frame(width: edge.width, height: edge.height)
                    .offset(x: edge.minX, y: edge.minY)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .clipShape(shape)
        .depth(.group, fill: Theme.group, radius: Theme.Radius.group)
        .accessibilityElement()
        .accessibilityLabel(Text("Preview of the image so far"))
    }
}

private struct Hatching: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.window))
            var path = Path()
            let step = 12 * 2.squareRoot()
            var x = -size.height
            while x < size.width {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += step
            }
            context.stroke(path, with: .color(Theme.ink.opacity(contrast == .increased ? 0.22 : 0.1)), lineWidth: 6)
        }
    }
}
