import AppKit
import ShotCore
import SwiftUI

struct AnnotationCanvas: NSViewRepresentable {
    let model: VideoEditorModel

    func makeNSView(context: Context) -> AnnotationCanvasView {
        AnnotationCanvasView(model: model)
    }

    func updateNSView(_ view: AnnotationCanvasView, context: Context) {
        if model.isAnnotating {
            _ = (model.selectedClipID, model.playhead, model.project, model.zoom)
        }
        _ = model.editingText
        view.layoutField()
        view.needsDisplay = true
        view.window?.invalidateCursorRects(for: view)
    }
}

final class AnnotationCanvasView: NSView, NSTextFieldDelegate {
    private let model: VideoEditorModel
    private var dragStart: CGPoint?
    private var lastPoint: CGPoint?
    private var draft: Annotation?
    private var editing: Annotation?
    private var resizeHandle: AnnotationHandle?
    private var resizeStart: Annotation?
    private var pressedNote: Annotation?
    private var turning = false
    private var pressedNoteText = false
    private var shownPaper: Annotation?
    private var field: RunsTextField?
    private var stickerTextField: StickerTextField?
    private var fieldAnnotation: Annotation? {
        get { model.editingText }
        set { model.editingText = newValue }
    }

    init(model: VideoEditorModel) {
        self.model = model
        super.init(frame: .zero)
        model.commitPendingText = { [weak self] in self?.commitField() }
        model.editStickerTextInCanvas = { [weak self] id in self?.editStickerText(of: id) ?? false }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if model.isAnnotating || field != nil {
            return super.hitTest(point)
        }
        guard NSApp.currentEvent?.isContextClick == true, clip(at: convert(point, from: superview)) != nil else {
            return nil
        }
        return self
    }

    private func clip(at viewPoint: CGPoint) -> AnnotationClip? {
        let point = viewport.imagePoint(viewPoint)
        return model.project.annotationClips(at: model.playhead).last { shown($0).hitTest(point, tolerance: handleTolerance) }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard field == nil, !model.isCropping, !model.isExporting, let hit = clip(at: convert(event.locationInWindow, from: nil)) else {
            return nil
        }
        model.pauseForEditing()
        model.selectClip(hit.id)
        needsDisplay = true
        return .editor(model.previewMenuGroups(for: hit.id)) { [weak self] command in
            guard let self else {
                return
            }
            guard command == .editText else {
                model.perform(command, on: hit.id)
                needsDisplay = true
                return
            }
            editText(of: hit.id)
        }
    }

    private func editText(of id: UUID) {
        guard field == nil, let clip = model.project.annotationClip(id) else {
            return
        }
        window?.makeFirstResponder(self)
        if clip.annotation.isEditableText {
            beginField(for: clip.annotation, clip: clip.id)
        } else if shown(clip).takesStickerText {
            beginStickerText(shown(clip), id: clip.id)
        }
    }

    override func resetCursorRects() {
        guard let tool = model.annotationTool else {
            return
        }
        addCursorRect(bounds, cursor: tool == .select ? .arrow : .crosshair)
    }

    private var viewport: Viewport {
        let frame = model.shownFrame
        guard frame.width > 0, frame.height > 0 else {
            return Viewport(scale: 1, origin: .zero)
        }
        let fit = min(bounds.width / frame.width, bounds.height / frame.height)
        return Viewport(scale: fit, origin: CGPoint(x: (bounds.width - frame.width * fit) / 2 - frame.minX * fit, y: (bounds.height - frame.height * fit) / 2 - frame.minY * fit))
    }

    private var fit: CGFloat { viewport.scale }

    private func canvasPoint(_ event: NSEvent) -> CGPoint {
        let point = viewport.imagePoint(convert(event.locationInWindow, from: nil))
        let canvas = model.project.canvasSize
        return CGPoint(x: min(max(point.x, 0), canvas.width), y: min(max(point.y, 0), canvas.height))
    }

    private var handleTolerance: CGFloat { 6 / fit }

