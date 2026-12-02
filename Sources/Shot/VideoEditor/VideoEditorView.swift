import AVFoundation
import ShotCore
import SwiftUI

struct VideoEditorRootView: View {
    static let chromeHeight: CGFloat = GlassWindow.titlebarHeight + 1 + VideoWell.verticalInset * 2 + PlaybackControls.areaHeight

    static let playerFloor: CGFloat = 200

    let model: VideoEditorModel
    @State private var windowHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            VideoEditorTitleBar(model: model)
                .padding(.leading, GlassWindow.trafficLightsWidth)
                .padding(.trailing, 12)
                .frame(height: GlassWindow.titlebarHeight)
                .zIndex(1)
            Rectangle()
                .fill(ContrastAware(standard: Theme.hairline, increased: Theme.ink.opacity(0.6)))
                .frame(height: 1)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    well
                    controls
                }
                switch model.sidePanel {
                case .inspector:
                    InspectorPanel(model: model)
                        .transition(panelTransition)
                case .export:
                    ExportPanel(model: model)
                        .transition(panelTransition)
                case nil:
                    EmptyView()
                }
            }
            .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: model.sidePanel)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { windowHeight = $0 }
        .dropDestination(for: URL.self) { urls, _ in
            model.importMedia(urls)
            return !urls.isEmpty
        }
    }

    private var panelTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity)
    }

    private var well: some View {
        GeometryReader { geometry in
            let rect = VideoWell.videoRect(showing: model.shownFrame.size, in: geometry.size, bottomClearance: model.isCropping ? model.cropBarClearance : 0)
            let corners = RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular)
            PlayerHost(player: model.player)
                .background(Color.black)
                .clipShape(corners)
                .inkBorder(corners, width: 1, color: Color(light: Theme.line.opacity(0.08), dark: .clear))
                .shadow(color: Color(light: Theme.line.opacity(0.16), dark: .black.opacity(0.5)), radius: 16, y: 12)
                .overlay { TransformOverlay(model: model) }
                .overlay { AnnotationCanvas(model: model) }
                .overlay { VideoCropOverlay(model: model) }
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
        }
        .frame(minHeight: Self.playerFloor + VideoWell.verticalInset * 2)
        .background(VideoEditorSurface.well, ignoresSafeAreaEdges: [])
        .overlay(alignment: .leading) { drawTools }
        .overlay(alignment: .top) { VideoStyleBar(model: model) }
        .overlay { CropBarOverlay(model: model) }
        .overlay { VoiceoverCue(phase: model.voiceover) }
        .clipped()
        .contentShape(Rectangle())
    }

    private var controls: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(VideoEditorSurface.hairline)
                .frame(height: 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PlaybackControls.gap) {
                PlaybackControls(model: model)
                TracksView(model: model, height: lanesHeight)
            }
            .padding(.top, PlaybackControls.top)
            .padding(.horizontal, PlaybackControls.side)
            .padding(.bottom, PlaybackControls.bottom)
        }
        .background(VideoEditorSurface.controls, ignoresSafeAreaEdges: [])
    }

    private var drawTools: some View {
        ZStack(alignment: .leading) {
            if model.showsDrawTools {
                DrawToolColumn(model: model)
                    .padding(.leading, 16)
                    .transition(reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: model.showsDrawTools)
    }

    private var lanesHeight: CGFloat {
        let layout = TracksView.layout(for: model.timelineProject)
        let everythingElse = Self.chromeHeight + model.tracksExtraHeight - layout.height
        return layout.visibleHeight(available: windowHeight - everythingElse - Self.playerFloor, minimum: TracksView.baseHeight)
    }
}

private struct VideoEditorTitleBar: View {
    let model: VideoEditorModel

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.fileURL.lastPathComponent)
                    .font(Theme.label)
                    .foregroundStyle(Theme.ink)
                    .truncationMode(FileNaming.endsWithTimestamp(model.fileURL.lastPathComponent) ? .head : .middle)
                Text(verbatim: subtitle)
                    .font(Theme.caption)
                    .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                    .monospacedDigit()
            }
            .lineLimit(1)
            .padding(.leading, 8)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            actions
        }
    }

    private var subtitle: String {
        guard model.isDirty else {
            return Timecode.string(model.keptLength)
        }
        let parts = VideoEditSummary(project: model.project, recording: model.fileURL).parts.map(Self.label)
        return ([String(localized: "Edited")] + parts).joined(separator: " · ")
    }

    private static func label(_ part: VideoEditSummary.Part) -> String {
        switch part {
        case .trimmed: String(localized: "trimmed", comment: "Video editor title bar, after Edited: the recording's start or end is trimmed off.")
        case let .cuts(count): String(localized: "\(count) cuts", comment: "Video editor title bar, after Edited: sections cut out of the recording.")
        case .speedChanged: String(localized: "speed changed", comment: "Video editor title bar, after Edited: part of the recording was sped up or slowed down.")
        case let .annotations(count): String(localized: "\(count) annotations", comment: "Video editor title bar, after Edited: arrows, text and other marks drawn over the video.")
        case let .addedClips(count): String(localized: "\(count) clips added", comment: "Video editor title bar, after Edited: videos, sounds or pictures added from other files.")
        case .cropped: String(localized: "cropped", comment: "Video editor title bar, after Edited: the video's frame is cropped.")
        }
    }

    private var actions: some View {
        HStack(spacing: 4) {
            Tile(selected: false, help: "Undo", key: "⌘Z", detail: "Redo with ⇧⌘Z.", isEnabled: model.history.canUndo) {
                model.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward").font(Theme.toolIcon)
            }
            Button {
                model.toggleDrawing()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "pencil").font(Theme.toolIcon)
                    Text("Draw").font(.scaled(12, weight: .semibold))
                }
                .padding(.horizontal, 3)
            }
            .buttonStyle(ThemeButtonStyle(.toolbar, isOn: model.showsDrawTools))
            .themeTip("Draw", detail: "Draw arrows, shapes, text, blur and more over the video.")
            Tile(
                selected: model.showsInspector, help: "Inspector", key: "⌥⌘I",
                detail: "Shows a panel beside the video for the selected clip's or annotation's position, scale, keyframes and style."
            ) {
                model.toggleInspector()
            } label: {
                Image(systemName: "slider.horizontal.3").font(Theme.toolIcon)
            }
            Rectangle()
                .fill(Theme.controlEdge)
                .frame(width: 1, height: 20)
                .padding(.horizontal, 6)
                .accessibilityHidden(true)
            Group {
                if model.isExporting {
                    Button("Cancel") { model.cancelExport() }
                        .buttonStyle(ThemeButtonStyle())
                        .themeTip("Cancel", detail: "Stops exporting.")
                } else {
                    saveButton
                }
                Button("Export") { model.toggleExportPanel() }
                    .buttonStyle(ThemeButtonStyle(model.isCropping || model.showsExportPanel ? .secondary : .main))
                    .accessibilityAddTraits(model.showsExportPanel ? .isSelected : [])
                    .themeTip("Export", detail: "Opens the Export panel, where you choose a GIF or an MP4 and export it.")
            }
            .padding(.leading, 4)
        }
        .fixedSize()
    }

    @ViewBuilder private var saveButton: some View {
        if model.isComposite {
            Button { Task { await model.save() } } label: {
                ConfirmableLabel(confirmation: model.confirmations.on(.save)) { Text("Save Copy") }
            }
            .buttonStyle(ThemeButtonStyle())
            .confirmationFeedback(model.confirmations.on(.save))
            .disabled(model.captions.isWorking)
            .themeTip("Save Copy", key: "⌘S", detail: saveCopyDetail)
        } else {
            Button { Task { await model.save() } } label: {
                ConfirmableLabel(confirmation: model.confirmations.on(.save)) { Text("Save") }
            }
            .buttonStyle(ThemeButtonStyle())
            .confirmationFeedback(model.confirmations.on(.save))
            .disabled(model.captions.isWorking)
            .themeTip("Save", key: "⌘S", detail: saveDetail)
        }
    }

    private var saveCopyDetail: LocalizedStringResource {
        model.captions.isWorking ? VideoEditorModel.busyReason : LocalizedStringResource("Writes the edit as a new video next to the recording and copies it.")
    }

    private var saveDetail: LocalizedStringResource {
        model.captions.isWorking ? VideoEditorModel.busyReason : LocalizedStringResource("Saves the trimmed video and copies it. The original goes to the Trash.")
    }

}

private struct PlayerHost: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> PlayerLayerView {
        let view = PlayerLayerView()
        view.playerLayer.player = player
        return view
    }

    func updateNSView(_ nsView: PlayerLayerView, context: Context) {}
}

private final class PlayerLayerView: NSView {
    let playerLayer = AVPlayerLayer()

    override var mouseDownCanMoveWindow: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        playerLayer.videoGravity = .resizeAspect
        layer = playerLayer
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
