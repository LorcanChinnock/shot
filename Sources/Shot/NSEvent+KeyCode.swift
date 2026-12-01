import AppKit
import ShotCore

extension NSEvent {
    var key: KeyCode? { KeyCode(rawValue: keyCode) }
}
