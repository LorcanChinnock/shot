import CoreGraphics
import Foundation

public struct AnnotationPalette: Equatable, Sendable {
    public var style: EditorStyle
    public var editingText: Annotation?
    public var editingTextIsNew: Bool
    public var editingSelection: Range<Int>?
    public var selection: Annotation?
    public var tool: EditorTool?
    public var scale: CGFloat
    public var imageLength: CGFloat
    public var sharedSpotlight: SpotlightStyle?

    public init(
        style: EditorStyle, editingText: Annotation?, editingTextIsNew: Bool, editingSelection: Range<Int>? = nil, selection: Annotation?,
        tool: EditorTool?, scale: CGFloat, imageLength: CGFloat, sharedSpotlight: SpotlightStyle?
    ) {
        self.style = style
        self.editingText = editingText
        self.editingTextIsNew = editingTextIsNew
        self.editingSelection = editingSelection
        self.selection = selection
        self.tool = tool
        self.scale = scale
        self.imageLength = imageLength
        self.sharedSpotlight = sharedSpotlight
    }

    private var shown: Annotation? { editingText ?? selection }

    public var stylesNextAnnotation: Bool {
        selection == nil || tool != .select
    }

    public var color: RGBA {
        editingText?.color ?? selection?.mainColor ?? nextColor
    }

    public var nextColor: RGBA {
        get {
            let defaults = EditorStyle()
            let (color, fallback) = switch tool {
            case .note, .callout: (style.noteColor, defaults.noteColor)
            case .highlight: (style.highlightColor, defaults.highlightColor)
            case .select, .hand, .arrow, .line, .shape, .pen, .text, .spotlight, .redact, .counter, .crop, nil: (style.color, defaults.color)
            }
            guard color.a == 0, let row = tool.flatMap(StyleBarColorRow.row(for:)), !row.offersTransparent else {
                return color
            }
            return tool == .shape ? style.fill.flatMap { $0.a > 0 ? $0 : nil } ?? fallback : fallback
        }
        set {
            switch tool {
            case .note, .callout: style.noteColor = newValue
            case .highlight: style.highlightColor = newValue
            case .select, .hand, .arrow, .line, .shape, .pen, .text, .spotlight, .redact, .counter, .crop, nil: style.color = newValue
            }
        }
    }

    public mutating func setColor(_ color: RGBA) {
        if let text = editingText {
            editingText?.color = color
            editingText?.noteTextColor = nil
            if editingTextIsNew {
                if case .note = text.kind {
                    style.noteColor = color
                } else {
                    style.color = color
                }
            }
            return
        }
        if selection?.isFilled == true {
            selection?.fill = color
        }
        selection?.color = color
        selection?.noteTextColor = nil
        if stylesNextAnnotation {
            nextColor = color
        }
    }

    public var finish: ShapeFinish? {
        guard let shown else {
            return tool == .shape ? (style.fill == nil ? .outline : .filled) : nil
        }
        return shown.supportsFill ? (shown.isFilled ? .filled : .outline) : nil
    }

    public mutating func setFinish(_ finish: ShapeFinish) {
        let visible = color.a > 0 ? color : EditorStyle().color
        if selection?.supportsFill == true {
            selection?.color = visible
            selection?.fill = finish == .filled ? visible : nil
        }
        if stylesNextAnnotation {
            if tool == .shape {
                nextColor = visible
            }
            style.fill = finish == .filled ? nextColor : nil
        }
    }

    public var colorRow: StyleBarColorRow? {
        guard showsStyle else {
            return nil
        }
        return shown.map { StyleBarColorRow.row(for: $0) } ?? tool.flatMap(StyleBarColorRow.row(for:))
    }

    public var controls: [StyleBarControl] {
        guard showsStyle else {
            return []
        }
        let offered: [(StyleBarControl, Bool)] = [
            (.finish, finish != nil), (.width, true), (.calloutOutline, offersCalloutOutline), (.outline, shape != nil), (.lineDash, lineDash != nil),
            (.penLine, penLine != nil),
            (.glow, glow != nil), (.alignment, alignment != nil), (.verticalAlignment, verticalAlignment != nil),
        ]
        return offered.filter(\.1).map(\.0)
    }

    public mutating func pickCustom(_ color: RGBA) {
        setColor(color)
        style.customColors[customSlot] = color
    }

    public var lastCustom: RGBA? { style.customColors[customSlot] }

    public var customSlot: ColorSlot { ColorSlot(shown: shown, tool: tool) }

