import CoreGraphics
import Foundation

extension WindowInfo {
    public static func parse(_ list: [[String: Any]], excludingPID: pid_t, keeping keptIDs: Set<UInt32> = []) -> [WindowInfo] {
        list.compactMap { entry in
            guard (entry[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let pid = (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  let number = (entry[kCGWindowNumber as String] as? NSNumber)?.uint32Value,
                  pid != excludingPID || keptIDs.contains(number),
                  let boundsDict = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width >= 40, bounds.height >= 40
            else {
                return nil
            }
            return WindowInfo(
                windowID: number, frame: bounds, ownerPID: pid,
                ownerName: entry[kCGWindowOwnerName as String] as? String, title: entry[kCGWindowName as String] as? String
            )
        }
    }

    private static let clickSamples: [CGFloat] = [0.5, 0.25, 0.75]

    public static func withoutClickThrough(
        _ windows: [WindowInfo], in list: [[String: Any]], frontmost: (_ point: CGPoint, _ below: UInt32) -> UInt32?
    ) -> [WindowInfo] {
        let order = list.compactMap { ($0[kCGWindowNumber as String] as? NSNumber)?.uint32Value }
        return windows.filter { window in
            guard let index = order.firstIndex(of: window.windowID) else {
                return true
            }
            let windowAbove = index > 0 ? order[index - 1] : 0
            let hits = clickSamples.compactMap { fraction in
                frontmost(CGPoint(x: window.frame.minX + window.frame.width * fraction, y: window.frame.minY + window.frame.height * fraction), windowAbove)
            }
            return hits.isEmpty || hits.contains(window.windowID)
        }
    }
}
