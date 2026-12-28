import ShotCore
import SwiftUI

struct ColorSwatches: View {
    let selected: RGBA?
    let lastCustom: RGBA?
    var allowsNone = false
    let customHelp: LocalizedStringResource
    let choose: (RGBA?) -> Void
    let pickCustom: (RGBA) -> Void
    let beginPicking: () -> Void
    var editorShown: (Bool) -> Void = { _ in }

    var body: some View {
        if allowsNone {
            Swatch(color: nil, isSelected: selected == nil, name: String(localized: "Transparent")) { choose(nil) }
        }
        ForEach(RGBA.presets.indices, id: \.self) { index in
            Swatch(color: RGBA.presets[index], isSelected: selected == RGBA.presets[index], name: PresetColorNames.all[index]) {
                choose(RGBA.presets[index])
            }
        }
        CustomColorButton(
            custom: selected.flatMap { RGBA.presets.contains($0) ? nil : $0 },
            lastCustom: lastCustom,
            fallback: selected ?? RGBA(1, 1, 1),
            help: String(localized: customHelp),
            pick: pickCustom,
            beginPicking: beginPicking,
            editorShown: editorShown
        )
    }
}

struct CustomColorButton: View {
    let custom: RGBA?
    let lastCustom: RGBA?
    let fallback: RGBA
    let help: String
    let pick: (RGBA) -> Void
    let beginPicking: () -> Void
    let editorShown: (Bool) -> Void
    var compact = false
    @State private var isOpen = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isSelected: Bool { isOpen || custom != nil }

    var body: some View {
        Button(action: open) {
            if compact {
                compactLabel
            } else {
                label
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .themeTip(help)
        .accessibilityLabel(Text(help))
        .accessibilityAddTraits(custom != nil ? .isSelected : [])
        .animation(reduceMotion || compact ? nil : .spring(response: 0.2, dampingFraction: 0.7), value: isSelected)
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            ColorEditor(initial: lastCustom ?? fallback, pick: pick) { isOpen = false }
        }
        .onChange(of: isOpen) { editorShown(isOpen) }
    }

    private var rainbow: AngularGradient {
        AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red], center: .center)
    }

    private var compactLabel: some View {
        ZStack {
            Circle().fill(rainbow)
            if let custom {
                Circle().fill(custom.swiftUIColor).padding(4)
            }
        }
        .frame(width: 20, height: 20)
        .background {
            if isSelected {
                Color.clear.inkBorder(Circle(), width: 1.5, color: Theme.ink).padding(-3.5)
            }
        }
        .background {
            if focused {
                FocusRing(shape: Circle()).padding(isSelected ? -7.5 : -4)
            }
        }
        .contentShape(Circle())
    }

    private var label: some View {
        ZStack {
            Circle().fill(rainbow)
            if let custom {
                Circle().fill(custom.swiftUIColor).inkBorder(Circle(), width: 2).padding(4)
            }
        }
        .inkBorder(Circle(), width: 2)
        .background(Circle().fill(Theme.line).offset(x: isSelected ? 2 : 0, y: isSelected ? 2 : 0))
        .frame(width: isSelected ? 22 : 18, height: isSelected ? 22 : 18)
        .background {
            if focused {
                FocusRing(shape: Circle()).padding(-4)
            }
        }
        .frame(width: 26, height: 30)
        .contentShape(Rectangle())
    }

    private func open() {
        guard !isOpen else {
            isOpen = false
            return
        }
        beginPicking()
        if let lastCustom, lastCustom != custom {
            pick(lastCustom)
        }
        isOpen = true
    }
}

struct ColorEditor: View {
    let pick: (RGBA) -> Void
    let done: () -> Void
    @State private var hue: Double
    @State private var saturation: Double
    @State private var brightness: Double
    @State private var opacity: Double
    @State private var sampled: (color: RGBA, values: [Double])?
    @State private var applied: RGBA?
    @Setting(PreferenceKey.recentCustomColors) private var recentData: Data

    init(initial: RGBA, pick: @escaping (RGBA) -> Void, done: @escaping () -> Void) {
        self.pick = pick
        self.done = done
        let c = NSColor(srgbRed: initial.r, green: initial.g, blue: initial.b, alpha: initial.a)
        _hue = State(initialValue: Double(c.hueComponent))
        _saturation = State(initialValue: Double(c.saturationComponent))
        _brightness = State(initialValue: Double(c.brightnessComponent))
        _opacity = State(initialValue: Double(initial.a))
    }