    public var showsStyle: Bool {
        editingText != nil || (selection?.takesColorAndWidth ?? tool?.takesColorAndWidth ?? false)
    }

    public var sizesText: Bool {
        shown?.sizesText ?? tool?.sizesText ?? false
    }

    public var lineWidth: CGFloat { style.width * scale }

    public var shownWidth: CGFloat {
        shown.map { $0.lineWidth / scale } ?? style.width
    }

    public var sizeKind: EditorStyle.SizeKind {
        switch shown?.kind {
        case .text: return .text
        case .note: return .note
        case .counter: return .counter
        case nil:
            switch tool {
            case .text: return .text
            case .note, .callout: return .note
            case .counter: return .counter
            default: return .line
            }
        default: return .line
        }
    }

    public var shownSize: CGFloat? {
        guard let target = sizeTarget else {
            return EditorStyle.shownSize(width: shownWidth, sizing: sizeKind)
        }
        return target.shown.map { points(pixels: $0) }
    }

    public var sizeChoices: [CGFloat] {
        EditorStyle.widths.map { EditorStyle.shownSize(width: $0, sizing: sizeKind) }
    }

    public mutating func stepLineWidth(by steps: Int) {
        guard let target = sizeTarget else {
            if let next = EditorStyle.step(from: shownWidth, up: steps > 0) {
                setLineWidth(points: next)
            }
            return
        }
        guard let reference = target.reference, let next = nextSize(after: points(pixels: reference), up: steps > 0) else {
            return
        }
        setTextRuns(target.runs.mapping(in: target.range) { fitted($0 * pixels(points: next) / reference) })
    }

    public mutating func setShownSize(_ size: CGFloat) {
        guard let target = sizeTarget else {
            setLineWidth(points: EditorStyle.width(forShownSize: size, sizing: sizeKind))
            return
        }
        let wanted = fitted(pixels(points: size))
        if target.isPart {
            setTextRuns(target.runs.setting(wanted, in: target.range))
        } else if let reference = target.reference {
            setTextRuns(target.runs.mapping(in: target.range) { fitted($0 * wanted / reference) })
        }
    }

    private struct SizeTarget {
        var runs: TextRuns
        var range: Range<Int>
        var isPart: Bool
        var shown: CGFloat?
        var reference: CGFloat? { shown ?? runs.largest(in: range) }
    }

    private var sizeTarget: SizeTarget? {
        guard let shown, let runs = shown.textRuns else {
            return nil
        }
        let whole = 0..<runs.length
        let selected = editingText == nil ? nil : editingSelection.map { $0.clamped(to: whole) }
        if let selected, !selected.isEmpty, selected != whole {
            return SizeTarget(runs: runs, range: selected, isPart: true, shown: runs.uniformSize(in: selected))
        }
        guard !runs.isUniform else {
            return nil
        }
        let caret = selected.flatMap { $0.isEmpty ? runs.caretSize(at: $0.lowerBound) : nil }
        return SizeTarget(runs: runs, range: whole, isPart: false, shown: caret)
    }

    private func points(pixels: CGFloat) -> CGFloat {
        let points = sizeKind == .note ? (pixels - 8) / scale + 8 : pixels / scale
        return (points * 100).rounded() / 100
    }

    private func pixels(points size: CGFloat) -> CGFloat {
        sizeKind == .note ? (size - 8) * scale + 8 : size * scale
    }

    private func fitted(_ pixels: CGFloat) -> CGFloat {
        let choices = sizeChoices
        let size = min(max(points(pixels: pixels), choices[0]), choices[choices.count - 1])
        return self.pixels(points: (size * 2).rounded() / 2)
    }

    private func nextSize(after size: CGFloat, up: Bool) -> CGFloat? {
        let tolerance: CGFloat = 0.01
        return up ? sizeChoices.first { $0 > size + tolerance } : sizeChoices.last { $0 < size - tolerance }
    }

    private mutating func setTextRuns(_ runs: TextRuns) {
        if editingText != nil {
            editingText?.setTextRuns(runs)
        } else {
            selection?.setTextRuns(runs)
        }
    }

    private mutating func makeTextOneSize() {
        guard let target = editingText ?? selection, let runs = target.textRuns, let largest = runs.largest, !runs.isUniform else {
            return
        }
        setTextRuns(TextRuns(length: runs.length, size: largest))
    }

