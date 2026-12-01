import Foundation

public enum UpdateCheckResult: Equatable, Sendable {
    case upToDate
    case found(version: String)
}

public enum UpdateStatus: Equatable, Sendable {
    case off
    case available(version: String)
    case upToDate
    case lastChecked(Date)
    case notChecked

    public init(hasFeed: Bool, pendingVersion: String?, lastResult: UpdateCheckResult?, lastCheck: Date?) {
        guard hasFeed else {
            self = .off
            return
        }
        if let pendingVersion {
            self = .available(version: pendingVersion)
            return
        }
        switch lastResult {
        case .found(let version):
            self = .available(version: version)
        case .upToDate:
            self = .upToDate
        case nil:
            self = lastCheck.map { .lastChecked($0) } ?? .notChecked
        }
    }

    public var availableVersion: String? {
        if case .available(let version) = self {
            return version
        }
        return nil
    }
}
