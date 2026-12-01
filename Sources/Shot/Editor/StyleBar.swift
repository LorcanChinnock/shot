import ShotCore
import SwiftUI

struct StyleBarOverlay: View {
    @Bindable var model: EditorModel
    @State private var barSize: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var content: StyleBarContent? { model.isCanvasDragging ? nil : model.styleBarContent }

    var body: some View {
        GeometryReader { proxy in
            if let content {
                let origin = StyleBarPlacement.origin(
                    bar: barSize, mark: model.styleBarMark, in: proxy.size, bottom: model.canvasFootHeight
                )
                StyleBar(model: model, content: content)
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self, of: \.size) { barSize = $0 }
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { model.styleBarClearance = max(model.styleBarClearance, $0) }
                    .opacity(barSize == .zero ? 0 : 1)
                    .offset(x: origin.x, y: origin.y)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: content)
    }
}

@MainActor
protocol StyleBarEditing: AnyObject, Observable {
    var sizesText: Bool { get }
    var paletteColorRows: [StyleBarColorRow] { get }
    var paletteControlRows: [[StyleBarControl]] { get }
    var paletteColor: RGBA { get set }
    var paletteFill: RGBA? { get set }
    var paletteNoteTextColor: RGBA? { get }
    func setNoteTextColor(_ color: RGBA?)
    var paletteShownSize: CGFloat? { get }
    var paletteSizeChoices: [CGFloat] { get }
    func setShownSize(_ size: CGFloat)
    func canStepLineWidth(by steps: Int) -> Bool
    func stepLineWidth(by steps: Int)
    var paletteLineDash: LineDash? { get }
    func setLineDash(_ dash: LineDash)
    var paletteShape: BoxShape? { get }
    func setShape(_ shape: BoxShape)
    var palettePenLine: PenLine? { get }
    func setPenLine(_ penLine: PenLine)
    var paletteGlow: Bool? { get }
    func setGlow(_ on: Bool)
    var paletteRedaction: Redaction? { get }
    func setRedaction(_ redaction: Redaction)
    var paletteRedactionAmount: CGFloat { get }
    func setRedactionAmount(_ amount: CGFloat)
    var paletteSpotlight: SpotlightStyle? { get }
    func setSpotlightShape(_ shape: BoxShape)
    func setSpotlightLook(effect: SpotlightStyle.Effect, strength: Double)
    func setSpotlightSoftEdge(_ softEdge: Double)
    var paletteAlignment: TextAlign? { get }
    func setAlignment(_ alignment: TextAlign)
    var paletteVerticalAlignment: VerticalTextAlign? { get }
    func setVerticalAlignment(_ alignment: VerticalTextAlign)
    func lastCustom(forFill: Bool) -> RGBA?
    func pickCustom(_ color: RGBA, forFill: Bool)
    func lastCustomNoteText() -> RGBA?
    func pickCustomNoteText(_ color: RGBA)
    func beginColorPick()
    var canResetToolOptions: Bool { get }
    func resetToolOptions()
    func setDraggingStyle(_ dragging: Bool)
}

extension EditorModel: StyleBarEditing {}