    public mutating func setLineWidth(points: CGFloat) {
        let width = points * scale
        if editingText != nil {
            editingText?.setLineWidth(width)
            if editingTextIsNew {
                style.width = points
            }
            return
        }
        selection?.setLineWidth(width)
        if stylesNextAnnotation {
            style.width = points
        }
    }

    public var lineDash: LineDash? {
        if let shown {
            return shown.takesLineDash ? shown.lineDash : nil
        }
        return tool?.takesLineDash == true ? style.lineDash : nil
    }

    public mutating func setLineDash(_ dash: LineDash) {
        selection?.lineDash = dash
        if stylesNextAnnotation {
            style.lineDash = dash
        }
    }

    public var glow: Bool? {
        if let shown {
            return shown.takesGlow ? shown.glows : nil
        }
        return tool?.takesGlow == true ? style.glow : nil
    }

    public mutating func setGlow(_ on: Bool) {
        if selection?.takesGlow == true {
            selection?.setGlow(on, scale: scale)
        }
        if stylesNextAnnotation {
            style.glow = on
        }
    }

    public var offersCalloutOutline: Bool {
        shown.map(\.isCallout) ?? (tool == .callout)
    }

    public var calloutOutline: RGBA? {
        if let shown {
            return shown.calloutOutline
        }
        return style.calloutOutline
    }

    public mutating func setCalloutOutline(_ outline: RGBA?) {
        if editingText?.isCallout == true {
            editingText?.calloutOutline = outline
            if editingTextIsNew {
                style.calloutOutline = outline
            }
            return
        }
        if selection?.isCallout == true {
            selection?.calloutOutline = outline
        }
        if stylesNextAnnotation {
            style.calloutOutline = outline
        }
    }

    public var shape: BoxShape? {
        if let selection {
            guard case let .shape(shape, _) = selection.kind else {
                return nil
            }
            return shape
        }
        return tool == .shape ? style.shape : nil
    }

    public mutating func setShape(_ shape: BoxShape) {
        if case let .shape(_, rect) = selection?.kind {
            selection?.kind = .shape(shape, rect: rect)
        }
        if stylesNextAnnotation {
            style.shape = shape
        }
    }

    public var penLine: PenLine? {
        tool == .pen && stylesNextAnnotation ? style.penLine : nil
    }

    public mutating func setPenLine(_ penLine: PenLine) {
        style.penLine = penLine
    }

    public var redaction: Redaction? {
        if let selection {
            return selection.redaction
        }
        return tool == .redact ? style.redaction : nil
    }

    public mutating func setRedaction(_ redaction: Redaction) {
        selection?.setRedaction(redaction)
        if stylesNextAnnotation {
            style.redaction = redaction
        }
    }

    public var redactionAmount: CGFloat {
        selection?.redactionAmount(imageLength: imageLength) ?? style.redactionAmount
    }

    public mutating func setRedactionAmount(_ amount: CGFloat) {
        selection?.setRedactionAmount(amount)
        if stylesNextAnnotation {
            style.redactionAmount = amount
        }
    }

    public var nextSpotlightStyle: SpotlightStyle {
        let shared = sharedSpotlight ?? style.spotlight
        return SpotlightStyle(shape: style.spotlight.shape, effect: shared.effect, strength: shared.strength, softEdge: style.spotlight.softEdge)
    }

    public var spotlight: SpotlightStyle? {
        if let selection {
            guard case let .spotlight(_, style) = selection.kind else {
                return nil
            }
            return style
        }
        return tool == .spotlight ? nextSpotlightStyle : nil
    }

    public mutating func setSpotlightShape(_ shape: BoxShape) {
        selection?.restyleSpotlight { $0.shape = shape }
        if stylesNextAnnotation {
            style.spotlight.shape = shape
        }
    }

    public mutating func setSpotlightSoftEdge(_ softEdge: Double) {
        selection?.restyleSpotlight { $0.softEdge = softEdge }
        if stylesNextAnnotation {
            style.spotlight.softEdge = softEdge
        }
    }

    public var alignment: TextAlign? {
        if let shown {
            return shown.alignsText ? shown.alignment : nil
        }
        switch tool {
        case .text: return style.alignment
        case .note, .callout: return style.noteAlignment
        default: return nil
        }
    }

    public mutating func setAlignment(_ alignment: TextAlign) {
        if editingText != nil {
            editingText?.alignment = alignment
            if editingTextIsNew {
                setNextAlignment(alignment)
            }
            return
        }
        selection?.alignment = alignment
        if stylesNextAnnotation {
            setNextAlignment(alignment)
        }
    }

