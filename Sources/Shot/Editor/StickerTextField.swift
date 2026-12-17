import AppKit
import ShotCore

final class StickerTextField: NSTextField, NSTextFieldDelegate {
    typealias Placement = (label: StickerLabel, frame: CGRect)

    private let place: (String) -> Placement?
    private let commit: (String) -> Void
    private let close: () -> Void
    private var finished = false

    init(text: String, placeholder: String, place: @escaping (String) -> Placement?, commit: @escaping (String) -> Void, close: @escaping () -> Void) {
        self.place = place
        self.commit = commit
        self.close = close
        super.init(frame: .zero)
        stringValue = text
        placeholderString = placeholder
        alignment = .center
        isBordered = false
        focusRingType = .none
        drawsBackground = false
        usesSingleLineMode = true
        cell?.isScrollable = true
        setAccessibilityLabel(String(localized: "Sticker text"))
        delegate = self
        fit()
    }

    required init?(coder: NSCoder) {
        nil
    }

    func commitNow() {
        finish(keeping: true)
    }

    func begin(in window: NSWindow?) {
        window?.makeFirstResponder(self)
        currentEditor()?.selectAll(nil)
        matchCaretToText()
    }

    private func fit() {
        guard let placement = place(stringValue) else {
            return
        }
        let shown = TextLayout.borderlessFieldFrame(around: placement.frame)
        let scale = placement.label.box.height > 0 ? placement.frame.height / placement.label.box.height : 1
        frame = shown
        font = .boldSystemFont(ofSize: placement.label.fontSize * scale)
        textColor = NSColor(cgColor: placement.label.ink.cgColor)
        matchCaretToText()
    }

    private func matchCaretToText() {
        guard let editor = currentEditor() as? NSTextView, let textColor else {
            return
        }
        editor.drawsBackground = false
        editor.insertionPointColor = textColor
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.insertNewline(_:)):
            finish(keeping: true)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            finish(keeping: false)
            return true
        default:
            return false
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        if stringValue.count > Sticker.maxTextLength {
            stringValue = String(stringValue.prefix(Sticker.maxTextLength))
        }
        fit()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        finish(keeping: true)
    }

    private func finish(keeping: Bool) {
        guard !finished else {
            return
        }
        finished = true
        if keeping {
            commit(stringValue)
        }
        close()
    }
}
