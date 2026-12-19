import Foundation

public struct UndoStack<State> {
    private var past: [State] = []
    private var future: [State] = []
    private var coalescingKey: String?

    public init() {}

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }

    public mutating func record(_ state: State, coalescing key: String? = nil) {
        past.append(state)
        future.removeAll()
        coalescingKey = key
    }

    public func continuesStep(coalescing key: String?) -> Bool {
        key != nil && key == coalescingKey
    }

    public mutating func stopCoalescing() {
        coalescingKey = nil
    }

    public mutating func undo(from current: State) -> State? {
        guard let previous = past.popLast() else {
            return nil
        }
        future.append(current)
        return previous
    }

    public mutating func redo(from current: State) -> State? {
        guard let next = future.popLast() else {
            return nil
        }
        past.append(current)
        return next
    }
}

extension UndoStack where State: Equatable {
    @discardableResult
    public mutating func record(_ before: State, endingAt after: State) -> Bool {
        guard before != after else {
            return false
        }
        record(before)
        return true
    }
}
