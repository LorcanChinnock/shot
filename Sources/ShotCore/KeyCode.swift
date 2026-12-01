import CoreGraphics

public enum KeyCode: UInt16, CaseIterable, Sendable {
    case a = 0, s = 1, d = 2, f = 3, h = 4, g = 5, z = 6, x = 7, c = 8, v = 9
    case b = 11, q = 12, w = 13, e = 14, r = 15, y = 16, t = 17
    case one = 18, two = 19, three = 20, four = 21, six = 22, five = 23
    case equal = 24, nine = 25, seven = 26, minus = 27, eight = 28, zero = 29
    case rightBracket = 30, o = 31, u = 32, leftBracket = 33, i = 34, p = 35
    case returnKey = 36, l = 37, j = 38, quote = 39, k = 40, semicolon = 41, backslash = 42
    case comma = 43, slash = 44, n = 45, m = 46, period = 47
    case tab = 48, space = 49, grave = 50, delete = 51, escape = 53
    case keypadEnter = 76
    case keypad0 = 82, keypad1 = 83, keypad2 = 84, keypad3 = 85, keypad4 = 86
    case keypad5 = 87, keypad6 = 88, keypad7 = 89, keypad8 = 91, keypad9 = 92
    case f5 = 96, f6 = 97, f7 = 98, f3 = 99, f8 = 100, f9 = 101, f11 = 103, f10 = 109, f12 = 111
    case home = 115, pageUp = 116, forwardDelete = 117, f4 = 118, end = 119, f2 = 120, pageDown = 121, f1 = 122
    case leftArrow = 123, rightArrow = 124, downArrow = 125, upArrow = 126

    public init?(_ rawValue: UInt32) {
        guard let narrowed = UInt16(exactly: rawValue) else {
            return nil
        }
        self.init(rawValue: narrowed)
    }

    public var isReturn: Bool { self == .returnKey || self == .keypadEnter }

    public var isDelete: Bool { self == .delete || self == .forwardDelete }

    public var isArrow: Bool { arrow != nil }

    public var arrow: (right: CGFloat, up: CGFloat)? {
        switch self {
        case .leftArrow: (right: -1, up: 0)
        case .rightArrow: (right: 1, up: 0)
        case .downArrow: (right: 0, up: -1)
        case .upArrow: (right: 0, up: 1)
        default: nil
        }
    }

    public func arrow(step: CGFloat) -> (right: CGFloat, up: CGFloat)? {
        arrow.map { (right: $0.right * step, up: $0.up * step) }
    }

    public var label: String? {
        switch self {
        case .a: "A"
        case .s: "S"
        case .d: "D"
        case .f: "F"
        case .h: "H"
        case .g: "G"
        case .z: "Z"
        case .x: "X"
        case .c: "C"
        case .v: "V"
        case .b: "B"
        case .q: "Q"
        case .w: "W"
        case .e: "E"
        case .r: "R"
        case .y: "Y"
        case .t: "T"
        case .one: "1"
        case .two: "2"
        case .three: "3"
        case .four: "4"
        case .six: "6"
        case .five: "5"
        case .equal: "="
        case .nine: "9"
        case .seven: "7"
        case .minus: "-"
        case .eight: "8"
        case .zero: "0"
        case .rightBracket: "]"
        case .o: "O"
        case .u: "U"
        case .leftBracket: "["
        case .i: "I"
        case .p: "P"
        case .returnKey: "↩"
        case .l: "L"
        case .j: "J"
        case .quote: "'"
        case .k: "K"
        case .semicolon: ";"
        case .backslash: "\\"
        case .comma: ","
        case .slash: "/"
        case .n: "N"
        case .m: "M"
        case .period: "."
        case .tab: "⇥"
        case .space: "Space"
        case .grave: "`"
        case .delete: "⌫"
        case .escape: "⎋"
        case .keypadEnter: nil
        case .keypad0: "Keypad 0"
        case .keypad1: "Keypad 1"
        case .keypad2: "Keypad 2"
        case .keypad3: "Keypad 3"
        case .keypad4: "Keypad 4"
        case .keypad5: "Keypad 5"
        case .keypad6: "Keypad 6"
        case .keypad7: "Keypad 7"
        case .keypad8: "Keypad 8"
        case .keypad9: "Keypad 9"
        case .f1: "F1"
        case .f2: "F2"
        case .f3: "F3"
        case .f4: "F4"
        case .f5: "F5"
        case .f6: "F6"
        case .f7: "F7"
        case .f8: "F8"
        case .f9: "F9"
        case .f10: "F10"
        case .f11: "F11"
        case .f12: "F12"
        case .home: "↖"
        case .end: "↘"
        case .pageUp: "⇞"
        case .pageDown: "⇟"
        case .forwardDelete: "⌦"
        case .leftArrow: "←"
        case .rightArrow: "→"
        case .downArrow: "↓"
        case .upArrow: "↑"
        }
    }
}
