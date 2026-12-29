import AppKit
import Observation
import ShotCore

extension EditorTool {
    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .hand: "hand.raised"
        case .arrow: "arrow.up.right"
        case .line: "line.diagonal"
        case .shape: "square.on.circle"
        case .pen: "scribble"
        case .text: "textformat"
        case .note: "note.text"
        case .callout: "bubble.left"
        case .highlight: "highlighter"
        case .spotlight: "flashlight.on.fill"
        case .redact: "eye.slash"
        case .counter: "1.circle"
        case .crop: "crop"
        }
    }

    var summary: String {
        switch self {
        case .select: String(localized: "Click an annotation to move, resize or restyle it.")
        case .hand: String(localized: "Drag to move around when zoomed in.")
        case .arrow: String(localized: "Drag to point at something.")
        case .line: String(localized: "Drag to draw a straight line.")
        case .shape: String(localized: "Drag to draw a box, circle, star or other shape, outlined or filled.")
        case .pen: String(localized: "Drag to draw freehand.")
        case .text: String(localized: "Click to type a label, or drag out a box for text that wraps.")
        case .note: String(localized: "Drag to add a sticky note.")
        case .callout: String(localized: "Press on something, drag to where the words go, then type.")
        case .highlight: String(localized: "Drag over text to highlight it. Hold Shift for a straight line.")
        case .spotlight: String(localized: "Drag to dim or blur everything outside an area.")
        case .redact: String(localized: "Drag over private details to blur or pixelate them.")
        case .counter: String(localized: "Click to add numbered steps: 1, 2, 3…")
        case .crop: String(localized: "Drag the handles to choose the area to keep, of the whole picture or the placed image selected. Return applies it, Esc cancels.")
        }
    }
}

enum EditorButton {
    case copy, save, share
}

@MainActor
@Observable
final class EditorModel {

    let fileURL: URL
    let scale: CGFloat
    private(set) var version: URL?
    private(set) var pristine: URL?
    private(set) var canRevert = false
    private(set) var document: EditorDocument
    var tool: EditorTool {
        didSet {
            let imageToCrop = tool == .crop && oldValue != .crop ? (pendingCropImage ?? croppableSelection) : nil
            pendingCropImage = nil
            commitPendingText?()
            if tool != .select {
                selectedID = nil
            }
            if tool == .crop, oldValue != .crop {
                beginCrop(from: oldValue, image: imageToCrop)
            } else if oldValue == .crop, tool != .crop {
                finishCrop()
            }
            rememberStyle { $0.tool = tool }
        }
    }
    var color: RGBA {
        didSet { rememberStyle { $0.color = color } }
    }
    var noteColor: RGBA {
        didSet { rememberStyle { $0.noteColor = noteColor } }
    }
    var highlightColor: RGBA {
        didSet { rememberStyle { $0.highlightColor = highlightColor } }
    }
    var fill: RGBA? {
        didSet { rememberStyle { $0.fill = fill } }
    }
    var lineDash: LineDash {
        didSet { rememberStyle { $0.lineDash = lineDash } }
    }
    var shape: BoxShape {
        didSet { rememberStyle { $0.shape = shape } }
    }
    var redaction: Redaction {
        didSet { rememberStyle { $0.redaction = redaction } }
    }
    var redactionAmount: CGFloat {
        didSet { rememberStyle { $0.redactionAmount = redactionAmount } }
    }
    var spotlight: SpotlightStyle {
        didSet { rememberStyle { $0.spotlight = spotlight } }
    }
    var alignment: TextAlign {
        didSet { rememberStyle { $0.alignment = alignment } }
    }
    var noteAlignment: TextAlign {
        didSet { rememberStyle { $0.noteAlignment = noteAlignment } }
    }
    var verticalAlignment: VerticalTextAlign {
        didSet { rememberStyle { $0.verticalAlignment = verticalAlignment } }
    }
    var penLine: PenLine {
        didSet { rememberStyle { $0.penLine = penLine } }
    }
    var calloutOutline: RGBA? {
        didSet { rememberStyle { $0.calloutOutline = calloutOutline } }
    }
    var glow: Bool {
        get { EditorStyle(objectStyles: objectStyles).glow }
        set {
            var style = EditorStyle(objectStyles: objectStyles)
            style.glow = newValue
            let mark = style.objectStyles[.mark]
            objectStyles[.mark] = mark
            rememberStyle { $0.objectStyles[.mark] = mark }
        }
    }
    private(set) var customColors: [ColorSlot: RGBA]
    var width: CGFloat {
        didSet { rememberStyle { $0.width = width } }
    }
    private var objectStyles: [StyleKind: ObjectStyle]
    private var newCaptureSettingChanges = 0
    var cropDraft: CGRect?
    var cropAspect: CropAspect = CropAspect(rawValue: UserDefaults.standard.string(forKey: PreferenceKey.editorCropAspect) ?? "") ?? .free {
        didSet { UserDefaults.standard.set(cropAspect.rawValue, forKey: PreferenceKey.editorCropAspect) }
    }
    @ObservationIgnored private var toolBeforeCrop = EditorTool.select
    private(set) var cropImageID: UUID?
    @ObservationIgnored private var pendingCropImage: UUID?
    var selectedIDs: Set<UUID> = []
    var selectedID: UUID? {
        get { selectedIDs.count == 1 ? selectedIDs.first : nil }
        set { selectedIDs = newValue.map { [$0] } ?? [] }
    }
    var revealedID: UUID?
    private(set) var showsLayers = false
    var showsImagePicker = false
    var showsStickerPicker = false {
        didSet {
            if showsStickerPicker, !oldValue {
                lastStickerCenter = nil
            }
        }
    }
    @ObservationIgnored private var lastStickerCenter: CGPoint?
    @ObservationIgnored @Setting(PreferenceKey.editorRecentStickers) private var storedRecentStickers: String
    @ObservationIgnored var visibleImageRect: (() -> CGRect?)?
    @ObservationIgnored var showCharacterPalette: (() -> Void)?
    private(set) var showsStylePanel = false
    var editingText: Annotation?
    var editingSelection: Range<Int>?
    var isDirty: Bool { history.isDirty }
    @ObservationIgnored private var isSaving = false
    let confirmations = ActionConfirmations<EditorButton>()
    @ObservationIgnored private let sharer = ImageSharer()
    @ObservationIgnored var editTextOnCanvas: ((UUID) -> Void)?
    var commitPendingText: (() -> Void)?
    var zoom: CGFloat = 1
    var styleBarMark: CGRect?
    var isCanvasDragging = false
    var styleBarClearance: CGFloat = 0
    var canvasFootHeight: CGFloat = 0
    var canvasFootLeading: CGSize = .zero
    var cropBarClearance: CGFloat = 0
    private(set) var history: EditHistory
    private var isDraggingStyle = false
    @ObservationIgnored private var isLoadingDesktopPicture = false