    private var color: Color { Color(hue: hue, saturation: saturation, brightness: brightness, opacity: opacity) }

    var body: some View {
        VStack(spacing: 12) {
            SaturationBrightnessField(hue: hue, saturation: $saturation, brightness: $brightness, released: done)
                .frame(width: 200, height: 140)
            ThemeSlider(
                value: $hue,
                track: LinearGradient(colors: (0...6).map { Color(hue: Double($0) / 6, saturation: 1, brightness: 1) }, startPoint: .leading, endPoint: .trailing)
            )
            .accessibilityLabel(Text("Hue"))
            ThemeSlider(
                value: $opacity,
                track: LinearGradient(colors: [color.opacity(0), color.opacity(1)], startPoint: .leading, endPoint: .trailing),
                checkerboard: true
            )
            .accessibilityLabel(Text("Opacity"))
            HStack {
                Button(action: sample) {
                    Image(systemName: "eyedropper")
                }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .themeTip("Pick a colour on screen", detail: "Click anywhere, including the image. Esc cancels.")
                .accessibilityLabel(Text("Pick a colour on screen"))
                Spacer()
                Circle().fill(color).frame(width: 22, height: 22)
                    .inkBorder(Circle(), width: 2)
            }
            .frame(width: 200)
            let recent = RecentColors.decode(recentData)
            if !recent.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recent colours")
                        .font(.scaled(11, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                    HStack(spacing: 0) {
                        ForEach(recent, id: \.hex) { swatch in
                            Swatch(color: swatch, isSelected: swatch.hex == current.hex, name: swatch.hex) {
                                move(to: swatch)
                                done()
                            }
                        }
                    }
                }
                .frame(width: 200, alignment: .leading)
            }
        }
        .padding(16)
        .onDisappear {
            if let applied {
                recentData = RecentColors.encode(RecentColors.adding(applied, to: RecentColors.decode(recentData)))
            }
        }
        .onChange(of: hue) { commit() }
        .onChange(of: saturation) { commit() }
        .onChange(of: brightness) { commit() }
        .onChange(of: opacity) { commit() }
    }

    private var values: [Double] { [hue, saturation, brightness, opacity] }

    private var current: RGBA {
        if let sampled, sampled.values == values {
            return sampled.color
        }
        return RGBA(NSColor(hue: hue, saturation: saturation, brightness: brightness, alpha: opacity))
    }

    private func commit() {
        applied = current
        pick(current)
    }

    private func move(to color: RGBA) {
        let c = NSColor(srgbRed: color.r, green: color.g, blue: color.b, alpha: color.a)
        sampled = (color, [Double(c.hueComponent), Double(c.saturationComponent), Double(c.brightnessComponent), Double(color.a)])
        hue = Double(c.hueComponent)
        saturation = Double(c.saturationComponent)
        brightness = Double(c.brightnessComponent)
        opacity = Double(color.a)
        applied = color
        pick(color)
    }

    private func sample() {
        Task {
            guard let picked = await ColorSampler.sample(for: .pick) else {
                return
            }
            move(to: picked)
            done()
        }
    }
}

private struct SaturationBrightnessField: View {
    let hue: Double
    @Binding var saturation: Double
    @Binding var brightness: Double
    let released: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Color(hue: hue, saturation: 1, brightness: 1)
                LinearGradient(colors: [.white, .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
            }
            .inkBorder(RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .circular), width: 2)
            .overlay {
                Circle().fill(Color(hue: hue, saturation: saturation, brightness: brightness))
                    .frame(width: 14, height: 14)
                    .inkBorder(Circle(), width: 2, color: .white)
                    .padding(1)
                    .inkBorder(Circle(), width: 1)
                    .background {
                        if isFocused {
                            FocusRing(shape: Circle()).padding(-4).environment(\.colorScheme, .light)
                        }
                    }
                    .position(x: saturation * size.width, y: (1 - brightness) * size.height)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                saturation = min(max(drag.location.x / size.width, 0), 1)
                brightness = 1 - min(max(drag.location.y / size.height, 0), 1)
            }
            .onEnded { _ in released() })
        }
        .focusable(interactions: .activate)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: [.down, .repeat]) { press in
            let fraction = press.modifiers.contains(.shift) ? 0.1 : 0.01
            switch press.key {
            case .leftArrow, .rightArrow:
                saturation = SliderStep.value(saturation, up: press.key == .rightArrow, fraction: fraction, in: 0...1)
            default:
                brightness = SliderStep.value(brightness, up: press.key == .upArrow, fraction: fraction, in: 0...1)
            }
            return .handled
        }
        .accessibilityRepresentation {
            VStack {
                Slider(value: $saturation, in: 0...1, step: 0.1) { Text("Saturation") }
                    .accessibilityValue(Text("\(percent(saturation)) percent"))
                Slider(value: $brightness, in: 0...1, step: 0.1) { Text("Brightness") }
                    .accessibilityValue(Text("\(percent(brightness)) percent"))
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Saturation and brightness"))
        }
    }

    private func percent(_ value: Double) -> Int { Int((value * 100).rounded()) }
}

