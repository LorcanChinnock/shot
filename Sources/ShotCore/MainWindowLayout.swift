import Foundation

public enum MainWindowLayout {
    public static let minWidth = 640.0
    public static let minContentWidth = 560.0

    public static func sidebarFits(windowWidth: Double, sidebarWidth: Double) -> Bool {
        windowWidth - sidebarWidth >= minContentWidth
    }

    public static func showsSidebar(windowWidth: Double, sidebarWidth: Double, wanted: Bool, revealed: Bool) -> Bool {
        sidebarFits(windowWidth: windowWidth, sidebarWidth: sidebarWidth) ? wanted : revealed
    }
}