    private var alignsNote: Bool {
        if let shown {
            if case .note = shown.kind { return true }
            return false
        }
        return tool?.placesNotes == true
    }

    private mutating func setNextAlignment(_ alignment: TextAlign) {
        if alignsNote {
            style.noteAlignment = alignment
        } else {
            style.alignment = alignment
        }
    }

    public var verticalAlignment: VerticalTextAlign? {
        if let shown {
            guard case .note = shown.kind else {
                return nil
            }
            return shown.verticalAlignment
        }
        return tool?.placesNotes == true ? style.verticalAlignment : nil
    }

    public mutating func setVerticalAlignment(_ alignment: VerticalTextAlign) {
        if editingText != nil {
            editingText?.verticalAlignment = alignment
            if editingTextIsNew {
                style.verticalAlignment = alignment
            }
            return
        }
        selection?.verticalAlignment = alignment
        if stylesNextAnnotation {
            style.verticalAlignment = alignment
        }
    }

    public mutating func takeStyleOfSelection() {
        guard editingText == nil, let picked = selection, stylesNextAnnotation else {
            return
        }
        setColor(picked.mainColor)
        if picked.supportsFill {
            style.fill = picked.isFilled ? picked.mainColor : nil
        }
        if picked.takesColorAndWidth {
            setLineWidth(points: picked.lineWidth / scale)
        }
        if let lineDash {
            setLineDash(lineDash)
        }
        if let glow {
            setGlow(glow)
        }
        if picked.isCallout {
            setCalloutOutline(picked.calloutOutline)
        }
        if let shape {
            setShape(shape)
        }
        if let redaction {
            setRedaction(redaction)
            setRedactionAmount(redactionAmount)
        }
        if let spotlight {
            setSpotlightShape(spotlight.shape)
            setSpotlightSoftEdge(spotlight.softEdge)
        }
        if let alignment {
            setAlignment(alignment)
        }
        if let verticalAlignment {
            setVerticalAlignment(verticalAlignment)
        }
        selection = picked
    }

    public var offersReset: Bool {
        showsStyle || redaction != nil || spotlight != nil || selection?.offersEdge == true
    }

    public var canReset: Bool {
        guard offersReset else {
            return false
        }
        var reset = self
        reset.reset()
        if selection?.isLocked == true {
            reset.selection = selection
        }
        return reset != self
    }

    public mutating func reset() {
        let defaults = EditorStyle()
        if showsStyle {
            switch customSlot {
            case .note: setColor(defaults.noteColor)
            case .highlight: setColor(defaults.highlightColor)
            case .stroke, .fill, .noteText: setColor(defaults.color)
            }
            makeTextOneSize()
            setLineWidth(points: defaults.width)
            if finish != nil {
                setFinish(.outline)
            }
        }
        if lineDash != nil {
            setLineDash(defaults.lineDash)
        }
        if glow != nil {
            setGlow(defaults.glow)
        }
        if offersCalloutOutline {
            setCalloutOutline(defaults.calloutOutline)
        }
        if shape != nil {
            setShape(defaults.shape)
        }
        if penLine != nil {
            setPenLine(defaults.penLine)
        }
        if redaction != nil {
            setRedaction(defaults.redaction)
            setRedactionAmount(defaults.redactionAmount)
        }
        if spotlight != nil {
            setSpotlightShape(defaults.spotlight.shape)
            setSpotlightSoftEdge(defaults.spotlight.softEdge)
            selection?.restyleSpotlight { $0.effect = defaults.spotlight.effect; $0.strength = defaults.spotlight.strength }
            style.spotlight.effect = defaults.spotlight.effect
            style.spotlight.strength = defaults.spotlight.strength
            if sharedSpotlight != nil {
                sharedSpotlight?.effect = defaults.spotlight.effect
                sharedSpotlight?.strength = defaults.spotlight.strength
            }
        }
        if alignment != nil {
            setAlignment(alignsNote ? defaults.noteAlignment : defaults.alignment)
        }
        if verticalAlignment != nil {
            setVerticalAlignment(defaults.verticalAlignment)
        }
        resetEdge()
    }

    private mutating func resetEdge() {
        guard let picked = selection, picked.offersEdge, !picked.isLocked else {
            return
        }
        if picked.isSticker, let defaults = picked.editorDefaultStyle(scale: scale) {
            selection?.style = defaults
        } else {
            selection?.style = picked.styleWithEdge(false, scale: scale)
        }
    }
}
