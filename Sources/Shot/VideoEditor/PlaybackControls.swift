import ShotCore
import SwiftUI

enum VideoEditorSurface {
    static let well = Color(light: Color(hex: 0xECEAE5), dark: Color(hex: 0x151517))
    static let controls = Color(light: .white, dark: Color(hex: 0x1F1F22))
    static let hairline = ContrastAware(standard: Theme.hairline, increased: Theme.ink.opacity(0.6))
}

struct PlaybackControls: View {
    static let height: CGFloat = 30
    static let top: CGFloat = 10
    static let side: CGFloat = 14
    static let bottom: CGFloat = 14
    static let gap: CGFloat = 10

    static let areaHeight: CGFloat = 1 + top + height + gap + TracksView.baseHeight + bottom

    let model: VideoEditorModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(named: true, showsReason: true)
            row(named: true, showsReason: false)
            row(named: false, showsReason: false)
        }
        .frame(height: Self.height)
        .disabled(model.isExporting)
    }

    private func row(named: Bool, showsReason: Bool) -> some View {
        HStack(spacing: 8) {
            playButton
            PlaybackTime(model: model)
                .padding(.horizontal, 6)
            divider
            if let preview = model.pausePreview {
                pauseReview(preview, named: named)
            } else {
                actions(named: named)
                    .disabled(model.voiceover.isActive)
                VoiceoverButton(model: model, named: named)
                CaptionsButton(model: model, named: named)
            }
            if model.selection != nil, model.pausePreview == nil {
                divider
                sectionSpeed(named: named)
            }
            if showsReason, model.pausePreview == nil, let reason = zoomReason {
                Text(reason)
                    .font(.scaled(12))
                    .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                    .lineLimit(1)
                    .fixedSize()
            }
            Spacer(minLength: 8)
            snap
            divider
            zoom
        }
    }

    private var playButton: some View {
        Button {
            model.togglePlay()
        } label: {
            Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                .font(.scaled(12, weight: .semibold))
                .frame(width: 16, height: 24)
        }
        .buttonStyle(ThemeButtonStyle(.popUp))
        .themeTip(model.isPlaying ? "Pause" : "Play", key: "Space")
        .accessibilityLabel(Text(model.isPlaying ? "Pause" : "Play"))
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.controlEdge)
            .frame(width: 1, height: 18)
            .accessibilityHidden(true)
    }

    private func actions(named: Bool) -> some View {
        HStack(spacing: 2) {
            action("Split", symbol: "scissors", named: named) { model.split() }
                .themeTip("Split", key: "S", detail: "Splits the clip at the playhead.")
            action("Cut", symbol: "trash", named: named) {
                _ = model.cutSelection() || model.deleteSelectedClip()
            }
            .disabled(model.selection == nil && model.selectedClipID == nil)
            .themeTip("Cut", key: "⌫", detail: "Cuts out the selected section or clip and closes the gap. Shift-drag along the lanes to select a section.")
            trimIdleButton(named: named)
            cutPausesButton(named: named)
            zoomOnClicksButton(named: named)
            AddMediaMenu(model: model, named: named)
        }
    }

    private func action(_ title: LocalizedStringResource, symbol: String, named: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            label(title, symbol: symbol, named: named)
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .accessibilityLabel(Text(title))
    }

    private func cutPausesButton(named: Bool) -> some View {
        Button {
            Task { await model.findPauses() }
        } label: {
            if model.isFindingPauses {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    if named {
                        Text("Cut pauses")
                    }
                }
            } else {
                label("Cut pauses", symbol: "waveform.badge.minus", named: named)
            }
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .disabled(!model.canCutPauses)
        .themeTip("Cut pauses", detail: "Finds pauses in speech longer than a second and shows them on the timeline first, so you can keep any you want before they are cut.")
        .accessibilityLabel(Text("Cut pauses"))
    }

    private func sectionSpeed(named: Bool) -> some View {
        HStack(spacing: 2) {
            if named {
                Text("Speed")
                    .font(.scaled(12))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.trailing, 4)
                    .accessibilityHidden(true)
            }
            ForEach(SectionSpeed.choices, id: \.self) { speed in
                Button { model.setSelectionSpeed(speed) } label: {
                    Text(verbatim: SectionSpeed.label(speed))
                        .font(.scaled(12, weight: .semibold))
                        .monospacedDigit()
                        .frame(minWidth: 22)
                }
                .buttonStyle(ThemeButtonStyle(.toolbar, isOn: model.selectionSpeed == speed))
                .accessibilityLabel(Text("Speed \(SectionSpeed.label(speed))"))
            }
        }
        .fixedSize()
        .themeTip("Section speed", detail: "Plays the selected section faster or slower. Sound in it keeps its pitch. Choose 1× to put it back.")
    }

    private func pauseReview(_ preview: PausePreview, named: Bool) -> some View {
        HStack(spacing: 8) {
            if named {
                Text("Click a pause to keep it")
                    .foregroundStyle(Theme.secondaryText)
            }
            Text("Saves \(Timecode.string(preview.savedLength))")
                .fontWeight(.semibold)
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
            Button("Cancel") { model.cancelPauses() }
                .buttonStyle(ThemeButtonStyle(.secondary))
                .themeTip("Cancel", key: "Esc", detail: "Leaves the video as it is.")
            Button("Cut pauses") { model.cutPauses() }
                .buttonStyle(ThemeButtonStyle(.main))
                .disabled(!preview.hasCuts)
        }
        .font(.scaled(12))
        .lineLimit(1)
        .fixedSize()
    }

    private func trimIdleButton(named: Bool) -> some View {
        Button {
            Task { await model.trimIdleTime() }
        } label: {
            if model.isFindingIdleTime {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    if named {
                        Text("Trim idle")
                    }
                }
            } else {
                label("Trim idle", symbol: "clock", named: named)
            }
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .disabled(!model.canTrimIdleTime)
        .themeTip("Trim idle", detail: "Trims the still start and end of the recording, keeping any speech. Anything you added moves with the video, and the trim stops before it.")
        .accessibilityLabel(Text("Trim idle"))
    }

    private var zoomReason: String? {
        switch model.clickZoomState {
        case .ready: nil
        case .noData: String(localized: "No clicks saved with this recording")
        case .noClicks: String(localized: "No clicks in this recording")
        case .alreadyZoomed: String(localized: "Zoom keyframes are already there")
        case .turned: String(localized: "The video is turned")
        }
    }

    private var zoomDetail: LocalizedStringResource {
        switch model.clickZoomState {
        case .ready: LocalizedStringResource("Zooms in towards each click and back out afterwards, as keyframes you can adjust or delete.")
        case .noData: LocalizedStringResource("Only recordings made with this version of Shot or later save their clicks.")
        case .noClicks: LocalizedStringResource("Shot saw no clicks in the part of the recording you kept.")
        case .alreadyZoomed: LocalizedStringResource("The recording already has Position or Scale keyframes. Delete them to add the zoom again.")
        case .turned: LocalizedStringResource("Zoom on clicks works only on video that isn't turned. Set Turn back to 0° in the Inspector to use it.")
        }
    }

    private func zoomOnClicksButton(named: Bool) -> some View {
        Button {
            model.zoomOnClicks()
        } label: {
            label("Zoom on clicks", symbol: "plus.magnifyingglass", named: named)
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .disabled(!model.canZoomOnClicks)
        .themeTip("Zoom on clicks", detail: zoomDetail)
        .accessibilityLabel(Text("Zoom on clicks"))
        .accessibilityHint(Text(zoomReason ?? String(localized: zoomDetail)))
    }

    private var snap: some View {
        Button { model.toggleSnapping() } label: { Image(systemName: "arrow.right.and.line.vertical.and.arrow.left").font(Theme.toolIcon) }
            .buttonStyle(ThemeButtonStyle(.toolbar, isOn: model.snapping))
            .themeTip("Snap", key: "N", detail: "Snaps the playhead and dragged clips to clip edges.")
            .accessibilityLabel(Text("Snap"))
    }

    private var zoom: some View {
        HStack(spacing: 2) {
            Button { model.zoom(bySteps: -1) } label: { Image(systemName: "minus").font(Theme.toolIcon) }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .themeTip("Zoom out", key: "⌘−")
                .accessibilityLabel(Text("Zoom out"))
            ThemeSlider(value: Binding {
                TimelineZoom.sliderPosition(for: model.zoom)
            } set: {
                model.setZoom(TimelineZoom.zoom(atSliderPosition: $0))
            }, width: 80, accessibilityValue: { TimelineZoom.label(for: TimelineZoom.zoom(atSliderPosition: $0)) })
            .themeTip("Zoom", key: "⌘0", detail: "Fits the whole recording in the timeline again.")
            .accessibilityLabel(Text("Zoom"))
            Button { model.zoom(bySteps: 1) } label: { Image(systemName: "plus").font(Theme.toolIcon) }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .themeTip("Zoom in", key: "⌘+")
                .accessibilityLabel(Text("Zoom in"))
        }
    }

    @ViewBuilder
    private func label(_ title: LocalizedStringResource, symbol: String, named: Bool) -> some View {
        if named {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(Theme.toolIcon)
                Text(title)
            }
        } else {
            Image(systemName: symbol).font(Theme.toolIcon)
        }
    }
}

