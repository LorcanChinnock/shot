import AppKit
import Darwin
import Foundation
import os
import QuartzCore

enum Perf {
    static let signposter = OSSignposter(logger: .shot("perf"))

    static func millisecondsSinceLaunch() -> Int? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else {
            return nil
        }
        let start = info.kp_proc.p_un.__p_starttime
        let started = Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000
        return Int((Date().timeIntervalSince1970 - started) * 1000)
    }

    static func begin(_ name: StaticString) -> OSSignpostIntervalState? {
        guard signposter.isEnabled else {
            return nil
        }
        return signposter.beginInterval(name, id: signposter.makeSignpostID())
    }

    @MainActor
    static func endAtCommit(_ name: StaticString, _ interval: OSSignpostIntervalState?, _ what: String) {
        guard let interval else {
            return
        }
        CATransaction.setCompletionBlock {
            signposter.endInterval(name, interval, "\(what, privacy: .public)")
        }
    }

    @MainActor
    static func measureWindowOpen(_ what: String, since interval: OSSignpostIntervalState? = nil) {
        endAtCommit("Window open", interval ?? begin("Window open"), what)
    }

    @MainActor
    static func watchMenuOpening() {
        guard signposter.isEnabled else {
            return
        }
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { notification in
            let opened = (notification.object as? NSMenu).map(ObjectIdentifier.init)
            MainActor.assumeIsolated {
                guard let opened, opened != NSApp.mainMenu.map(ObjectIdentifier.init) else {
                    return
                }
                RunLoop.main.perform(inModes: [.eventTracking]) {
                    signposter.emitEvent("Menu shown")
                }
            }
        }
    }
}