    init(
        fileURL: URL, image: CGImage, scale: CGFloat, windowShadow: Bool = false, style: EditorStyle = Preferences().editorStyle,
        newCaptureStyle: CopiedStyle? = nil, layers: EditorSnapshot? = nil, version: URL? = nil, pristine: URL? = nil
    ) {
        self.fileURL = fileURL
        self.pristine = layers == nil ? nil : pristine
        canRevert = layers != nil && pristine != nil && version == fileURL
        self.scale = scale
        self.version = layers == nil ? nil : version
        var document = EditorDocument(base: image, background: EditorDocument.defaultBackground(for: ImageFormat(fileExtension: fileURL.pathExtension)))
        document.hasWindowShadow = windowShadow
        if let layers {
            document.restore(layers)
        }
        self.document = document
        history = EditHistory(saved: document.snapshot)
        tool = style.tool
        color = style.color
        noteColor = style.noteColor
        highlightColor = style.highlightColor
        fill = style.fill
        lineDash = style.lineDash
        shape = style.shape
        redaction = style.redaction
        redactionAmount = style.redactionAmount
        spotlight = style.spotlight
        alignment = style.alignment
        noteAlignment = style.noteAlignment
        verticalAlignment = style.verticalAlignment
        penLine = style.penLine
        calloutOutline = style.calloutOutline
        customColors = style.customColors
        width = style.width
        objectStyles = style.objectStyles
        if let newCaptureStyle {
            self.document.applyNewCaptureStyle(newCaptureStyle, scale: scale, margin: canvasMargin)
            history.setSaved(self.document.snapshot)
        }
        loadDesktopPictureIfNeeded()
    }

    private func rememberStyle(_ change: (inout EditorStyle) -> Void) {
        Preferences.changeEditorStyle(change)
    }

    var selection: Annotation? {
        selectedID.flatMap { id in document.annotations.first { $0.id == id } }
    }

    var canvasHint: CanvasHint? {
        CanvasHint.hint(tool: tool, selection: document.annotations.filter { selectedIDs.contains($0.id) }, isTyping: editingText != nil)
    }

    var layers: [Annotation] { document.annotations.reversed() }

    var layerRows: [LayerRow] {
        layers.map {
            LayerRow(id: $0.id, name: $0.layerName, symbol: $0.layerSymbol, isHidden: $0.isHidden, isLocked: $0.isLocked, isImage: $0.isCroppableImage, isCropped: $0.imageCrop != nil)
        }
    }

    var frameRow: FrameRow? {
        document.frameCrop.map { crop in
            let isSelected = tool == .crop && cropImageID == nil
            let size = isSelected && cropDraft != nil ? cropKeptSize : crop.integral.intersection(document.contentRect).size
            return FrameRow(isHidden: document.isFrameCropHidden, isSelected: isSelected, detail: FrameRowDetail.label(for: size))
        }
    }

    func toggleLayers() {
        showsLayers.toggle()
        if showsLayers {
            showsStylePanel = false
        }
    }

    func showStylePanel() {
        if !showsStylePanel {
            toggleStylePanel()
        }
    }

    func toggleStylePanel() {
        showsStylePanel.toggle()
        if showsStylePanel, showsLayers {
            toggleLayers()
        }
        if !showsStylePanel {
            stylePreview = nil
        }
    }

    func selectLayers(_ ids: Set<UUID>) {
        let picked = document.annotations.filter { ids.contains($0.id) }
        let pickedTool = EditorTool.picking(picked)
        if tool != pickedTool {
            tool = pickedTool
        }
        selectedIDs = Set(picked.map(\.id))
        revealedID = pickedTool == .select ? nil : selectedID
        if revealedID != nil {
            var changed = palette
            changed.takeStyleOfSelection()
            adopt(changed)
        }
    }

    func moveSelectedLayers(_ move: LayerMove) {
        guard !selectedIDs.isEmpty else {
            return
        }
        edit { $0.annotations = $0.annotations.moving(selectedIDs, move) }
    }

    func moveLayers(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        let listed = layers
        let moved = Set(offsets.map { listed[$0].id })
        let index = LayerList.backToFrontIndex(movingOffsets: offsets, toOffset: destination, count: listed.count)
        edit { $0.annotations = $0.annotations.moving(moved, toIndex: index) }
    }

    func setHidden(_ hidden: Bool, _ ids: Set<UUID>) {
        edit { doc in
            for index in doc.annotations.indices where ids.contains(doc.annotations[index].id) {
                doc.annotations[index].isHidden = hidden
            }
        }
        if hidden {
            selectedIDs.subtract(ids)
        }
    }

    func setLocked(_ locked: Bool, _ ids: Set<UUID>) {
        edit { doc in
            for index in doc.annotations.indices where ids.contains(doc.annotations[index].id) {
                doc.annotations[index].isLocked = locked
            }
        }
    }

    func renameLayer(_ id: UUID, to name: String) {
        edit { doc in
            if let index = doc.annotations.firstIndex(where: { $0.id == id }) {
                doc.annotations[index].rename(to: name)
            }
        }
    }

