import Foundation

public struct ImageMetadata: Equatable, Sendable {
    public var windowShadow: Bool
    public var projectID: String?

    public init(windowShadow: Bool = false, projectID: String? = nil) {
        self.windowShadow = windowShadow
        self.projectID = projectID
    }
}

extension ImageMetadata {
    public static let windowShadowComment = "Shot: includes the macOS window shadow"
    public static let xmpNamespace = "https://shot.lorcanchinnock.com/ns/capture/1.0/"
}
