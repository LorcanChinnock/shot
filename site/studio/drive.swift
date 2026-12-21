import Cocoa

let source = CGEventSource(stateID: .hidSystemState)
let started = Date()

func pause(_ ms: Double) { usleep(useconds_t(ms * 1000)) }

func pointer() -> CGPoint { CGEvent(source: nil)!.location }

func mouse(_ type: CGEventType, _ point: CGPoint, flags: CGEventFlags = []) {
    let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)!
    event.flags = flags
    event.post(tap: .cghidEventTap)
}

func glide(to end: CGPoint, ms: Double, type: CGEventType = .mouseMoved) {
    let start = pointer()
    let steps = max(2, Int(ms / 8))
    let bend = min(40, hypot(end.x - start.x, end.y - start.y) * 0.06)
    let began = Date()
    for step in 1...steps {
        let linear = Double(step) / Double(steps)
        let eased = linear * linear * linear * (linear * (linear * 6 - 15) + 10)
        let arc = type == .mouseMoved ? sin(eased * .pi) * bend : 0
        mouse(type, CGPoint(x: start.x + (end.x - start.x) * eased, y: start.y + (end.y - start.y) * eased - arc))
        let due = began.addingTimeInterval(ms * linear / 1000).timeIntervalSinceNow
        if due > 0 { usleep(useconds_t(due * 1_000_000)) }
    }
}

let codes: [String: CGKeyCode] = ["a": 0, "s": 1, "h": 4, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "p": 35, "n": 45, "g": 5, "1": 18, "2": 19, "0": 29, "4": 21, "5": 23, "8": 28, "9": 25, "return": 36, "tab": 48, "space": 49, "delete": 51, "esc": 53]
let modifiers: [String: CGEventFlags] = ["cmd": .maskCommand, "shift": .maskShift, "ctrl": .maskControl, "alt": .maskAlternate]

func press(_ chord: String) {
    var parts = chord.split(separator: "+").map(String.init)
    let key = parts.removeLast()
    let flags = parts.reduce(CGEventFlags()) { $0.union(modifiers[$1]!) }
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: source, virtualKey: codes[key]!, keyDown: down)!
        event.flags = flags
        event.post(tap: .cghidEventTap)
        pause(40)
    }
}

func type(_ text: String, ms: Double) {
    for character in text {
        var units = Array(String(character).utf16)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)!
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: &units)
            event.post(tap: .cghidEventTap)
        }
        pause(ms)
    }
}

func scroll(_ distance: Int, ms: Double) {
    let steps = max(2, Int(ms / 16))
    var sent = 0
    for step in 1...steps {
        let linear = Double(step) / Double(steps)
        let eased = linear < 0.5 ? 2 * linear * linear : 1 - pow(-2 * linear + 2, 2) / 2
        let target = Int(Double(distance) * eased)
        CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 1, wheel1: Int32(sent - target), wheel2: 0, wheel3: 0)!.post(tap: .cghidEventTap)
        sent = target
        pause(16)
    }
}

func windows() {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
    for window in list {
        let owner = window[kCGWindowOwnerName as String] as? String ?? ""
        let name = window[kCGWindowName as String] as? String ?? ""
        let bounds = window[kCGWindowBounds as String] as! [String: Double]
        if bounds["Width"]! > 60 { print(owner, "|", name, "|", Int(bounds["X"]!), Int(bounds["Y"]!), Int(bounds["Width"]!), Int(bounds["Height"]!)) }
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "windows" {
    windows()
    exit(0)
}
guard let path = arguments.first, let script = try? String(contentsOfFile: path, encoding: .utf8) else {
    print("usage: drive <script> | drive windows")
    exit(2)
}
for line in script.split(separator: "\n") {
    let words = line.split(separator: " ").map(String.init)
    guard let verb = words.first else { continue }
    let numbers = words.dropFirst().compactMap(Double.init)
    switch verb {
    case "wait": pause(numbers[0])
    case "move": glide(to: CGPoint(x: numbers[0], y: numbers[1]), ms: numbers[2])
    case "click":
        mouse(.leftMouseDown, pointer())
        pause(90)
        mouse(.leftMouseUp, pointer())
    case "drag":
        mouse(.leftMouseDown, pointer())
        pause(160)
        glide(to: CGPoint(x: numbers[0], y: numbers[1]), ms: numbers[2], type: .leftMouseDragged)
        pause(220)
        mouse(.leftMouseUp, pointer())
    case "key": press(words[1])
    case "type": type(words.dropFirst(2).joined(separator: " "), ms: numbers[0])
    case "scroll": scroll(Int(numbers[0]), ms: numbers[1])
    case "shell":
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", words.dropFirst().joined(separator: " ")]
        try? process.run()
        process.waitUntilExit()
    case "mark": print("\(words[1]) \(String(format: "%.2f", Date().timeIntervalSince(started)))")
    default: print("unknown \(verb)")
    }
    fflush(stdout)
}
