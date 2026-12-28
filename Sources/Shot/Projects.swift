import Foundation
import ShotCore

extension ProjectStore {
    static let app = ProjectStore(bundleID: Bundle.main.bundleIdentifier ?? "com.lorcanwashere.Shot.dev")
}