    func duplicateLayers(_ ids: Set<UUID>) {
        let copies = document.annotations.filter { ids.contains($0.id) }
        guard !copies.isEmpty else {
            return
        }
        tool = .select
        var pasted: [UUID] = []
        edit { doc in pasted = copies.map { doc.paste($0, step: pasteStep, margin: canvasMargin) } }
        selectedIDs = Set(pasted)
    }

    func deleteLayers(_ ids: Set<UUID>) {
        var removed: Set<UUID> = []
        edit { removed = $0.deleteLayers(ids, margin: canvasMargin) }
        selectedIDs.subtract(removed)
    }

    private var palette: ShotCore.AnnotationPalette {
        ShotCore.AnnotationPalette(
            style: nextStyle, editingText: editingText,
            editingTextIsNew: editingText.map { text in !document.annotations.contains { $0.id == text.id } } ?? false,
            editingSelection: editingSelection, selection: selection, tool: tool, scale: scale, imageLength: CGFloat(max(document.base.width, document.base.height)),
            sharedSpotlight: document.spotlightStyle
        )
    }

    private var nextStyle: EditorStyle {
        EditorStyle(
            tool: tool, color: color, noteColor: noteColor, highlightColor: highlightColor, fill: fill, width: width,
            lineDash: lineDash, customColors: customColors, shape: shape, redaction: redaction, redactionAmount: redactionAmount, spotlight: spotlight,
            alignment: alignment, noteAlignment: noteAlignment, verticalAlignment: verticalAlignment, penLine: penLine,
            calloutOutline: calloutOutline, objectStyles: objectStyles
        )
    }

    private func adopt(_ changed: ShotCore.AnnotationPalette, coalescing key: String? = nil) {
        if changed.editingText != editingText {
            editingText = changed.editingText
        }
        if let restyled = changed.selection, restyled != selection {
            restyleSelection(coalescing: key) { $0 = restyled }
        }
        let next = changed.style
        if next.color != color { color = next.color }
        if next.noteColor != noteColor { noteColor = next.noteColor }
        if next.highlightColor != highlightColor { highlightColor = next.highlightColor }
        if next.fill != fill { fill = next.fill }
        if next.width != width { width = next.width }
        if next.lineDash != lineDash { lineDash = next.lineDash }
        if next.shape != shape { shape = next.shape }
        if next.redaction != redaction { redaction = next.redaction }
        if next.redactionAmount != redactionAmount { redactionAmount = next.redactionAmount }
        if next.spotlight != spotlight { spotlight = next.spotlight }
        if next.alignment != alignment { alignment = next.alignment }
        if next.noteAlignment != noteAlignment { noteAlignment = next.noteAlignment }
        if next.verticalAlignment != verticalAlignment { verticalAlignment = next.verticalAlignment }
        if next.penLine != penLine { penLine = next.penLine }
        if next.calloutOutline != calloutOutline { calloutOutline = next.calloutOutline }
        if next.glow != glow { glow = next.glow }
        for (slot, colour) in next.customColors where customColors[slot] != colour {
            customColors[slot] = colour
            rememberStyle { $0.customColors[slot] = colour }
        }
    }

    var paletteColor: RGBA {
        get { palette.color }
        set {
            var changed = palette
            changed.setColor(newValue)
            adopt(changed)
        }
    }

    var nextColor: RGBA { palette.nextColor }

    var showsStyle: Bool { palette.showsStyle }

    var styleBarContent: StyleBarContent? {
        StyleBarContent.content(
            showsStyle: showsStyle, tool: tool, showsRedaction: paletteRedaction != nil, showsSpotlight: paletteSpotlight != nil,
            showsSticker: paletteSticker != nil
        )
    }

    var paletteSticker: StickerStyleState? {
        guard let selection, !selection.isLocked else {
            return nil
        }
        return selection.stickerStyle
    }

    func setStickerColor(_ color: RGBA) {
        tintSticker(color)
    }

    func pickStickerCustom(_ color: RGBA) {
        guard let id = selection?.id, paletteSticker?.takesTint == true else {
            return
        }
        tintSticker(color, coalescing: "\(id)-custom")
        let slot = palette.customSlot
        customColors[slot] = color
        rememberStyle { $0.customColors[slot] = color }
    }

    private func tintSticker(_ color: RGBA, coalescing key: String? = nil) {
        guard let id = selection?.id, paletteSticker?.takesTint == true else {
            return
        }
        edit(coalescing: key) { $0.setStickerTint(Sticker.storedTint(for: color), of: id) }
    }

    func setStickerText(_ typed: String, of id: UUID) {
        edit { $0.setStickerText(Sticker.storedText(for: typed), of: id) }
    }

    func setStickerEdge(_ on: Bool) {
        guard let selection, paletteSticker != nil else {
            return
        }
        edit { $0.setStyle(selection.styleWithEdge(on, scale: scale), of: .annotation(selection.id), margin: canvasMargin) }
    }

    func setStickerShadow(_ on: Bool) {
        guard let selection, paletteSticker != nil else {
            return
        }
        edit { $0.setStyle(selection.styleWithShadow(on, scale: scale), of: .annotation(selection.id), margin: canvasMargin) }
    }

    var sizesText: Bool { palette.sizesText }

    var paletteLineDash: LineDash? { palette.lineDash }

    func setLineDash(_ dash: LineDash) {
        var changed = palette
        changed.setLineDash(dash)
        adopt(changed)
    }

    var paletteShape: BoxShape? { palette.shape }

    func setShape(_ newShape: BoxShape) {
        var changed = palette
        changed.setShape(newShape)
        adopt(changed)
    }

    var palettePenLine: PenLine? { palette.penLine }

    func setPenLine(_ newPenLine: PenLine) {
        var changed = palette
        changed.setPenLine(newPenLine)
        adopt(changed)
    }

    var paletteGlow: Bool? { palette.glow }

