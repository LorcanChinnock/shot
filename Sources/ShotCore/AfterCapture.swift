import Foundation

public struct AfterCapture: Equatable, Sendable {
    public enum Next: Equatable, Sendable {
        case editor
        case quickAccess
        case toast(String)
        case nothing
    }

    public var copies: Bool
    public var writesFile: Bool
    public var next: Next

    public init(copies: Bool, writesFile: Bool, next: Next) {
        self.copies = copies
        self.writesFile = writesFile
        self.next = next
    }

    public static func plan(prefs: Preferences, isVideo: Bool) -> AfterCapture {
        plan(
            copy: isVideo ? prefs.copyAfterRecording : prefs.copyAfterCapture, save: prefs.saveAfterCapture,
            quickAccess: prefs.quickAccessAfterCapture,
            openEditor: isVideo ? prefs.openEditorAfterRecording : prefs.openEditorAfterCapture, isVideo: isVideo
        )
    }

    static func plan(copy: Bool, save: Bool, quickAccess: Bool, openEditor: Bool, isVideo: Bool) -> AfterCapture {
        let next: Next = if openEditor {
            .editor
        } else if quickAccess {
            .quickAccess
        } else if copy {
            .toast(String(localized: "Copied"))
        } else if save {
            .toast(String(localized: "Saved"))
        } else {
            .nothing
        }
        return AfterCapture(copies: copy, writesFile: !isVideo && (save || quickAccess || openEditor), next: next)
    }
}

extension TemporaryCaptures {
    public static func toastNote(for file: URL) -> String {
        isTemporary(file) ? String(localized: " It's temporary: Shot deletes it after a day.") : ""
    }
}
