import Foundation

public struct EditHistory {
    private var stack = UndoStack<EditorSnapshot>()
    private var saved: EditorSnapshot
    private var coalescingKey: String?
    private var gestureStart: EditorSnapshot?
    public private(set) var isDirty = false

    public init(saved: EditorSnapshot) {
        self.saved = saved
    }

    public var canUndo: Bool { stack.canUndo }
    public var canRedo: Bool { stack.canRedo }

    public mutating func edit(_ document: inout EditorDocument, coalescing key: String? = nil, _ change: (inout EditorDocument) -> Void) {
        if key != nil, key == coalescingKey {
            change(&document)
            isDirty = true
            return
        }
        let before = document.snapshot
        change(&document)
        guard document.snapshot != before else {
            return
        }
        stack.record(before)
        coalescingKey = key
        isDirty = true
    }

    public mutating func stopCoalescing() {
        coalescingKey = nil
    }

    public mutating func beginGesture(_ document: EditorDocument) {
        endGesture(document)
        gestureStart = document.snapshot
    }

    public mutating func apply(_ document: inout EditorDocument, _ change: (inout EditorDocument) -> Void) {
        guard gestureStart != nil else {
            edit(&document, change)
            return
        }
        change(&document)
    }

    public mutating func endGesture(_ document: EditorDocument) {
        guard let gestureStart else {
            return
        }
        self.gestureStart = nil
        if stack.record(gestureStart, endingAt: document.snapshot) {
            coalescingKey = nil
            isDirty = true
        }
    }

    @discardableResult
    public mutating func undo(_ document: inout EditorDocument) -> Bool {
        endGesture(document)
        coalescingKey = nil
        guard let previous = stack.undo(from: document.snapshot) else {
            return false
        }
        document.restore(previous)
        isDirty = document.snapshot != saved
        return true
    }

    @discardableResult
    public mutating func redo(_ document: inout EditorDocument) -> Bool {
        endGesture(document)
        coalescingKey = nil
        guard let next = stack.redo(from: document.snapshot) else {
            return false
        }
        document.restore(next)
        isDirty = document.snapshot != saved
        return true
    }

    public mutating func setSaved(_ snapshot: EditorSnapshot) {
        saved = snapshot
    }

    public mutating func didSave(_ snapshot: EditorSnapshot, document: EditorDocument) {
        saved = snapshot
        isDirty = document.snapshot != snapshot
    }
}
