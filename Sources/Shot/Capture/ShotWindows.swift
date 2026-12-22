import AppKit

@MainActor
enum ShotWindows {
    static var capturable: Set<CGWindowID> {
        GlassWindow.windowIDs
    }
}
