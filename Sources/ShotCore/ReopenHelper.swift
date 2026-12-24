import Foundation

public struct ReopenHelper: Sendable {
    let app: URL
    let processName: String
    let delay: Duration
    let opener: URL

    public init(app: URL, processName: String, delay: Duration, opener: URL = URL(fileURLWithPath: "/usr/bin/open")) {
        self.app = app
        self.processName = processName
        self.delay = delay
        self.opener = opener
    }

    @discardableResult
    public func start() throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c",
            #"/bin/sleep "$1"; /usr/bin/pgrep -x -U "$(/usr/bin/id -u)" "$2" >/dev/null || "$3" "$4""#,
            "reopen", String(delay / .seconds(1)), processName, opener.path, app.path,
        ]
        try process.run()
        return process
    }
}
