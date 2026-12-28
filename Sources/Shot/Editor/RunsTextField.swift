import AppKit
import ShotCore

final class RunsTextField: NSTextField {
    private static let sizeKey = NSAttributedString.Key("com.lorcanwashere.Shot.textSize")

    private var bold = true
    private var viewScale: CGFloat = 1
    private var ink = NSColor.black
    private var textAlignment = NSTextAlignment.left
    private var emptySize: CGFloat = 12
    private var savedSelection: NSRange?
    var onSelectionChange: (() -> Void)?
    var onSizesChange: (() -> Void)?
    var onFinish: (() -> Void)?

    init(annotation: Annotation) {
        super.init(frame: .zero)
        bold = if case .note = annotation.kind { annotation.isCallout } else { true }
        emptySize = annotation.textSize ?? emptySize
        allowsEditingTextAttributes = true
        importsGraphics = false
        let text = annotation.text ?? ""
        attributedStringValue = attributed(text, sizes: annotation.textRuns ?? TextRuns(length: text.utf16.count, size: emptySize))
        NotificationCenter.default.addObserver(self, selector: #selector(selectionDidChange), name: NSTextView.didChangeSelectionNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private var editor: NSTextView? { currentEditor() as? NSTextView }

    private var content: NSAttributedString { editor?.textStorage ?? attributedStringValue }

    var text: String { content.string }

    var sizes: TextRuns {
        Self.sizes(of: content, fallback: emptySize)
    }

    var selection: Range<Int>? {
        let range = editor?.selectedRange() ?? savedSelection
        return range.flatMap { Range($0) }
    }

    func restyle(emptySize: CGFloat, color: NSColor, alignment: NSTextAlignment, viewScale: CGFloat) {
        self.emptySize = emptySize
        ink = color
        textAlignment = alignment
        self.viewScale = viewScale
        if text.isEmpty {
            font = font(size: emptySize)
            self.alignment = alignment
        }
        if let placeholder = placeholderAttributedString?.string ?? placeholderString, !placeholder.isEmpty {
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = alignment
            placeholderAttributedString = NSAttributedString(string: placeholder, attributes: [
                .font: font(size: emptySize), .foregroundColor: color, .paragraphStyle: paragraph,
            ])
        }
        if editor?.hasMarkedText() == true {
            return
        }
        apply(sizes)
    }

    func setSizes(_ newSizes: TextRuns) {
        let old = sizes
        guard newSizes.length == old.length, !newSizes.isClose(to: old) else {
            return
        }
        apply(newSizes)
        editor?.breakUndoCoalescing()
        (editor?.undoManager ?? window?.undoManager)?.registerUndo(withTarget: self) { field in
            field.setSizes(old)
            field.onSizesChange?()
        }
        if editor == nil {
            Task { @MainActor [weak self] in
                guard let self, superview != nil, editor == nil else {
                    return
                }
                takeKeyboard()
            }
        }
    }

    func takeKeyboard() {
        let selected = savedSelection
        window?.makeFirstResponder(self)
        if let editor, let selected, NSMaxRange(selected) <= (editor.string as NSString).length {
            editor.setSelectedRange(selected)
        }
    }

    func placeCaret(at windowPoint: CGPoint) {
        guard let editor else {
            return
        }
        let index = editor.characterIndexForInsertion(at: editor.convert(windowPoint, from: nil))
        editor.setSelectedRange(NSRange(location: min(index, (editor.string as NSString).length), length: 0))
    }

    func perform(_ command: Selector, in textView: NSTextView) -> Bool {
        switch command {
        case #selector(NSResponder.cancelOperation(_:)):
            onFinish?()
            return true
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)):
            if NSApp.currentEvent?.modifierFlags.contains(.command) == true {
                onFinish?()
            } else if textView.hasMarkedText() {
                Self.confirmComposition(in: textView)
            } else {
                textView.insertNewlineIgnoringFieldEditor(nil)
            }
            return true
        default:
            return false
        }
    }


    static func finishTyping(on event: NSEvent, in window: NSWindow) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard flags == .command, event.key?.isReturn == true,
              let editor = window.firstResponder as? NSTextView, let field = editor.delegate as AnyObject? as? RunsTextField, let onFinish = field.onFinish
        else {
            return false
        }
        if editor.hasMarkedText() {
            confirmComposition(in: editor)
        }
        onFinish()
        return true
    }

    private static func confirmComposition(in editor: NSTextView) {
        editor.unmarkText()
        editor.inputContext?.discardMarkedText()
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        super.viewWillMove(toSuperview: newSuperview)
        if newSuperview == nil {
            window?.undoManager?.removeAllActions(withTarget: self)
        }
    }

    override func textDidChange(_ notification: Notification) {
        if editor?.hasMarkedText() != true {
            apply(sizes)
        }
        super.textDidChange(notification)
    }

    override func textDidEndEditing(_ notification: Notification) {
        savedSelection = (notification.object as? NSTextView)?.selectedRange()
        guard notification.userInfo?["NSTextMovement"] as? Int == NSTextMovement.other.rawValue, let cell else {
            super.textDidEndEditing(notification)
            return
        }
        let sends = cell.sendsActionOnEndEditing
        cell.sendsActionOnEndEditing = false
        super.textDidEndEditing(notification)
        cell.sendsActionOnEndEditing = sends
    }

    @objc private func selectionDidChange(_ notification: Notification) {
        guard let editor, notification.object as AnyObject? === editor else {
            return
        }
        savedSelection = editor.selectedRange()
        onSelectionChange?()
    }

    private func font(size: CGFloat) -> NSFont {
        let points = max(1, size * viewScale)
        return bold ? .boldSystemFont(ofSize: points) : .systemFont(ofSize: points)
    }

    private func attributes(size: CGFloat) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = textAlignment
        return [.font: font(size: size), .foregroundColor: ink, .paragraphStyle: paragraph, Self.sizeKey: size]
    }

    private func attributed(_ text: String, sizes: TextRuns) -> NSAttributedString {
        let string = NSMutableAttributedString(string: text)
        set(sizes, on: string)
        return string
    }

    private func set(_ sizes: TextRuns, on string: NSMutableAttributedString) {
        var start = 0
        for run in sizes.runs where start + run.length <= string.length {
            string.setAttributes(attributes(size: run.size), range: NSRange(location: start, length: run.length))
            start += run.length
        }
    }

    private func apply(_ sizes: TextRuns) {
        if let editor, let storage = editor.textStorage {
            guard sizes.length == storage.length else {
                return
            }
            storage.beginEditing()
            set(sizes, on: storage)
            storage.endEditing()
            let caret = editor.selectedRange()
            let typing = (caret.length > 0 ? sizes.size(at: caret.location) : sizes.caretSize(at: caret.location)) ?? emptySize
            editor.typingAttributes = attributes(size: typing)
        } else {
            let string = NSMutableAttributedString(attributedString: attributedStringValue)
            guard sizes.length == string.length else {
                return
            }
            set(sizes, on: string)
            attributedStringValue = string
        }
    }

    private static func sizes(of content: NSAttributedString, fallback: CGFloat) -> TextRuns {
        var runs: [(length: Int, size: CGFloat?)] = []
        content.enumerateAttribute(sizeKey, in: NSRange(location: 0, length: content.length)) { value, range, _ in
            runs.append((range.length, (value as? NSNumber).map { CGFloat($0.doubleValue) }))
        }
        let first = runs.lazy.compactMap(\.size).first ?? fallback
        var previous = first
        return TextRuns(runs.map { run in
            let size = run.size ?? previous
            previous = size
            return TextRun(length: run.length, size: size)
        })
    }
}