private struct PlaybackTime: View {
    let model: VideoEditorModel

    var body: some View {
        HStack(spacing: 0) {
            Text(verbatim: Timecode.string(model.playhead))
                .foregroundStyle(Theme.ink)
            Text(verbatim: " / " + Timecode.string(model.keptLength))
                .fontWeight(.medium)
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
        }
        .font(.scaled(13, weight: .bold, design: .monospaced))
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Playhead"))
        .accessibilityValue(Text("\(Timecode.string(model.playhead)) of \(Timecode.string(model.keptLength))"))
    }
}

private struct AddMediaMenu: View {
    let model: VideoEditorModel
    let named: Bool

    var body: some View {
        ThemeDropdown(title: "Add media", entries: [
            .item("Add Video or Audio at Playhead…") { pick(appendToMain: false) },
            .item("Add Video to End…") { pick(appendToMain: true) },
        ]) {
            if named {
                HStack(spacing: 5) {
                    Image(systemName: "plus").font(Theme.toolIcon)
                    Text("Add media")
                }
            } else {
                Image(systemName: "plus").font(Theme.toolIcon)
            }
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .fixedSize()
        .themeTip("Add media", detail: "Adds video or sound files to the timeline, at the playhead or after the recording. You can also drop them on the window.")
    }

    private func pick(appendToMain: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .audio]
        panel.allowsMultipleSelection = true
        panel.message = appendToMain ? String(localized: "Choose videos to add to the end") : String(localized: "Choose videos or audio to add at the playhead")
        guard panel.runModal() == .OK else {
            return
        }
        model.importMedia(panel.urls, appendToMain: appendToMain)
    }
}