struct StyleBar<Model: StyleBarEditing>: View {
    @Bindable var model: Model
    let content: StyleBarContent
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        HStack(alignment: .top, spacing: 8) {
            switch content {
            case .colorAndWidth: colorAndWidth
            case .redaction: redaction
            case .spotlight: spotlight
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .depth(.float, fill: solid ? AnyShapeStyle(Theme.group) : AnyShapeStyle(styleBarFill), radius: Theme.Radius.group)
        .overlay {
            if contrast == .increased {
                Color.clear.inkBorder(shape, width: 1, color: Theme.ink.opacity(0.6))
            }
        }
        .contentShape(shape)
        .contextMenu {
            Button("Reset Style", action: model.resetToolOptions)
                .disabled(!model.canResetToolOptions)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Style"))
    }

    private var solid: Bool { contrast == .increased || reduceTransparency }

    @ViewBuilder private var colorAndWidth: some View {
        let rows = model.paletteColorRows
        let controls = model.paletteControlRows
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: rowSpacing) {
            ForEach(rows.indices, id: \.self) { index in
                GridRow {
                    rowLabel(rows[index])
                    colorRow(rows[index])
                }
            }
        }
        StyleBarDivider(rows: max(rows.count, controls.count))
        VStack(alignment: .leading, spacing: rowSpacing) {
            ForEach(controls.indices, id: \.self) { index in
                HStack(spacing: 8) {
                    ForEach(controls[index].indices, id: \.self) { position in
                        control(controls[index][position])
                    }
                }
            }
        }
    }

    @ViewBuilder private func control(_ control: StyleBarControl) -> some View {
        switch control {
        case .width:
            stepper
        case .lineDash:
            if let dash = model.paletteLineDash {
                GlyphSegmented(selection: dash, options: LineDash.allCases.map { ($0, $0.title) }, choose: model.setLineDash) { dash, selected in
                    LineDashGlyph(dash: dash, color: StyleBarGlyph.color(selected: selected))
                }
                .accessibilityLabel(Text("Line style"))
            }
        case .penLine:
            if let penLine = model.palettePenLine {
                GlyphSegmented(selection: penLine, options: PenLine.allCases.map { ($0, $0.title) }, choose: model.setPenLine) { penLine, selected in
                    StyleBarGlyph(symbol: penLine.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Smooth or as drawn"))
            }
        case .glow:
            if let glow = model.paletteGlow {
                let tint = model.paletteColor
                Toggle("Glow", isOn: Binding(get: { glow }, set: { model.setGlow($0) }))
                    .toggleStyle(GlyphToggleStyle { on in
                        GlowGlyph(on: on, tint: tint.a == 0 ? nil : tint.swiftUIColor)
                    })
                    .labelsHidden()
                    .frame(height: 24)
                    .themeTip("Glow", detail: "Adds a soft glow in the mark's colour around it.")
            }
        case .outline:
            if let shape = model.paletteShape {
                GlyphSegmented(selection: shape, options: BoxShape.allCases.map { ($0, $0.title) }, choose: model.setShape) { shape, selected in
                    StyleBarGlyph(symbol: shape.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Shape"))
            }
        case .alignment:
            if let alignment = model.paletteAlignment {
                GlyphSegmented(selection: alignment, options: TextAlign.allCases.map { ($0, $0.title) }, choose: model.setAlignment) { alignment, selected in
                    StyleBarGlyph(symbol: alignment.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Alignment"))
            }
        case .verticalAlignment:
            if let vertical = model.paletteVerticalAlignment {
                GlyphSegmented(
                    selection: vertical, options: VerticalTextAlign.allCases.map { ($0, $0.title) }, choose: model.setVerticalAlignment
                ) { vertical, selected in
                    StyleBarGlyph(symbol: vertical.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Vertical alignment"))
            }
        }
    }

    @ViewBuilder private var redaction: some View {
        if let redaction = model.paletteRedaction {
            GlyphSegmented(
                selection: redaction, options: Redaction.allCases.map { ($0, $0.title) }, choose: model.setRedaction
            ) { redaction, selected in
                StyleBarGlyph(symbol: redaction == .blur ? "drop.halffull" : "square.grid.3x3", selected: selected)
            }
            .accessibilityLabel(Text("Blur or pixelate"))
            StyleBarDivider()
            slider(
                "Amount", value: model.paletteRedactionAmount, range: Redaction.amounts.lowerBound...Redaction.amounts.upperBound,
                default: Redaction.defaultAmount
            ) {
                model.setRedactionAmount($0)
            }
            .themeTip("Amount")
        }
    }

    @ViewBuilder private var spotlight: some View {
        if let spotlight = model.paletteSpotlight {
            GlyphSegmented(
                selection: spotlight.shape, options: BoxShape.spotlightShapes.map { ($0, $0.title) }, choose: model.setSpotlightShape
            ) { shape, selected in
                StyleBarGlyph(symbol: shape.symbol, selected: selected)
            }
            .accessibilityLabel(Text("Spotlight shape"))
            StyleBarDivider()
            GlyphSegmented(
                selection: spotlight.effect,
                options: SpotlightStyle.Effect.allCases.map { ($0, String(localized: "\($0.title) outside")) },
                choose: { model.setSpotlightLook(effect: $0, strength: spotlight.strength) }
            ) { effect, selected in
                StyleBarGlyph(symbol: effect == .darken ? "moon.fill" : "drop.halffull", selected: selected)
            }
            .accessibilityLabel(Text("Outside the spotlight"))
            StyleBarDivider()
            slider("Strength", value: spotlight.strength, range: SpotlightStyle.strengths, default: SpotlightStyle.defaultStrength) {
                model.setSpotlightLook(effect: spotlight.effect, strength: $0)
            }
            .themeTip("Strength", detail: "Applies to every spotlight in the image.")
            StyleBarDivider()
            slider("Soft edge", value: spotlight.softEdge, range: 0...1, default: SpotlightStyle.defaultSoftEdge, set: model.setSpotlightSoftEdge)
                .themeTip("Soft edge", detail: "Fades the spotlight into the dim.")
        }
    }

    private var labelColor: ContrastAware { ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink) }

    @ViewBuilder private func colorRow(_ row: StyleBarColorRow) -> some View {
        switch row {
        case .line, .outline, .text, .paper, .counter:
            swatches(
                selected: model.paletteColor, transparent: row.offersTransparent, clear: .clear, help: String(localized: "Custom colour"),
                lastCustom: model.lastCustom(forFill: false)
            ) {
                model.paletteColor = $0 ?? .clear
            } pickCustom: {
                model.pickCustom($0, forFill: false)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(row.title))
        case .fill:
            swatches(selected: model.paletteFill, transparent: true, clear: nil, help: String(localized: "Custom fill colour"), lastCustom: model.lastCustom(forFill: true)) {
                model.paletteFill = $0
            } pickCustom: {
                model.pickCustom($0, forFill: true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(row.title))
        case .noteText:
            let chosen = model.paletteNoteTextColor
            swatches(selected: chosen, help: String(localized: "Custom colour"), lastCustom: model.lastCustomNoteText(), matchesNone: false) { color in
                model.setNoteTextColor(color == chosen ? nil : color)
            } pickCustom: {
                model.pickCustomNoteText($0)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(row.title))
            .accessibilityValue(chosen == nil ? Text("Automatic") : Text(verbatim: ""))
        }
    }

    @ViewBuilder private func rowLabel(_ row: StyleBarColorRow) -> some View {
        let label = Text(row.title).font(Theme.small).foregroundStyle(labelColor).accessibilityHidden(true)
        if row == .noteText {
            label.themeTip(
                row.title,
                detail: String(localized: "With no colour chosen, the text is black or white, whichever reads better on the paper. Click the chosen colour again to go back to that.")
            )
        } else {
            label
        }
    }

    private func swatches(
        selected: RGBA?, transparent: Bool = false, clear: RGBA? = nil, help: String, lastCustom: RGBA?, matchesNone: Bool = true,
        choose: @escaping (RGBA?) -> Void, pickCustom: @escaping (RGBA) -> Void
    ) -> some View {
        let isClear = selected.map { $0.a == 0 } ?? matchesNone
        return HStack(spacing: 8) {
            ForEach(StyleBarSwatches.colors.indices, id: \.self) { index in
                let color = StyleBarSwatches.colors[index]
                StyleBarSwatch(color: color, name: PresetColorNames.all[index], selected: selected == color) {
                    choose(color)
                }
            }
            CustomColorButton(
                custom: selected.flatMap { StyleBarSwatches.contains($0) || $0.a == 0 ? nil : $0 },
                lastCustom: lastCustom,
                fallback: selected.flatMap { $0.a == 0 ? nil : $0 } ?? RGBA(1, 1, 1),
                help: help,
                pick: pickCustom,
                beginPicking: model.beginColorPick,
                editorShown: { _ in },
                compact: true
            )
            if transparent {
                StyleBarSwatch(color: nil, name: String(localized: "Transparent"), selected: isClear) { choose(clear) }
            }
        }
        .frame(height: 24)
    }

    private var stepper: some View {
        let sizesText = model.sizesText
        return StyleBarSizeBox(
            value: model.paletteShownSize,
            choices: model.paletteSizeChoices,
            label: sizesText ? String(localized: "Text size") : String(localized: "Line width"),
            down: sizesText ? String(localized: "Smaller") : String(localized: "Thinner"),
            up: sizesText ? String(localized: "Larger") : String(localized: "Thicker"),
            canStep: model.canStepLineWidth(by:),
            step: model.stepLineWidth(by:),
            set: model.setShownSize
        )
    }

    private func slider(
        _ title: LocalizedStringResource, value: Double, range: ClosedRange<Double>, default defaultValue: Double, set: @escaping (Double) -> Void
    ) -> some View {
        HStack(spacing: 6) {
            Text(title).font(Theme.small).foregroundStyle(labelColor).accessibilityHidden(true)
            ThemeSlider(value: Binding(get: { value }, set: set), range: range, width: 72, defaultValue: defaultValue, onEditingChanged: model.setDraggingStyle)
                .frame(height: 24)
                .accessibilityLabel(Text(title))
        }
    }
}

extension LineDash {
    var title: String {
        switch self {
        case .solid: String(localized: "Solid")
        case .dashed: String(localized: "Dashed")
        case .dotted: String(localized: "Dotted")
        }
    }
}

private struct LineDashGlyph: View {
    let dash: LineDash
    let color: ContrastAware

    private static let width: CGFloat = 2
    private static let length: CGFloat = 20

    var body: some View {
        let lengths = dash.pattern(width: Self.width, length: Self.length) ?? []
        Path { path in
            path.move(to: CGPoint(x: Self.width / 2, y: Self.width / 2))
            path.addLine(to: CGPoint(x: Self.width / 2 + Self.length, y: Self.width / 2))
        }
        .stroke(color, style: StrokeStyle(lineWidth: Self.width, lineCap: .round, dash: lengths))
        .frame(width: Self.length + Self.width, height: Self.width)
    }
}

private struct GlowGlyph: View {
    let on: Bool
    let tint: Color?
    @Environment(\.colorSchemeContrast) private var contrast

    private static let length: CGFloat = 12

    var body: some View {
        let line = Path { path in
            path.move(to: CGPoint(x: 5, y: 5))
            path.addLine(to: CGPoint(x: 5 + Self.length, y: 5))
        }
        ZStack {
            line.stroke(halo, style: StrokeStyle(lineWidth: 8, lineCap: .round))
            line.stroke(StyleBarGlyph.color(selected: on), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .frame(width: Self.length + 10, height: 10)
    }

    private var halo: Color {
        if on, let tint {
            return tint.opacity(contrast == .increased ? 0.6 : 0.4)
        }
        return Theme.ink.opacity(contrast == .increased ? 0.3 : 0.18)
    }
}

private let rowSpacing: CGFloat = 8

extension StyleBarColorRow {
    var title: String {
        switch self {
        case .line, .outline: String(localized: "Line")
        case .fill, .counter: String(localized: "Fill")
        case .text, .noteText: String(localized: "Text")
        case .paper: String(localized: "Background")
        }
    }
}

private struct StyleBarSizeBox: View {
    let value: CGFloat?
    let choices: [CGFloat]
    let label: String
    let down: String
    let up: String
    let canStep: (Int) -> Bool
    let step: (Int) -> Void
    let set: (CGFloat) -> Void
    @State private var typed = ""
    @FocusState private var editing: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    private static func format(_ size: CGFloat?) -> String {
        size.map { Double($0).formatted(.number.precision(.fractionLength(0...1)).grouping(.never)) } ?? ""
    }

    var body: some View {
        let track = RoundedRectangle(cornerRadius: 8, style: .circular)
        HStack(spacing: 0) {
            arrow("chevron.down", help: down, by: -1)
            arrow("chevron.up", help: up, by: 1)
            field
            menu
        }
        .padding(2)
        .background(Theme.fieldFill, in: track)
        .overlay {
            if contrast == .increased {
                Color.clear.inkBorder(track, width: 1, color: Theme.ink.opacity(0.6))
            }
        }
        .onKeyPress(keys: [.upArrow, .downArrow], phases: [.down, .repeat]) { press in
            stepAndShow(press.key == .upArrow ? 1 : -1)
            return .handled
        }
        .onAppear { typed = Self.format(value) }
        .onChange(of: value) { typed = Self.format(value) }
        .onChange(of: editing) {
            if !editing {
                commit()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
    }

    private var field: some View {
        TextField(text: $typed, prompt: Text(verbatim: "–")) {
            Text(label)
        }
        .textFieldStyle(.plain)
        .font(.scaled(11, weight: .semibold))
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .foregroundStyle(StyleBarGlyph.color(selected: true))
        .frame(width: 30, height: 20)
        .focused($editing)
        .onSubmit {
            commit()
            editing = false
        }
        .onExitCommand {
            typed = Self.format(value)
            editing = false
        }
        .themeTip(label)
        .accessibilityLabel(Text(label))
        .accessibilityValue(value == nil ? Text("Mixed sizes") : Text(verbatim: Self.format(value)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: stepAndShow(1)
            case .decrement: stepAndShow(-1)
            @unknown default: break
            }
        }
    }

    private var menu: some View {
        ThemeDropdown(
            title: "Sizes",
            entries: choices.map { size in
                .item(Self.format(size), selected: value.map { abs(size - $0) < 0.01 } ?? false) { set(size) }
            }
        ) {
            Image(systemName: "chevron.up.chevron.down")
                .font(.scaled(8, weight: .bold))
                .foregroundStyle(StyleBarGlyph.color(selected: false))
                .frame(width: 12, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.halo(radius: 6))
        .themeTip("Sizes")
    }

    private func arrow(_ symbol: String, help: String, by steps: Int) -> some View {
        Button {
            stepAndShow(steps)
        } label: {
            StyleBarGlyph(symbol: symbol, selected: false)
                .frame(width: 18, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.halo(radius: 6))
        .disabled(!canStep(steps))
        .opacity(canStep(steps) ? 1 : 0.35)
        .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
            stepAndShow(press.key == .rightArrow ? 1 : -1)
            return .handled
        }
        .accessibilityHidden(true)
        .themeTip(help)
    }

    private func stepAndShow(_ steps: Int) {
        typed = Self.format(value)
        step(steps)
    }

    private func commit() {
        if let size = SizeInput.parse(typed), size != value, Self.format(size) != Self.format(value) {
            set(size)
        }
        typed = Self.format(value)
    }
}

private let styleBarFill = Color(light: .white.opacity(0.97), dark: Color(hex: 0x2C2C30).opacity(0.97))

private struct GlyphSegmented<Value: Hashable, Glyph: View>: View {
    let selection: Value
    let options: [(Value, String)]
    let choose: (Value) -> Void
    @ViewBuilder let glyph: (Value, Bool) -> Glyph

    var body: some View {
        ThemeSegmented(
            selection: Binding(get: { selection }, set: { choose($0) }),
            options: options.map { (value: $0.0, label: $0.1) },
            glyphSize: CGSize(width: 26, height: 20),
            glyph: glyph
        )
    }
}

private struct StyleBarGlyph: View {
    let symbol: String
    let selected: Bool

    var body: some View {
        Image(systemName: symbol).font(.scaled(11, weight: .semibold)).foregroundStyle(Self.color(selected: selected))
    }

    static func color(selected: Bool) -> ContrastAware {
        selected ? ContrastAware(standard: Theme.ink, increased: Theme.ink) : ContrastAware(standard: Theme.ink.opacity(0.85), increased: Theme.ink)
    }
}

private struct StyleBarDivider: View {
    var rows = 1

    var body: some View {
        Rectangle()
            .fill(Theme.controlEdge)
            .frame(width: 1, height: CGFloat(rows) * 24 + CGFloat(rows - 1) * rowSpacing - 6)
            .padding(.vertical, 3)
            .accessibilityHidden(true)
    }
}

private struct StyleBarSwatch: View {
    let color: RGBA?
    let name: String
    let selected: Bool
    let action: () -> Void
    @FocusState private var focused: Bool

    private static let edge = Color(light: .black.opacity(0.12), dark: .white.opacity(0.18))

    var body: some View {
        Button(action: action) {
            Group {
                if let color {
                    Circle().fill(color.swiftUIColor)
                } else {
                    Checkerboard().clipShape(Circle())
                }
            }
            .overlay {
                if !selected {
                    Circle().strokeBorder(Self.edge, lineWidth: 1)
                }
            }
            .frame(width: 20, height: 20)
            .background {
                if selected {
                    Color.clear.inkBorder(Circle(), width: 1.5, color: Theme.ink).padding(-3.5)
                }
            }
            .background {
                if focused {
                    Color.clear.inkBorder(Circle(), width: 4, color: Theme.focusRing).padding(selected ? -7.5 : -4)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .themeTip(name)
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