struct ThemeSlider: View {
    static let snapDistance: CGFloat = 4

    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var track: LinearGradient?
    var checkerboard = false
    var width: CGFloat = 200
    var floating = false
    var defaultValue: Double?
    private var markedDefault: Double? {
        defaultValue.flatMap { $0 > range.lowerBound && $0 < range.upperBound ? $0 : nil }
    }
    var onEditingChanged: (Bool) -> Void = { _ in }
    var accessibilityValue: ((Double) -> String)?
    @State private var isDragging = false
    @State private var isOnDefault = false
    @State private var isStepping = false
    @State private var steppedValue: Double?
    @FocusState private var isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast

    private var increased: Bool { contrast == .increased }
    private var knob: CGFloat { floating ? 12 : 18 }

    private var fraction: Double { fraction(of: value) }

    private func fraction(of value: Double) -> Double {
        (min(max(value, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    private var trackHeight: CGFloat { track != nil ? 8 : floating ? 3 : 4 }

    var body: some View {
        ZStack(alignment: .leading) {
            trackView
            if let markedDefault {
                notch(at: markedDefault)
            }
            Circle().fill(.white)
                .inkBorder(Circle(), width: 1, color: floating && track == nil ? .clear : Color(hex: 0x16161A).opacity(increased ? 0.6 : 0.2))
                .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
                .frame(width: knob, height: knob)
                .background {
                    if isFocused, isEnabled {
                        FocusRing(shape: Circle()).padding(-4)
                    }
                }
                .offset(x: fraction * (width - knob))
        }
        .frame(width: width, height: knob)
        .opacity(isEnabled ? 1 : 0.45)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { drag in
                if !isDragging {
                    isDragging = true
                    isOnDefault = value == markedDefault
                    onEditingChanged(true)
                }
                let dragged = min(max((drag.location.x - knob / 2) / (width - knob), 0), 1)
                let snapped = SliderSnap.value(
                    range.lowerBound + dragged * (range.upperBound - range.lowerBound),
                    default: markedDefault, in: range, threshold: Self.snapDistance / (width - knob)
                )
                let onDefault = snapped == markedDefault
                if onDefault, !isOnDefault {
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                }
                isOnDefault = onDefault
                value = snapped
            }
            .onEnded { _ in
                isDragging = false
                onEditingChanged(false)
            })
        .focusable(interactions: .activate)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow], phases: .all) { press in
            guard press.phase != .up else {
                endStepping()
                return .handled
            }
            if !isStepping {
                isStepping = true
                onEditingChanged(true)
            }
            let up = press.key == .rightArrow || press.key == .upArrow
            let from = press.phase == .repeat ? steppedValue ?? value : value
            let stepped = SliderSnap.stepping(
                from: from, to: SliderStep.value(from, up: up, fraction: press.modifiers.contains(.shift) ? 0.1 : 0.01, in: range),
                default: markedDefault
            )
            steppedValue = stepped
            value = stepped
            return .handled
        }
        .onChange(of: isFocused) {
            if !isFocused {
                endStepping()
            }
        }
        .accessibilityRepresentation {
            Slider(value: accessibleValue, in: range, step: accessibleStep)
                .accessibilityValue(accessibilityValue.map { Text(verbatim: $0(value)) } ?? Text("\(Int((fraction * 100).rounded())) percent"))
        }
    }

    private var accessibleStep: Double { (range.upperBound - range.lowerBound) / 10 }

    private var accessibleValue: Binding<Double> {
        Binding {
            value
        } set: { new in
            value = abs(new - value) <= accessibleStep * 1.001 ? SliderSnap.stepping(from: value, to: new, default: markedDefault) : new
        }
    }

    private func notch(at defaultValue: Double) -> some View {
        let top = (knob / 2 + trackHeight / 2 + 1.5).rounded()
        let height = min(4, knob - top)
        let color: Color = floating ? .white.opacity(increased ? 1 : 0.5) : increased ? Theme.ink : Theme.tertiaryText
        return RoundedRectangle(cornerRadius: 1, style: .circular)
            .fill(color)
            .frame(width: 2, height: height)
            .offset(x: (knob / 2 + fraction(of: defaultValue) * (width - knob)).rounded() - 1, y: top + height / 2 - knob / 2)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var trackView: some View {
        if let track {
            ZStack {
                if checkerboard {
                    Canvas { ctx, size in
                        let cell: CGFloat = 4
                        for x in 0...Int(size.width / cell) {
                            for y in 0...Int(size.height / cell) where (x + y) % 2 == 0 {
                                ctx.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)), with: .color(.gray.opacity(0.4)))
                            }
                        }
                    }
                    .background(Color.white)
                }
                Capsule().fill(track)
            }
            .clipShape(Capsule())
            .inkBorder(Capsule(), width: 1, color: increased ? Theme.ink.opacity(0.6) : Theme.controlEdge)
            .frame(height: 8)
        } else if floating {
            let filled = knob / 2 + fraction * (width - knob)
            Capsule().fill(Color.white.opacity(increased ? 0.5 : 0.25))
                .overlay(alignment: .leading) {
                    Capsule().fill(Color.white).frame(width: filled)
                }
                .frame(height: 3)
        } else {
            let filled = knob / 2 + fraction * (width - knob)
            Capsule().fill(increased ? AnyShapeStyle(Theme.ink.opacity(0.35)) : AnyShapeStyle(Theme.quietTrack))
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.ink).frame(width: filled)
                }
                .frame(height: 4)
        }
    }

    private func endStepping() {
        guard isStepping else {
            return
        }
        isStepping = false
        steppedValue = nil
        onEditingChanged(false)
    }
}

