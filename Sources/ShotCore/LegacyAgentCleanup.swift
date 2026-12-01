import Foundation
import os

private let log = Logger.shot("agent-cleanup")

public enum LegacyAgentCleanup {
    static let keys = [
        "agentHandoff", "agentCapture", "sendToAgent", "sendToAgentPreset", "sendToAgentTerminal", "sendToAgentFolder",
        "sendToAgentCommand", "sendToAgentTemplate",
    ]
    static let files = ["agent.sock", "recording-marks.json", "Send to Agent"]

    static func linkPath(bundleID: String, folder: String = "/usr/local/bin") -> String {
        (folder as NSString).appendingPathComponent(bundleID == "dev.lorcan.Shot" ? "shot" : "shot-dev")
    }

    public static func run(bundleID: String, store: UserDefaults = .standard, support: URL? = nil, linkFolder: String = "/usr/local/bin") {
        for key in keys {
            store.removeObject(forKey: key)
        }
        let support = support ?? AppSupport.folder(bundleID: bundleID)
        for name in files {
            try? FileManager.default.removeItem(at: support.appendingPathComponent(name))
        }
        removeLink(at: linkPath(bundleID: bundleID, folder: linkFolder))
    }

    static func removeLink(at path: String) {
        guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: path), target.hasSuffix("/Contents/MacOS/shot-cli"),
              FileManager.default.isWritableFile(atPath: (path as NSString).deletingLastPathComponent)
        else {
            return
        }
        do {
            try FileManager.default.removeItem(atPath: path)
        } catch {
            log.error("Couldn't remove the shot command at \(path, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
