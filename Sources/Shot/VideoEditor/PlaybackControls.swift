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
            row(named: true)
            row(named: false)
        }
        .frame(height: Self.height)
        .disabled(model.isExporting)
    }

    private func row(named: Bool) -> some View {
        HStack(spacing: 8) {
            playButton
            PlaybackTime(model: model)
                .padding(.horizontal, 6)
            divider
            if let preview = model.pausePreview {
                pauseReview(preview, named: named)
            } else {
                actions(named: named)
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
        .themeTip("Trim idle", detail: "Trims the still start and end of the recording, keeping any speech. It works while the edit is only trims and cuts.")
        .accessibilityLabel(Text("Trim idle"))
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