    func setGlow(_ on: Bool) {
        var changed = palette
        changed.setGlow(on)
        adopt(changed)
    }

    var paletteOffersCalloutOutline: Bool { palette.offersCalloutOutline }
    var paletteCalloutOutline: RGBA? { palette.calloutOutline }

    func setCalloutOutline(_ outline: RGBA?) {
        var changed = palette
        changed.setCalloutOutline(outline)
        adopt(changed)
    }

    var paletteRedaction: Redaction? { palette.redaction }

    func setRedaction(_ newRedaction: Redaction) {
        var changed = palette
        changed.setRedaction(newRedaction)
        adopt(changed)
    }

    var paletteRedactionAmount: CGFloat { palette.redactionAmount }

    func setRedactionAmount(_ amount: CGFloat) {
        var changed = palette
        changed.setRedactionAmount(amount)
        adopt(changed, coalescing: isDraggingStyle ? selection.map { "\($0.id)-redaction-amount" } : nil)
    }

    var nextSpotlightStyle: SpotlightStyle { palette.nextSpotlightStyle }

    var paletteSpotlight: SpotlightStyle? { palette.spotlight }

    func setSpotlightShape(_ newShape: BoxShape) {
        var changed = palette
        changed.setSpotlightShape(newShape)
        adopt(changed)
    }

    func setSpotlightSoftEdge(_ softEdge: Double) {
        var changed = palette
        changed.setSpotlightSoftEdge(softEdge)
        adopt(changed, coalescing: isDraggingStyle ? "spotlight-edge" : nil)
    }

    func setSpotlightLook(effect: SpotlightStyle.Effect, strength: Double) {
        spotlight.effect = effect
        spotlight.strength = strength
        edit(coalescing: isDraggingStyle ? "spotlight-look" : nil) { $0.setSpotlights(effect: effect, strength: strength) }
    }

    var canResetToolOptions: Bool { palette.canReset }

    func resetToolOptions() {
        let before = palette
        var changed = before
        changed.reset()
        guard changed != before else {
            return
        }
        history.stopCoalescing()
        let restyled = changed.selection != selection ? changed.selection : nil
        let look = changed.sharedSpotlight != before.sharedSpotlight ? changed.sharedSpotlight : nil
        edit { doc in
            if let restyled, let index = doc.annotations.firstIndex(where: { $0.id == restyled.id }), !doc.annotations[index].isLocked {
                doc.annotations[index] = restyled
                doc.grow(toFit: restyled, margin: canvasMargin)
                doc.shrinkPadding(margin: canvasMargin)
            }
            if let look {
                doc.setSpotlights(effect: look.effect, strength: look.strength)
            }
        }
        adopt(changed)
    }

    var styleTarget: StyleTarget? {
        guard editingText == nil else {
            return nil
        }
        guard !selectedIDs.isEmpty else {
            return .capture
        }
        guard let selection, selection.takesObjectStyle, !selection.isLocked else {
            return nil
        }
        return .annotation(selection.id)
    }

    var targetStyleKind: StyleKind? {
        styleTarget.flatMap { document.styleKind(of: $0) }
    }

    var targetHasTransparency: Bool {
        styleTarget.map { document.hasTransparency(of: $0) } ?? false
    }

    private var targetAnnotation: Annotation? {
        guard case let .annotation(id)? = styleTarget else {
            return nil
        }
        return document.annotations.first { $0.id == id }
    }

    private var targetSticker: Annotation? {
        targetAnnotation.flatMap { $0.isSticker ? $0 : nil }
    }

    var targetTakesCorners: Bool {
        guard case let .annotation(id)? = styleTarget else {
            return true
        }
        return document.annotations.first { $0.id == id }?.isSticker != true
    }

    var targetHasWindowShadow: Bool {
        styleTarget == .capture && document.usesWindowShadow
    }

    var targetStyle: ObjectStyle {
        styleTarget.map { document.style(of: $0) } ?? ObjectStyle()
    }

    var targetCornerRadius: CGFloat {
        styleTarget.map { document.cornerRadius(of: $0) / scale } ?? 0
    }

    var stylePreview: ObjectStyle?

    var previewDocument: EditorDocument {
        guard let stylePreview, let styleTarget else {
            return document
        }
        var doc = document
        doc.setStyle(stylePreview, of: styleTarget, margin: canvasMargin)
        return doc
    }

    func setTargetStyle(_ style: ObjectStyle) {
        stylePreview = nil
        restyleTarget { $0 = style }
    }

    func resetTargetStyle() {
        guard let styleTarget, let kind = targetStyleKind else {
            return
        }
        stylePreview = nil
        let style = targetSticker?.editorDefaultStyle(scale: scale) ?? kind.editorDefaultStyle.scaled(by: scale)
        let radius = kind.defaultCornerRadius * scale
        let background = EditorDocument.defaultBackground(for: ImageFormat(fileExtension: fileURL.pathExtension))
        edit {
            $0.setStyle(style, of: styleTarget, margin: canvasMargin)
            if kind.takesCorners {
                $0.setCornerRadius(radius, of: styleTarget)
            }
            if kind == .capture {
                $0.background = background
                $0.backgroundFill = nil
                $0.frame = .none
            }
        }
        if kind != .capture, targetAnnotation?.isSticker != true {
            objectStyles[kind] = nil
            rememberStyle { $0.objectStyles[kind] = nil }
        }
    }

    func setShadowElevation(_ points: CGFloat) {
        restyleTarget(coalescing: "shadow") { $0.shadow?.elevation = points * scale }
    }

    func setShadowOpacity(_ opacity: CGFloat) {
        restyleTarget(coalescing: "shadow") { $0.shadow?.opacity = opacity }
    }

    private(set) var lastBorderColor: RGBA?

    func newBorder(_ kind: Border.Kind) -> Border {
        guard kind != .hairline, let styleKind = targetStyleKind else {
            return .hairline
        }
        let widths = Border.widths(kind, on: styleKind)
        let textColor = styleKind == .text ? selection?.color.contrastingInk : nil
        let color = targetStyle.border?.color ?? textColor ?? RGBA(1, 1, 1)
        return Border(kind: kind, lineWidth: widths[widths.count / 2] * scale, color: color)
    }

