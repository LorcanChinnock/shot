import ShotCore
import SwiftUI

struct InspectorPanel: View {
    let model: VideoEditorModel

    static let width: CGFloat = 272
    private static let inner: CGFloat = width - 32

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    content
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.automatic)
            .disabled(model.isExporting || model.isVoiceoverBusy)
        }
        .sidePanel(width: Self.width)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Inspector"))
    }

    private var header: some View {
        HStack {
            Text("Inspector")
                .font(.scaled(13, weight: .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button("Reset") { reset() }
                .buttonStyle(PanelLinkStyle())
                .disabled(resetIsDisabled)
                .themeTip("Reset", detail: resetDetail)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 18)
    }

    private func reset() {
        if model.selectedClipID == nil {
            model.removeFrameCrop()
        } else {
            model.resetSelectedClip()
        }
    }

    private var resetIsDisabled: Bool {
        guard !model.isExporting else {
            return true
        }
        return model.selectedClipID == nil ? model.project.frameCrop == nil : model.selectedClipIsAtDefaults
    }

    private var resetDetail: LocalizedStringResource {
        if model.selectedClipID == nil {
            "Shows the whole frame again."
        } else if selection == .sound {
            "Puts the volume back and clears its keyframes."
        } else {
            "Puts the position, scale, turn and opacity back and clears the keyframes and animations. The crop and style stay."
        }
    }

    private var selection: VideoInspectorPanel.Selection? {
        guard let id = model.selectedClipID else {
            return nil
        }
        if model.project.annotationClip(id) != nil {
            return .annotation
        }
        return model.project.keyableProperties(ofClip: id) == [.volume] ? .sound : .clip
    }

    @ViewBuilder
    private var content: some View {
        if let id = model.selectedClipID, let values = model.selectedValues, let animation = model.selectedAnimation, let selection {
            let sections = VideoInspectorPanel.sections(
                selection: selection, hasKeyframes: !animation.isEmpty,
                animates: !model.project.edgePresets(forClip: id).isEmpty,
                canStyle: model.targetStyleKind != nil
            )
            groupTitle(Self.title(of: selection))
            ForEach(sections, id: \.self) { section in
                switch section {
                case .properties:
                    ForEach(model.project.keyableProperties(ofClip: id), id: \.self) { property in
                        control(property, values, animation)
                    }
                case .keyframes: keyframes(animation)
                case .animations: animations(id)
                case .style: style
                case .crop: crop(id)
                case .frame: EmptyView()
                }
            }
            if selection == .sound, model.project.isVoiceoverClip(id) {
                duck
            }
        } else {
            frame
        }
    }

    private var duck: some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelSliderRow(
                name: "Lower other sound", value: model.project.voiceoverDrop, range: VoiceoverDucking.dropRange,
                defaultValue: VoiceoverDucking.defaultDrop, shown: VideoInspectorPanel.dropLabel(model.project.voiceoverDrop), width: Self.inner,
                set: { model.setVoiceoverDrop($0) },
                editing: model.setDraggingStyle
            )
            note(duckNote)
        }
    }

    private var duckNote: LocalizedStringResource {
        if model.project.voiceoverTrackIndex.map({ model.project.tracks[$0].isMuted }) == true {
            "Off while the voiceover is muted."
        } else {
            "While the voiceover plays, everything else in the video gets this much quieter. 0% leaves it alone."
        }
    }

    private static func title(of selection: VideoInspectorPanel.Selection) -> LocalizedStringResource {
        switch selection {
        case .clip: "Selected clip"
        case .annotation: "Selected annotation"
        case .sound: "Selected sound"
        }
    }

    private func groupTitle(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.scaled(12, weight: .bold))
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(Theme.caption)
            .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var frame: some View {
        let output = model.project.outputRect
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Frame").panelHeading()
                HStack(spacing: 10) {
                    Text(verbatim: "\(Int(output.width)) × \(Int(output.height))")
                        .font(.scaled(12, weight: .bold, design: .monospaced, tabular: true))
                        .foregroundStyle(Theme.ink)
                        .accessibilityLabel(Text("Frame size, \(Int(output.width)) by \(Int(output.height)) pixels"))
                    Spacer(minLength: 8)
                    Button("Crop") { model.beginFrameCrop() }
                        .buttonStyle(ThemeButtonStyle())
                        .themeTip("Crop", key: "C", detail: "Crops the video's frame.")
                }
            }
            note("Select a clip or annotation to move, scale, turn or fade it, and to key it over time.")
        }
    }

    private static func name(_ property: AnimatedProperty) -> LocalizedStringResource {
        switch property {
        case .position: "Position"
        case .scale: "Scale"
        case .rotation: "Turn"
        case .opacity: "Opacity"
        case .volume: "Volume"
        case .reveal: "Drawn"
        }
    }

    @ViewBuilder
    private func control(_ property: AnimatedProperty, _ values: PropertyValues, _ animation: ClipAnimation) -> some View {
        if let range = VideoInspectorPanel.sliderRange(property) {
            PanelSliderRow(
                name: Self.name(property), value: VideoInspectorPanel.sliderValue(property, of: values), range: range,
                defaultValue: VideoInspectorPanel.sliderDefault(property),
                shown: VideoInspectorPanel.label(property, of: values), width: Self.inner,
                set: { slider in
                    if let current = model.selectedValues {
                        model.setValues(VideoInspectorPanel.setting(property, slider: slider, in: current))
                    }
                },
                editing: model.setDraggingStyle
            ) {
                diamond(property, animation)
            }
        } else {
            position(values, animation)
        }
    }

    private func position(_ values: PropertyValues, _ animation: ClipAnimation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(Self.name(.position))
                    .font(.scaled(12, weight: .semibold))
                    .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                diamond(.position, animation)
            }
            HStack(spacing: 8) {
                field("X", value: values.position.width, label: "Horizontal position") { var changed = $0; changed.position.width = $1; return changed }
                field("Y", value: values.position.height, label: "Vertical position") { var changed = $0; changed.position.height = $1; return changed }
            }
        }
    }

    private func field(_ axis: String, value: Double, label: LocalizedStringResource, make: @escaping (PropertyValues, Double) -> PropertyValues) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: axis)
                .font(.scaled(11, weight: .semibold, design: .monospaced))
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                .accessibilityHidden(true)
            NumberField(value: Binding(get: { value.rounded() }, set: { typed in
                if let current = model.selectedValues {
                    model.setValues(make(current, typed))
                }
            }), label: label)
        }
        .frame(maxWidth: .infinity)
    }

    private func diamond(_ property: AnimatedProperty, _ animation: ClipAnimation) -> some View {
        let name = String(localized: Self.name(property))
        let start = model.selectedClipID.flatMap { model.project.clipStart($0) } ?? 0
        let here = animation.hasKeyframe(property, at: model.playhead - start)
        let others = animation.hasKeyframes(property)
        let chip = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        return Button { model.toggleKeyframe(property) } label: {
            Image(systemName: here ? "diamond.fill" : "diamond")
                .font(.scaled(11, weight: .bold))
                .foregroundStyle(here ? AnyShapeStyle(Theme.line) : AnyShapeStyle(ContrastAware(standard: Theme.ink.opacity(others ? 0.85 : 0.45), increased: Theme.ink)))
                .overlay {
                    if !here, others {
                        Circle().fill(Theme.ink).frame(width: 3, height: 3)
                    }
                }
                .frame(width: 22, height: 20)
                .background(here ? Theme.yellow : Color.clear, in: chip)
                .overlay {
                    if here {
                        Color.clear.inkBorder(chip, width: 1, color: Theme.line)
                    }
                }
                .contentShape(chip)
        }
        .buttonStyle(.halo)
        .themeTip(here ? String(localized: "Remove this keyframe") : String(localized: "Keyframe \(name) here"), key: "K", detail: String(localized: "K keys every property at once."))
        .accessibilityLabel(Text(here ? "Remove \(name) keyframe" : "Add \(name) keyframe"))
    }

    private func keyframes(_ animation: ClipAnimation) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Keyframes").panelHeading()
            if let time = model.selectedKeyframe, let easing = animation.easing(at: time) {
                HStack(spacing: 10) {
                    Text("Easing")
                        .font(.scaled(12, weight: .semibold))
                        .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                        .accessibilityHidden(true)
                    Spacer(minLength: 8)
                    ThemePopUp(title: "Easing", entries: Easing.allCases.map { option in
                        .item(option.title, selected: option == easing) { model.setKeyframeEasing(option) }
                    }, value: easing.title)
                    .themeTip("Easing", detail: "How the value moves from this keyframe to the next.")
                }
            } else {
                note("Click a diamond on the lane to choose how it eases to the next one.")
            }
            Button("Clear Keyframes") { model.clearKeyframes() }
                .buttonStyle(ThemeButtonStyle())
                .themeTip("Clear Keyframes", detail: "Takes away every keyframe of the selection.")
        }
    }

    private func animations(_ id: UUID) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Animation").panelHeading()
            ForEach(AnimationEdge.allCases, id: \.self) { edge in
                animation(edge, ofClip: id)
            }
        }
    }

    private func animation(_ edge: AnimationEdge, ofClip id: UUID) -> some View {
        let current = model.project.edgeAnimation(edge, ofClip: id)
        let none = String(localized: "None")
        return VStack(alignment: .leading, spacing: 8) {
            popUpRow(edge.title, title: edge == .entrance ? "In animation" : "Out animation", value: current?.preset.title ?? none, entries:
                [.item(none, selected: current == nil) { model.setEdgePreset(nil, on: edge) }]
                + model.project.edgePresets(forClip: id).map { preset in
                    .item(preset.title, selected: current?.preset == preset) { model.setEdgePreset(preset, on: edge) }
                })
            if let current {
                PanelSliderRow(
                    name: edge == .entrance ? "In length" : "Out length", value: current.length, range: EdgeAnimation.lengths,
                    defaultValue: EdgeAnimation.defaultLength, shown: VideoInspectorPanel.lengthLabel(current.length), width: Self.inner,
                    set: { model.setEdgeLength($0, on: edge) },
                    editing: { model.setDraggingEdgeLength($0, on: edge) }
                )
                if current.preset.takesSide {
                    let label = edge == .entrance
                        ? String(localized: "From", comment: "Video editor Inspector: the side an in animation comes from.")
                        : String(localized: "To", comment: "Video editor Inspector: the side an out animation goes to.")
                    popUpRow(label, title: edge == .entrance ? "Comes in from" : "Leaves towards", value: current.side.title, entries:
                        EdgeAnimation.Side.allCases.map { side in
                            .item(side.title, selected: current.side == side) { model.setEdgeSide(side, on: edge) }
                        })
                }
            }
        }
    }

    private func popUpRow(_ label: String, title: LocalizedStringResource, value: String, entries: [ThemeMenuEntry]) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: label)
                .font(.scaled(12, weight: .semibold))
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            ThemePopUp(title: title, entries: entries, value: value)
        }
    }

    @ViewBuilder
    private var style: some View {
        if let kind = model.targetStyleKind {
            let sections = StylePanelLayout.sections(
                kind: kind, windowShadow: false, borders: !kind.borders(transparent: model.targetHasTransparency).isEmpty
            ).target.filter { [.corners, .shadow, .border].contains($0) }
            Divider().overlay(Theme.separator)
            HStack {
                groupTitle("Style")
                Spacer(minLength: 8)
                Button("Reset") { model.resetTargetStyle() }
                    .buttonStyle(PanelLinkStyle())
                    .disabled(kind.isDefault(style: model.targetStyle, cornerRadius: model.targetCornerRadius))
                    .themeTip("Reset Style", detail: "Puts the shadow, border and corners back to how new ones start.")
                    .accessibilityLabel(Text("Reset Style"))
            }
            ForEach(sections, id: \.self) { section in
                StyleSection(model: model, section: section, sliderWidth: Self.inner)
            }
        }
    }

    private func crop(_ id: UUID) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Crop").panelHeading()
            HStack(spacing: 8) {
                Button("Crop") { model.beginClipCrop(id) }
                    .buttonStyle(ThemeButtonStyle())
                    .themeTip("Crop", key: "C", detail: "Crops the clip's picture.")
                if model.selectedClip?.crop != nil {
                    Button("Reset Crop") { model.removeClipCrop() }
                        .buttonStyle(ThemeButtonStyle())
                        .themeTip("Reset Crop", detail: "Shows all of the clip's picture again.")
                }
            }
        }
    }
}

private struct NumberField: View {
    @Binding var value: Double
    let label: LocalizedStringResource
    @FocusState private var focused: Bool

    var body: some View {
        TextField("0", value: $value, format: .number.precision(.fractionLength(0)))
            .font(.scaled(12, design: .monospaced, tabular: true))
            .multilineTextAlignment(.trailing)
            .focused($focused)
            .themeField(focused: focused)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(label))
    }
}
