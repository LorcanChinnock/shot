import Foundation
import os

extension Logger {
    public static func shot(_ category: String) -> Logger {
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "Shot", category: category)
    }
}