    func setBorderWidth(_ points: CGFloat) {
        restyleTarget { $0.border?.lineWidth = points * scale }
    }

    func setBorderColor(_ color: RGBA) {
        restyleTarget { $0.border?.color = color }
    }

    func pickBorderColor(_ color: RGBA) {
        lastBorderColor = color
        restyleTarget(coalescing: "border-color", whileDragging: false) { $0.border?.color = color }
    }

    func setTargetCornerRadius(_ points: CGFloat) {
        guard let styleTarget else {
            return
        }
        edit(coalescing: isDraggingStyle ? "\(styleTarget)-corners" : nil) { $0.setCornerRadius(points * scale, of: styleTarget) }
    }

    private func restyleTarget(coalescing key: String? = nil, whileDragging: Bool = true, _ change: (inout ObjectStyle) -> Void) {
        guard let styleTarget, let kind = targetStyleKind else {
            return
        }
        var style = document.style(of: styleTarget)
        change(&style)
        edit(coalescing: isDraggingStyle || !whileDragging ? key.map { "\(styleTarget)-\($0)" } : nil) { $0.setStyle(style, of: styleTarget, margin: canvasMargin) }
        if kind != .capture, targetAnnotation?.isSticker != true {
            let remembered = document.style(of: styleTarget).scaled(by: 1 / scale)
            objectStyles[kind] = remembered
            rememberStyle { $0.objectStyles[kind] = remembered }
        }
    }

    var usesStyleForNewCaptures: Bool {
        _ = newCaptureSettingChanges
        return document.captureHas(Preferences().newCaptureStyle, scale: scale)
    }

    var newCapturesHaveOtherStyle: Bool {
        _ = newCaptureSettingChanges
        return Preferences().newCaptureStyle != nil && !usesStyleForNewCaptures
    }

    func setUsesStyleForNewCaptures(_ on: Bool) {
        Preferences.styleNewCaptures(with: on ? document.newCaptureStyle(scale: scale) : nil)
        newCaptureSettingChanges += 1
    }

    private func startingStyle(for kind: StyleKind) -> ObjectStyle {
        EditorStyle(objectStyles: objectStyles).editorObjectStyle(for: kind, scale: scale)
    }

    func copyStyle() {
        copyStyle(of: styleTarget)
    }

    func copyStyle(of target: StyleTarget?) {
        guard let target, let copied = document.copyStyle(of: target, scale: scale) else {
            Toast.error("Select an image, shape, arrow or text to copy its style")
            return
        }
        StyleClipboard.copied = copied
        Toast.done("Copied style")
    }

    var canPasteStyle: Bool { StyleClipboard.copied != nil }

    func pasteStyle() {
        guard let copied = StyleClipboard.copied, editingText == nil else {
            return
        }
        let targets: [StyleTarget] = selectedIDs.isEmpty ? [.capture] : document.annotations.filter { selectedIDs.contains($0.id) }.map { .annotation($0.id) }
        edit { $0.pasteStyle(copied, to: targets, scale: scale, margin: canvasMargin) }
    }

    func applyStyleToAllImages() {
        guard let copied = StyleClipboard.copied, editingText == nil else {
            return
        }
        edit { $0.pasteStyle(copied, to: $0.imageStyleTargets, scale: scale, margin: canvasMargin) }
    }

    func setDraggingStyle(_ dragging: Bool) {
        isDraggingStyle = dragging
        history.stopCoalescing()
    }

    var paletteAlignment: TextAlign? { palette.alignment }

    func setAlignment(_ newAlignment: TextAlign) {
        var changed = palette
        changed.setAlignment(newAlignment)
        adopt(changed)
    }

    var paletteVerticalAlignment: VerticalTextAlign? { palette.verticalAlignment }

    func setVerticalAlignment(_ newAlignment: VerticalTextAlign) {
        var changed = palette
        changed.setVerticalAlignment(newAlignment)
        adopt(changed)
    }

    var paletteFinish: ShapeFinish? { palette.finish }

    func setFinish(_ finish: ShapeFinish) {
        var changed = palette
        changed.setFinish(finish)
        adopt(changed)
    }

    func beginColorPick() {
        history.stopCoalescing()
    }

    func pickCustom(_ colour: RGBA) {
        var changed = palette
        changed.pickCustom(colour)
        adopt(changed, coalescing: selection.map { "\($0.id)-custom" })
    }

    var lastCustom: RGBA? { palette.lastCustom }

    var paletteColorRow: StyleBarColorRow? { palette.colorRow }

    var paletteControls: [StyleBarControl] { palette.controls }

    var paletteShownSize: CGFloat? { palette.shownSize }

    var paletteSizeChoices: [CGFloat] { palette.sizeChoices }

    func setShownSize(_ size: CGFloat) {
        var changed = palette
        changed.setShownSize(size)
        adopt(changed)
    }

    func stepLineWidth(by steps: Int) {
        var changed = palette
        changed.stepLineWidth(by: steps)
        adopt(changed)
    }

    var lineWidth: CGFloat { width * scale }
    var fontSize: CGFloat { lineWidth * Annotation.textSizePerLineWidth }
    var draftStyle: AnnotationDraft.Style {
        AnnotationDraft.Style(
            color: nextColor, fill: fill, noteColor: noteColor, lineWidth: lineWidth, shape: shape,
            redaction: redaction, redactionAmount: redactionAmount, spotlight: nextSpotlightStyle, alignment: alignment, noteAlignment: noteAlignment,
            verticalAlignment: verticalAlignment, lineDash: lineDash, penLine: penLine,
            glow: glow ? startingStyle(for: .mark).shadow : nil, calloutOutline: calloutOutline
        )
    }
    var canvasMargin: CGFloat { 16 * scale }
    var pasteStep: CGFloat { 10 * scale }
    var isJPEG: Bool { ImageFormat(fileExtension: fileURL.pathExtension) == .jpeg }

