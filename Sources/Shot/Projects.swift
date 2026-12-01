import Foundation
import ShotCore

extension ProjectStore {
    static let app = ProjectStore(bundleID: Bundle.main.bundleIdentifier ?? "dev.lorcan.Shot.dev")
}
