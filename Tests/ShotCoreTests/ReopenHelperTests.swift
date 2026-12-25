import Foundation
import Testing
@testable import ShotCore

@Test(arguments: [false, true])
func reopensTheAppOnlyWhenNothingElseHas(alreadyRunning: Bool) throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "Reopen \(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let name = "rh\(UUID().uuidString.prefix(8))"
    let app = folder.appending(path: "An \"odd\" $name.app")
    let running = Process()
    if alreadyRunning {
        let executable = folder.appending(path: name)
        try FileManager.default.createSymbolicLink(at: executable, withDestinationURL: URL(fileURLWithPath: "/bin/sleep"))
        running.executableURL = executable
        running.arguments = ["30"]
        try running.run()
    }
    defer {
        if running.isRunning {
            running.terminate()
        }
    }

    let helper = ReopenHelper(app: app, processName: name, delay: .milliseconds(200), opener: URL(fileURLWithPath: "/usr/bin/touch"))
    try helper.start().waitUntilExit()

    #expect(FileManager.default.fileExists(atPath: app.path) == !alreadyRunning)
}