private struct Swatch: View {
    let color: RGBA?
    let isSelected: Bool
    let name: String
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(color?.swiftUIColor ?? Theme.paper)
                if color == nil {
                    Rectangle().fill(Theme.red).frame(width: 2, height: 22).rotationEffect(.degrees(45))
                }
            }
            .inkBorder(Circle(), width: 2)
            .background(Circle().fill(Theme.line).offset(x: isSelected ? 2 : 0, y: isSelected ? 2 : 0))
            .frame(width: isSelected ? 22 : 18, height: isSelected ? 22 : 18)
            .frame(width: 26, height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.halo(radius: 13))
        .themeTip(name)
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.7), value: isSelected)
    }
}

struct ToolGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 4) {
            content
        }
        .padding(Theme.groupInset)
        .themeSurface(Theme.paper.opacity(0.5), glass: true, radius: Theme.Radius.panel, shadow: 3)
    }
}

struct Tile<Label: View>: View {
    let selected: Bool
    var tool = false
    let help: String
    var key: String?
    var detail: String?
    var isEnabled = true
    let action: () -> Void
    @ViewBuilder let label: Label

    init(selected: Bool, tool: Bool = false, help: LocalizedStringResource, key: String? = nil, detail: LocalizedStringResource? = nil, isEnabled: Bool = true, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.init(selected: selected, tool: tool, help: String(localized: help), key: key, detail: detail.map { String(localized: $0) }, isEnabled: isEnabled, action: action, label: label)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(selected: Bool, tool: Bool = false, help: S, key: String? = nil, detail: String? = nil, isEnabled: Bool = true, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.selected = selected
        self.tool = tool
        self.help = String(help)
        self.key = key
        self.detail = detail
        self.isEnabled = isEnabled
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) {
            label.frame(minWidth: 16, minHeight: 16)
        }
        .buttonStyle(ThemeButtonStyle(tool ? .tool : .toolbar, isOn: selected))
        .disabled(!isEnabled)
        .accessibilityLabel(Text(help))
        .themeTip(help, key: key, detail: detail)
    }
}
