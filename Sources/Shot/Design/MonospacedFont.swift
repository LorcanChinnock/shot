import AppKit
import Synchronization

enum MonospacedFont {
    private struct Key: Hashable {
        let size: CGFloat
        let weight: CGFloat
    }

    private static let heldForTheLifeOfTheApp = Mutex<[Key: NSFont]>([:])

    static func system(ofSize size: CGFloat, weight: NSFont.Weight) -> NSFont {
        heldForTheLifeOfTheApp.withLock { fonts in
            let key = Key(size: size, weight: weight.rawValue)
            if let font = fonts[key] {
                return font
            }
            let font = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
            fonts[key] = font
            return font
        }
    }
}
