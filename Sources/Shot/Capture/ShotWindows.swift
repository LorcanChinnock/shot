import AppKit

@MainActor
enum ShotWindows {
    static var capturable: Set<CGWindowID> {
        Set([MainWindowController.windowID].compactMap(\.self))
    }
}
