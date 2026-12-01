import Foundation

public enum UndoRoute: Equatable, Sendable {
    case field
    case finishEditingThenEditor
    case editor
    case none

    public static func choose(editingField: Bool, fieldCan: Bool, editorCan: Bool, redo: Bool = false, finishingRecords: Bool = false) -> UndoRoute {
        if editingField, fieldCan {
            return .field
        }
        guard editorCan else {
            return .none
        }
        guard editingField else {
            return .editor
        }
        return redo && finishingRecords ? .none : .finishEditingThenEditor
    }

    public var isEnabled: Bool { self != .none }
}
