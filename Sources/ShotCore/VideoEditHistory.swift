import Foundation

public struct VideoEdit: Equatable, Sendable {
    public var project: Project
    public var options: VideoExportOptions

    public init(project: Project, options: VideoExportOptions) {
        self.project = project
        self.options = options
    }
}

public struct VideoEditHistory {
    private var stack = UndoStack<VideoEdit>()
    private var coalescingKey: String?

    public init() {}

    public var canUndo: Bool { stack.canUndo }
    public var canRedo: Bool { stack.canRedo }

    public mutating func reset() {
        self = VideoEditHistory()
    }

    public mutating func stopCoalescing() {
        coalescingKey = nil
    }

    public mutating func record(_ before: VideoEdit) {
        stack.record(before)
        coalescingKey = nil
    }

    public mutating func recordChange(from before: VideoEdit, recording: Bool = true, coalescing key: String? = nil) {
        guard recording, key == nil || key != coalescingKey else {
            return
        }
        stack.record(before)
        coalescingKey = key
    }

    public mutating func undo(from current: VideoEdit) -> VideoEdit? {
        stack.undo(from: current)
    }

    public mutating func redo(from current: VideoEdit) -> VideoEdit? {
        stack.redo(from: current)
    }
}