    private func viewRect(_ rect: CGRect) -> CGRect {
        viewport.viewRect(rect)
    }

    private func shown(_ clip: AnnotationClip) -> Annotation {
        clip.shown(atTimeline: model.playhead)
    }

    private var selected: AnnotationClip? {
        guard let clip = model.selectedAnnotation, clip.start <= model.playhead, model.playhead < clip.end else {
            return nil
        }
        return clip
    }

    private var annotationElements: [UUID: VideoAnnotationElement] = [:]

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { String(localized: "Annotations") }

    override func accessibilityChildren() -> [Any]? {
        let shown = Array(model.project.annotationClips(at: model.playhead).reversed())
        annotationElements = shown.reduce(into: [:]) { elements, clip in
            let element = annotationElements[clip.id] ?? VideoAnnotationElement(id: clip.id) { [weak self] id in
                self?.model.selectClip(id)
            }
            element.setAccessibilityParent(self)
            element.setAccessibilityCustomActions(self.shown(clip).takesStickerText ? [NSAccessibilityCustomAction(name: String(localized: "Edit Text")) { [weak self] in
                self?.editStickerText(of: clip.id) ?? false
            }] : [])
            element.setAccessibilityLabel(clip.annotation.layerName)
            element.setAccessibilityRoleDescription(clip.annotation.accessibilityKind)
            element.setAccessibilityValue(Self.accessibilityText(of: clip.annotation))
            element.setAccessibilitySelected(model.selectedClipID == clip.id)
            element.setAccessibilityFrame(NSAccessibility.screenRect(fromView: self, rect: viewRect(self.shown(clip).paintedBounds)))
            elements[clip.id] = element
        }
        return shown.compactMap { annotationElements[$0.id] }
    }

    override func accessibilitySelectedChildren() -> [Any]? {
        _ = accessibilityChildren()
        return model.selectedClipID.flatMap { annotationElements[$0] }.map { [$0] }
    }