    func beginGesture() {
        history.beginGesture(document)
    }

    func apply(_ change: (inout EditorDocument) -> Void) {
        history.apply(&document, change)
    }

    func endGesture() {
        history.endGesture(document)
    }

    private func beginCrop(from previous: EditorTool, image: UUID?) {
        toolBeforeCrop = CropEditing.toolBefore(taking: previous)
        let annotation = image.flatMap { image in document.annotations.first { $0.id == image } }
        cropImageID = annotation?.id
        cropDraft = CropEditing.startingDraft(imageBounds: annotation?.bounds, frameCrop: document.frameCrop, contentRect: document.contentRect, holding: cropAspect)
    }

    private var croppableSelection: UUID? {
        selection.flatMap { $0.isCroppableImage && !$0.isLocked ? $0.id : nil }
    }

    var cropImageFullRect: CGRect? {
        cropImageID.flatMap { id in document.annotations.first { $0.id == id }?.imageFullRect }
    }

    func cropImage(_ id: UUID) {
        guard let annotation = document.annotations.first(where: { $0.id == id }), annotation.isCroppableImage, !annotation.isLocked else {
            return
        }
        if tool == .crop {
            cancelCrop()
        }
        pendingCropImage = id
        tool = .crop
    }

    func saveAsSticker(_ id: UUID) {
        guard let annotation = document.annotations.first(where: { $0.id == id }), annotation.isCroppableImage,
              case let .image(image, _) = annotation.kind else {
            return
        }
        _ = StickerShelf.shared.save(image.cropped(annotation.imageCrop))
    }

    func liftSubject(_ id: UUID) {
        guard let annotation = document.annotations.first(where: { $0.id == id }), annotation.isCroppableImage,
              case let .image(image, _) = annotation.kind else {
            return
        }
        StickerShelf.shared.liftSubject(from: image.cropped(annotation.imageCrop))
    }

    func resetImageCrop(_ id: UUID) {
        if cropImageID == id {
            cancelCrop()
        }
        edit { $0.resetImageCrop(id, margin: canvasMargin) }
    }

    private func finishCrop() {
        let image = cropImageID
        cropImageID = nil
        guard let draft = cropDraft else {
            reselect(image)
            return
        }
        cropDraft = nil
        let target = image.map { image in (id: image, bounds: document.annotations.first { $0.id == image }?.bounds) }
        switch CropEditing.outcome(draft: draft, image: target, frameCrop: document.frameCrop, contentRect: document.contentRect, isFrameCropHidden: document.isFrameCropHidden) {
        case .nothing:
            break
        case let .cropImage(id, visible):
            edit { $0.cropImage(id, to: visible, margin: canvasMargin) }
        case let .cropFrame(rect):
            edit { $0.crop(to: rect) }
        }
        reselect(image)
    }

    private func reselect(_ image: UUID?) {
        if let image, tool == .select {
            selectedID = image
        }
    }

    func applyCrop() {
        tool = toolBeforeCrop
    }

    private func applyCropIfCropping() {
        if tool == .crop {
            applyCrop()
        }
    }

    func cancelCrop() {
        cropDraft = nil
        tool = toolBeforeCrop
    }

    func chooseCropAspect(_ aspect: CropAspect) {
        cropAspect = aspect
        if let draft = cropDraft {
            cropDraft = CropEditing.draft(draft, holding: aspect)
        }
    }

    func resetCrop() {
        if cropDraft != nil {
            cropDraft = CropEditing.resetDraft(fullRect: cropImageFullRect, contentRect: document.contentRect)
        } else {
            edit { $0.resetCrop() }
        }
    }

    var cropKeptSize: CGSize {
        cropDraft.map { CropBar.keptSize(draft: $0, croppingImage: cropImageID != nil, contentRect: document.contentRect) } ?? .zero
    }

    var canResetCrop: Bool {
        CropEditing.canReset(draft: cropDraft, fullRect: cropImageFullRect, contentRect: document.contentRect, hasFrameCrop: document.frameCrop != nil)
    }

    func setFrameCropHidden(_ hidden: Bool) {
        edit { $0.isFrameCropHidden = hidden }
    }

    func deleteFrame() {
        cropDraft = nil
        if tool == .crop {
            tool = toolBeforeCrop
        }
        edit { $0.resetCrop() }
    }

    func undo() {
        guard tool != .crop else {
            cancelCrop()
            return
        }
        if history.undo(&document) {
            keepSelectionThatRemains()
        }
    }

    func redo() {
        guard tool != .crop else {
            cancelCrop()
            return
        }
        if history.redo(&document) {
            keepSelectionThatRemains()
        }
    }

    private func keepSelectionThatRemains() {
        selectedIDs.formIntersection(document.annotations.map(\.id))
    }

    func add(_ annotation: Annotation) {
        var annotation = annotation
        if let kind = annotation.styleKind, annotation.style.isEmpty {
            annotation.style = startingStyle(for: kind)
        }
        edit { doc in
            doc.annotations.append(annotation)
            doc.grow(toFit: annotation, margin: canvasMargin)
        }
        selectedID = annotation.id
    }