private struct VoiceoverButton: View {
    let model: VideoEditorModel
    let named: Bool

    var body: some View {
        Button {
            model.toggleVoiceover()
        } label: {
            if model.isCleaningVoiceover {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    if named {
                        Text(cleaningTitle)
                    }
                }
            } else {
                HStack(spacing: 5) {
                    Image(systemName: symbol)
                        .font(Theme.toolIcon)
                        .foregroundStyle(model.voiceover.isRecording ? Theme.record : Theme.ink)
                    if named {
                        Text(title)
                    }
                }
            }
        }
        .buttonStyle(ThemeButtonStyle(.toolbar, isOn: model.voiceover.isActive))
        .disabled(model.isCleaningVoiceover || (!model.voiceover.isActive && !model.canRecordVoiceover))
        .themeTip(model.isCleaningVoiceover ? cleaningTitle : title, key: model.voiceover.isActive ? "Space" : nil, detail: model.isCleaningVoiceover ? cleaningDetail : detail)
        .accessibilityLabel(Text(model.isCleaningVoiceover ? cleaningTitle : title))
    }

    private var cleaningTitle: LocalizedStringResource {
        LocalizedStringResource("Cleaning up…", comment: "Video editor: the voiceover button while Shot reduces background noise in the take just recorded.")
    }

    private var cleaningDetail: LocalizedStringResource {
        LocalizedStringResource("Reducing background noise in your take. A long take can take a few seconds.", comment: "Video editor: tooltip on the voiceover button while Shot reduces background noise in the take just recorded.")
    }

    private var symbol: String {
        switch model.voiceover {
        case .idle: "mic"
        case .countingDown: "xmark"
        case .recording: "stop.fill"
        }
    }

    private var title: LocalizedStringResource {
        switch model.voiceover {
        case .idle: LocalizedStringResource("Voiceover", comment: "Video editor: voiceover, the voice the person records over the video from the playhead. Names both its timeline lane and the button that records it.")
        case .countingDown: LocalizedStringResource("Cancel", comment: "Video editor: the voiceover button during the countdown before recording, which stops it starting.")
        case .recording: LocalizedStringResource("Stop", comment: "Video editor: the voiceover button while recording, which ends this take.")
        }
    }

    private var detail: LocalizedStringResource {
        switch model.voiceover {
        case .idle where model.captions.isWorking: VideoEditorModel.busyReason
        case .idle: "Records your voice over the video from the playhead. Stop when you like, then record again from anywhere. Each take is a clip on the Voiceover lane, and a new take replaces what it covers."
        case .countingDown: "Stops the voiceover before it starts."
        case .recording: "Ends this take. Move the playhead and press Voiceover again to record more."
        }
    }
}

private struct CaptionsButton: View {
    let model: VideoEditorModel
    let named: Bool

    var body: some View {
        Button {
            model.toggleCaptions()
        } label: {
            HStack(spacing: 5) {
                if let fraction = model.captions.fraction {
                    ProgressView(value: fraction)
                        .progressViewStyle(.circular)
                        .controlSize(.mini)
                } else {
                    Image(systemName: "captions.bubble").font(Theme.toolIcon)
                }
                if named {
                    Text(title)
                }
            }
        }
        .buttonStyle(ThemeButtonStyle(.toolbar, isOn: model.captions.isWorking))
        .disabled(!model.canMakeCaptions)
        .themeTip(title, detail: detail)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: model.captions.fraction.map { "\(Int($0 * 100))%" } ?? ""))
    }

    private var title: LocalizedStringResource {
        if let fraction = model.captions.fraction {
            return "Making captions \(Int(fraction * 100))%"
        }
        return LocalizedStringResource("Captions", comment: "Video editor: captions, the words spoken in the video shown as text. Names both its timeline lane and the button that makes them.")
    }

    private var detail: LocalizedStringResource {
        model.captions.isWorking
            ? "Stops making captions."
            : "Turns the speech in the video and any voiceover into captions on their own lane, using your Mac's speech recognition. Nothing leaves your Mac. Double-click a caption to fix a word, or drag its edges to retime it. Pressing it again replaces the captions."
    }
}