    private static func accessibilityText(of annotation: Annotation) -> String? {
        switch annotation.kind {
        case let .text(string, _, _), let .note(string, _): string
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker, .image: nil
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard model.isAnnotating, let clip = selected, field == nil else {
            return
        }
        let annotation = editing ?? shown(clip)
        if annotation.isTurned {
            SelectionStyle.outline(through: annotation.turnedCorners.map(viewport.viewPoint))
        } else {
            SelectionStyle.outline(viewRect(annotation.selectionBounds))
        }
        if let stem = annotation.turnStem(tolerance: handleTolerance) {
            SelectionStyle.stem(from: viewport.viewPoint(stem.from), to: viewport.viewPoint(stem.to))
        }
        for (handle, point) in annotation.handles {
            SelectionStyle.handle(at: viewport.viewPoint(point), round: handle == .tip)
        }
        let radiusHandles = annotation.radiusHandles(tolerance: handleTolerance)
        for (_, point) in radiusHandles {
            SelectionStyle.handle(at: viewport.viewPoint(point), round: true)
        }
        if editing != nil, let dragged = radiusHandles.first(where: { $0.handle == resizeHandle }), let radius = annotation.cornerBox?.radius {
            drawRadiusLabel(radius / model.styleScale, near: viewport.viewPoint(dragged.point))
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if field != nil {
            commitField()
            guard model.annotationTool == .text || model.annotationTool?.placesNotes == true else {
                return
            }
        }
        guard let tool = model.annotationTool else {
            return
        }
        model.pauseForEditing()
        let point = canvasPoint(event)
        dragStart = point
        lastPoint = point
        let tolerance = handleTolerance
        switch tool {
        case .select:
            let visible = model.project.annotationClips(at: model.playhead)
            let hit = visible.last { shown($0).hitTest(point, tolerance: tolerance) }
            if event.clickCount == 2, let hit, hit.annotation.isEditableText {
                model.selectClip(hit.id)
                beginField(for: hit.annotation, clip: hit.id)
                dragStart = nil
            } else if event.clickCount == 2, let hit, shown(hit).takesStickerText {
                model.selectClip(hit.id)
                beginStickerText(shown(hit), id: hit.id)
                dragStart = nil
            } else if let clip = selected, let handle = shown(clip).handle(at: point, tolerance: tolerance) {
                resizeHandle = handle
                resizeStart = shown(clip)
                if handle == .turn {
                    turning = true
                    model.beginDrag()
                }
            } else if let hit {
                model.selectClip(hit.id)
            } else {
                model.selectClip(nil as UUID?)
            }
        case .counter:
            model.addAnnotation(Annotation(kind: .counter(model.project.nextCounterNumber, center: point), color: model.nextColor, lineWidth: model.lineWidth))
            dragStart = nil
        case .text:
            var text = Annotation(kind: .text("", origin: point, fontSize: model.fontSize), color: model.nextColor, lineWidth: model.lineWidth)
            text.alignment = model.annotationStyle.alignment
            beginField(for: text)
            dragStart = nil
        case .note, .callout:
            if let clip = selected, case .note = clip.annotation.kind, let handle = clip.annotation.handle(at: point, tolerance: tolerance) {
                resizeHandle = handle
                resizeStart = clip.annotation
            } else if let hit = model.project.annotationClips(at: model.playhead).last(where: { clip in
                if case .note = clip.annotation.kind { clip.annotation.hitTest(point, tolerance: tolerance) } else { false }
            }) {
                model.selectClip(hit.id)
                pressedNote = hit.annotation
                pressedNoteText = hit.annotation.clickEditsText(at: point)
            } else {
                model.selectClip(nil as UUID?)
            }
        default:
            model.selectClip(nil as UUID?)
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart, let last = lastPoint, let tool = model.annotationTool else {
            return
        }
        let point = canvasPoint(event)
        if pressedNote != nil, editing == nil, hypot(point.x - start.x, point.y - start.y) * fit < Self.dragThreshold {
            return
        }
        if tool == .callout, draft == nil, resizeHandle == nil, pressedNote == nil,
           hypot(point.x - start.x, point.y - start.y) * fit < Self.dragThreshold {
            return
        }
        defer { lastPoint = point }
        let snaps = event.modifierFlags.contains(.shift)
        if resizeHandle != nil || pressedNote != nil {
            dragSelection(to: point, from: last, snaps: snaps)
            return
        }
        switch tool {
        case .select:
            dragSelection(to: point, from: last, snaps: snaps)
        case .crop, .hand, .counter, .text:
            return
        case .arrow, .line, .shape, .highlight, .redact, .spotlight, .pen, .note, .callout:
            guard let drawn = AnnotationDraft.annotation(
                tool: tool, from: start, to: point, previous: draft,
                constrain: event.modifierFlags.contains(.shift), fromCenter: event.modifierFlags.contains(.option),
                minDistance: 1 / fit, style: model.draftStyle
            ) else {
                return
            }
            draft = drawn
            model.previewAnnotation(drawn)
        }
    }

    private static let dragThreshold: CGFloat = 4

    private func dragSelection(to point: CGPoint, from last: CGPoint, snaps: Bool) {
        guard let clip = selected else {
            return
        }
        if turning, let resizeStart, var values = model.project.values(ofClip: clip.id, at: model.playhead) {
            var turned = resizeStart
            turned.resize(.turn, to: point, constrain: snaps)
            values.rotation = clip.rotation(for: turned)
            model.setValues(values, of: clip.id)
            model.previewAnnotation(clip.annotation, replacing: clip.id)
            needsDisplay = true
            return
        }
        var changed = editing ?? shown(clip)
        if let resizeHandle, let resizeStart {
            changed = resizeStart
            changed.resize(resizeHandle, to: point, tolerance: handleTolerance)
        } else {
            changed.moveBubble(by: CGVector(dx: point.x - last.x, dy: point.y - last.y))
        }
        editing = changed
        model.previewAnnotation(clip.storing(changed), replacing: clip.id)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            draft = nil
            editing = nil
            dragStart = nil
            resizeHandle = nil
            resizeStart = nil
            pressedNote = nil
            turning = false
            pressedNoteText = false
            needsDisplay = true
        }
        if turning {
            model.endDrag()
            return
        }
        if let editing, let clip = selected {
            model.commitAnnotation(clip.storing(editing), id: clip.id)
            return
        }
        if let pressedNote {
            if pressedNoteText {
                beginField(for: pressedNote, clip: model.selectedClipID, caretAt: event.locationInWindow)
            }
            return
        }
        guard resizeHandle == nil else {
            return
        }
        if model.annotationTool == .callout, let start = dragStart {
            beginField(
                for: AnnotationDraft.callout(
                    id: draft?.id ?? UUID(), pointingAt: start, bubbleAt: draft == nil ? start : canvasPoint(event),
                    clickPlacesIn: CGRect(origin: .zero, size: model.project.canvasSize), style: model.draftStyle
                )
            )
            return
        }
        guard let draft else {
            return
        }
        if case .note = draft.kind {
            beginField(for: draft)
            return
        }
        if case .spotlight = draft.kind, draft.bounds.isEmpty {
            model.previewAnnotation(nil)
            return
        }
        if draft.bounds.width + draft.bounds.height >= 4 {
            model.addAnnotation(AnnotationDraft.finished(draft, style: model.draftStyle, tolerance: AnnotationDraft.steadyTolerance / fit))
        } else {
            model.previewAnnotation(nil)
        }
    }

    private func beginStickerText(_ annotation: Annotation, id: UUID) {
        guard let sticker = annotation.sticker, case let .shot(shot) = sticker.source, let label = sticker.label else {
            return
        }
        let field = StickerTextField(
            text: label, placeholder: shot.defaultLabel,
            place: { [weak self] typed in
                guard let self, let shown = StickerArt.label(of: sticker, showing: typed, in: annotation.bounds) else {
                    return nil
                }
                return (shown, self.viewRect(shown.box))
            },
            commit: { [weak self] typed in self?.model.setStickerText(typed, of: id) },
            close: { [weak self] in self?.endStickerText() }
        )
        addSubview(field)
        stickerTextField = field
        if let stored = model.project.annotationClip(id)?.annotation {
            model.previewAnnotation(stored.withoutStickerLabel, replacing: id)
        }
        field.begin(in: window)
    }

    private func editStickerText(of id: UUID) -> Bool {
        guard field == nil, stickerTextField == nil, let clip = model.project.annotationClips(at: model.playhead).first(where: { $0.id == id }),
              shown(clip).takesStickerText else {
            return false
        }
        model.setAnnotationTool(.select)
        model.selectClip(id)
        model.pauseForEditing()
        window?.makeFirstResponder(self)
        beginStickerText(shown(clip), id: id)
        return true
    }

    private func endStickerText() {
        stickerTextField?.removeFromSuperview()
        stickerTextField = nil
        model.previewAnnotation(nil)
        window?.makeFirstResponder(self)
    }

    private func beginField(for annotation: Annotation, clip: UUID? = nil, caretAt click: CGPoint? = nil) {
        let field = RunsTextField(annotation: annotation)
        field.isBordered = false
        field.focusRingType = .none
        field.delegate = self
        field.onFinish = { [weak self] in self?.commitField() }
        field.onSelectionChange = { [weak self] in self?.syncField() }
        field.onSizesChange = { [weak self] in
            self?.syncField()
            self?.layoutField()
        }
        if case .note = annotation.kind {
            field.drawsBackground = false
            field.usesSingleLineMode = false
            field.cell?.wraps = true
            field.cell?.isScrollable = false
            field.maximumNumberOfLines = 0
            field.lineBreakMode = .byWordWrapping
            field.placeholderString = String(localized: "Note")
        } else {
            field.drawsBackground = true
            field.backgroundColor = NSColor.white.withAlphaComponent(0.6)
        }
        addSubview(field)
        self.field = field
        fieldAnnotation = annotation
        model.editingClipID = clip
        layoutField()
        window?.makeFirstResponder(field)
        if let click {
            field.placeCaret(at: click)
        }
        syncField()
        if let clip {
            model.previewAnnotation(nil)
            model.hideAnnotation(clip)
        }
        showPaper()
    }

    private func showPaper() {
        guard let note = editedField, let frame = note.noteLayout?.frame else {
            return
        }
        var paper = note
        paper.kind = .note("", rect: frame)
        guard paper != shownPaper else {
            return
        }
        shownPaper = paper
        model.previewAnnotation(paper, replacing: model.editingClipID, keepingTransform: false)
    }

    private var editedField: Annotation? {
        guard let field, var annotation = fieldAnnotation else {
            return nil
        }
        annotation.setText(field.text, runs: field.sizes)
        return annotation
    }

    private func syncField() {
        if let edited = editedField, edited != fieldAnnotation {
            fieldAnnotation = edited
        }
        if model.editingSelection != field?.selection {
            model.editingSelection = field?.selection
        }
    }

    func layoutField() {
        guard let field, let annotation = fieldAnnotation else {
            return
        }
        if let runs = annotation.textRuns {
            field.setSizes(runs)
        }
        guard let edited = editedField else {
            return
        }
        switch annotation.kind {
        case .note:
            guard let layout = edited.noteLayout else {
                return
            }
            let ink = layout.ink
            field.restyle(
                emptySize: layout.fontSize, color: NSColor(srgbRed: ink.r, green: ink.g, blue: ink.b, alpha: 1),
                alignment: annotation.alignment.textAlignment, viewScale: fit
            )
            field.frame = TextLayout.borderlessFieldFrame(around: viewRect(layout.alignedTextRect))
            if shownPaper != nil {
                showPaper()
            }
        case let .text(_, origin, fontSize):
            field.restyle(
                emptySize: fontSize, color: NSColor(srgbRed: annotation.color.r, green: annotation.color.g, blue: annotation.color.b, alpha: 1),
                alignment: annotation.alignment.textAlignment, viewScale: fit
            )
            let layout = TextLayout(string: field.text, fontSize: fontSize, color: annotation.color, runs: field.sizes)
            let box = TextLayout.borderlessFieldFrame(around: viewRect(CGRect(origin: origin, size: layout.size)))
            field.frame = TextLayout.fieldFrame(unwrapping: box, isEmpty: field.text.isEmpty, alignment: annotation.alignment, minWidth: 200)
        default:
            break
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        syncField()
        layoutField()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        (control as? RunsTextField)?.perform(commandSelector, in: textView) ?? false
    }

    private func commitField() {
        stickerTextField?.commitNow()
        guard let field, let annotation = editedField else {
            return
        }
        let string = field.text
        let clipID = model.editingClipID
        closeField()
        guard let clipID else {
            if string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                model.previewAnnotation(nil)
            } else {
                model.addAnnotation(annotation)
            }
            return
        }
        let unchanged = model.project.annotationClip(clipID)?.annotation == annotation
        model.commitAnnotation(annotation, id: clipID)
        if unchanged {
            model.previewAnnotation(nil)
        }
    }

    private func closeField() {
        let old = field
        field = nil
        fieldAnnotation = nil
        model.editingClipID = nil
        shownPaper = nil
        model.editingSelection = nil
        old?.delegate = nil
        old?.removeFromSuperview()
        window?.makeFirstResponder(self)
        needsDisplay = true
    }
}

private extension Annotation {
    var isEditableText: Bool { text != nil }
}

private final class VideoAnnotationElement: NSAccessibilityElement {
    let id: UUID
    private let select: (UUID) -> Void

    init(id: UUID, select: @escaping (UUID) -> Void) {
        self.id = id
        self.select = select
        super.init()
        setAccessibilityRole(.image)
        setAccessibilityEnabled(true)
    }

    override func accessibilityPerformPress() -> Bool {
        select(id)
        return true
    }
}