    func commitText(_ edited: Annotation) {
        let isEmpty = (edited.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard document.annotations.contains(where: { $0.id == edited.id }) else {
            if !isEmpty {
                add(edited)
            }
            return
        }
        edit { doc in
            guard let index = doc.annotations.firstIndex(where: { $0.id == edited.id }) else {
                return
            }
            if isEmpty {
                doc.annotations.remove(at: index)
            } else {
                doc.annotations[index] = edited
                doc.grow(toFit: edited, margin: canvasMargin)
            }
            doc.shrinkPadding(margin: canvasMargin)
        }
        if !document.annotations.contains(where: { $0.id == edited.id }), selectedID == edited.id {
            selectedID = nil
        }
    }

    private func restyleSelection(coalescing key: String? = nil, _ change: (inout Annotation) -> Void) {
        guard let selectedID, selection?.isLocked != true else {
            return
        }
        edit(coalescing: key) { doc in
            guard let index = doc.annotations.firstIndex(where: { $0.id == selectedID }) else {
                return
            }
            change(&doc.annotations[index])
            doc.grow(toFit: doc.annotations[index], margin: canvasMargin)
            doc.shrinkPadding(margin: canvasMargin)
        }
    }

    func fitToContent() {
        edit { $0.fitToContent(margin: canvasMargin) }
    }

    func trimToImage() {
        edit { $0.trimToImage() }
    }

    func setBackground(_ background: RGBA?) {
        edit {
            $0.background = background
            $0.backgroundFill = nil
        }
    }

    func setBackgroundFill(_ fill: BackgroundFill) {
        edit {
            $0.background = fill.average
            $0.backgroundFill = fill
        }
        loadDesktopPictureIfNeeded()
    }

    var isTargetStyleDefault: Bool {
        guard let kind = targetStyleKind else {
            return true
        }
        let style = targetSticker?.hasEditorDefaultStyle(scale: scale) ?? kind.isEditorDefault(style: targetStyle, cornerRadius: targetCornerRadius, scale: scale)
        guard kind == .capture else {
            return style
        }
        return style && document.frame.isNone && document.backgroundFill == nil
            && document.background == EditorDocument.defaultBackground(for: ImageFormat(fileExtension: fileURL.pathExtension))
    }

    var canvasPadding: CGFloat { document.frame.padding / scale }

    func setCanvasPadding(_ points: CGFloat) {
        edit(coalescing: isDraggingStyle ? "canvas-padding" : nil) { $0.frame.padding = (points * scale).rounded() }
    }

    func setCanvasAspect(_ aspect: CanvasAspect) {
        edit { $0.frame.aspect = aspect }
    }

    private func loadDesktopPictureIfNeeded() {
        guard document.backgroundFill == .desktop, document.desktopPicture == nil, !isLoadingDesktopPicture else {
            return
        }
        isLoadingDesktopPicture = true
        Task { [weak self] in
            let picture = await DesktopPicture.current()
            guard let self else {
                return
            }
            isLoadingDesktopPicture = false
            document.desktopPicture = picture
        }
    }

    private(set) var lastBackgroundColor: RGBA?

    func pickBackground(_ color: RGBA) {
        var color = color
        if isJPEG {
            color.a = 1
        }
        lastBackgroundColor = color
        edit(coalescing: "background") {
            $0.background = color
            $0.backgroundFill = nil
        }
    }

    private func edit(coalescing key: String? = nil, _ change: (inout EditorDocument) -> Void) {
        history.edit(&document, coalescing: key, change)
    }

    func nudgeSelection(_ direction: NudgeDirection, large: Bool, repeated: Bool) {
        guard let selectedID = selection?.id, selection?.isLocked != true else {
            return
        }
        if !repeated {
            history.stopCoalescing()
        }
        edit(coalescing: "\(selectedID)-nudge") { $0.move(selectedID, by: direction.offset(large: large), margin: canvasMargin) }
    }

    private func insertCopy(of annotation: Annotation, at point: CGPoint? = nil) {
        var id: UUID?
        edit { doc in
            id = point.map { doc.paste(annotation, centeredAt: $0, margin: canvasMargin) } ?? doc.paste(annotation, step: pasteStep, margin: canvasMargin)
        }
        tool = .select
        selectedID = id
    }

    func duplicateSelection() -> Bool {
        guard !selectedIDs.isEmpty else {
            return false
        }
        duplicateLayers(selectedIDs)
        return true
    }

    func paste(at point: CGPoint? = nil) -> Bool {
        let annotation: Annotation?
        do {
            annotation = try Clipboard.annotation()
        } catch {
            Toast.error("Couldn't paste: \(error.localizedDescription)")
            return true
        }
        guard let annotation else {
            let images = Clipboard.images(on: .general)
            guard !images.isEmpty else {
                return false
            }
            addImages(images, at: point)
            return true
        }
        insertCopy(of: annotation, at: point)
        return true
    }

    func addImages(_ images: [Data], at point: CGPoint?) {
        let decoded = images.compactMap { data in ImageCodec.image(from: data).map { ($0, ImageCodec.scale(of: data)) } }
        guard !decoded.isEmpty else {
            Toast.error("Couldn't read the image")
            return
        }
        tool = .select
        let style = startingStyle(for: .image)
        var added: UUID?
        edit { doc in
            for (index, (image, imageScale)) in decoded.enumerated() {
                let center = point.map { CGPoint(x: $0.x + pasteStep * CGFloat(index), y: $0.y + pasteStep * CGFloat(index)) }
                let id = doc.addImage(image, scale: imageScale, documentScale: scale, centeredAt: center, margin: canvasMargin)
                if !style.isEmpty {
                    doc.setStyle(style, of: .annotation(id), margin: canvasMargin)
                }
                added = id
            }
        }
        selectedID = added
    }

    func addImageFiles(_ urls: [URL]) {
        addImages(urls.compactMap { try? Data(contentsOf: $0) }, at: nil)
    }

    var recentStickers: [Sticker.Source] { StickerRecents.decode(storedRecentStickers) }

    func openStickerPicker() {
        commitPendingText?()
        showsImagePicker = false
        showsStickerPicker = true
    }

    func placeSticker(_ source: Sticker.Source, keepsPickerOpen: Bool = false, at point: CGPoint? = nil) {
        commitPendingText?()
        let visible = visibleImageRect?() ?? document.canvasRect
        let side = Sticker.placementSide(visible: visible.size, documentScale: scale)
        let taken = document.annotations.filter(\.isSticker).map { CGPoint(x: $0.bounds.midX, y: $0.bounds.midY) }
        let center = point ?? StickerPickerGrid.center(
            after: lastStickerCenter, visible: visible, documentScale: scale, staggers: keepsPickerOpen, taken: taken
        )
        var added: UUID?
        edit { added = $0.addSticker(Sticker(source), side: side, centeredAt: center, scale: scale, margin: canvasMargin) }
        guard let added else {
            Toast.error("Couldn't place that sticker")
            return
        }
        lastStickerCenter = center
        storedRecentStickers = StickerRecents.adding(source, to: storedRecentStickers)
        tool = .select
        selectedID = added
        if !keepsPickerOpen {
            showsStickerPicker = false
        }
    }

    func showAllEmoji() {
        showsStickerPicker = false
        showCharacterPalette?()
    }

    func deleteSelection() {
        deleteLayers(selectedIDs)
    }

    private func renderedPNG() async -> Data? {
        let document = document, scale = scale
        return await Task.detached {
            try? VersionWriter.render(document, scale: scale, as: .png).file
        }.value
    }

    func copySelection() -> Bool {
        guard let selection else {
            return false
        }
        Task {
            do {
                try await Clipboard.copy(annotation: selection)
                Toast.done("Copied annotation")
            } catch {
                Toast.error("Couldn't copy: \(error.localizedDescription)")
            }
        }
        return true
    }

    func cutAnnotation() -> Bool {
        guard let selection, !selection.isLocked else {
            return false
        }
        Task {
            do {
                try await Clipboard.copy(annotation: selection)
                deleteLayers([selection.id])
            } catch {
                Toast.error("Couldn't copy: \(error.localizedDescription)")
            }
        }
        return true
    }

    func copy() async {
        commitPendingText?()
        applyCropIfCropping()
        guard let png = await renderedPNG() else {
            Toast.error("Couldn't copy the image")
            return
        }
        Clipboard.copy(png: png)
        confirmations.show("Copied", on: .copy)
    }

    @discardableResult
    func save(announce: Bool = true) async -> Bool {
        guard !isSaving else {
            return false
        }
        isSaving = true
        defer { isSaving = false }
        commitPendingText?()
        applyCropIfCropping()
        let snapshot = document.snapshot
        let prefs = Preferences()
        let overwriting = prefs.editorSavesOverOriginal && prefs.isOwnCapture(version ?? fileURL)
        let document = document, scale = scale, target = overwriting ? version ?? fileURL : fileURL, pristine = pristine
        let saved = await Task.detached {
            Result { () throws(VersionWriter.Failure) in
                try VersionWriter.saveImage(document, of: target, pristine: pristine, overwriting: overwriting, scale: scale, projects: .app)
            }
        }.value
        switch saved {
        case let .success(version):
            Clipboard.copy(png: version.png)
            let overwrote = version.url == target
            self.version = version.url
            self.pristine = version.original
            canRevert = overwrote
            history.didSave(snapshot, document: self.document)
            if announce {
                confirmations.show("Saved", on: .save)
            }
            return true
        case .failure(.draw), .failure(.encode):
            Toast.error("Couldn't save the image")
            return false
        case let .failure(.write(error)):
            Toast.error("Couldn't save: \(error.localizedDescription)")
            return false
        }
    }

    var savedFile: URL { version ?? fileURL }

    func share(_ action: EditorShareAction, from anchor: NSView?) async {
        let saved = action.savesFirst(isDirty: isDirty)
        if saved {
            guard await save(announce: false) else {
                return
            }
        }
        switch action {
        case .airDrop, .messages, .email, .more:
            await send(action.service, from: anchor)
        case .copyPath:
            Clipboard.copy(string: savedFile.path)
            confirmations.show("Copied path", on: .share)
        case .saveAs:
            await saveAs()
        case .showInFinder:
            NSWorkspace.shared.activateFileViewerSelecting([savedFile])
        case .pin:
            await pin()
        }
    }

    private func send(_ service: NSSharingService.Name?, from anchor: NSView?) async {
        commitPendingText?()
        applyCropIfCropping()
        guard let png = await renderedPNG(), let file = try? TemporaryCaptures.writeShared(png, namedAfter: savedFile) else {
            Toast.error("Couldn't share the image")
            return
        }
        guard let anchor, anchor.window != nil else {
            return
        }
        sharer.share(file, with: service, from: anchor)
    }

    private func saveAs() async {
        commitPendingText?()
        applyCropIfCropping()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png, .jpeg]
        panel.nameFieldStringValue = VersionNaming.nextVersionURL(of: savedFile).lastPathComponent
        panel.directoryURL = savedFile.deletingLastPathComponent()
        NSApp.activate()
        guard panel.runModal() == .OK, let destination = panel.url else {
            return
        }
        let same = { (url: URL) in url.resolvingSymlinksInPath().standardizedFileURL }
        guard same(destination) != same(savedFile), same(destination) != same(fileURL) else {
            Toast.error("Save As can't replace the file you're editing. Use Save, or pick another name.")
            return
        }
        let format = ImageFormat(fileExtension: destination.pathExtension)
        var document = document
        if format == .jpeg, document.background == nil, document.hasPadding {
            document.background = EditorDocument.defaultBackground(for: .jpeg)
        }
        let scale = scale
        let written = await Task.detached { () -> String? in
            do {
                let file = try VersionWriter.render(document, scale: scale, as: format).file
                try file.write(to: destination, options: .atomic)
                return nil
            } catch {
                return error.localizedDescription
            }
        }.value
        if let written {
            Toast.error("Couldn't save: \(written)")
        } else {
            Toast.show("Saved \(destination.lastPathComponent)", duration: .seconds(4), reveal: destination)
        }
    }

    private func pin() async {
        commitPendingText?()
        applyCropIfCropping()
        guard let png = await renderedPNG() else {
            Toast.error("Couldn't pin the image")
            return
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(fileURL.deletingPathExtension().lastPathComponent).png")
        do {
            try png.write(to: file)
        } catch {
            Toast.error("Couldn't pin the image")
            return
        }
        PinController.shared.pin(file) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
