import CoreGraphics
import Foundation

public enum SVGPathError: Error, Equatable, Sendable {
    case mustStartWithMove(at: Int)
    case unknownCommand(Character, at: Int)
    case expectedNumber(at: Int)
    case expectedFlag(at: Int)
    case expectedCommand(at: Int)
}

public enum SVGPath {
    public static func path(_ data: String) throws -> CGPath {
        var reader = Reader(Array(data.utf8))
        var builder = Builder()
        var command: UInt8?
        reader.skipSeparators()
        while !reader.isAtEnd {
            let start = reader.offset
            if let letter = reader.commandLetter() {
                command = letter
            } else if let byte = reader.peek, !Reader.startsNumber(byte) {
                throw SVGPathError.unknownCommand(reader.character ?? Character(Unicode.Scalar(byte)), at: start)
            } else if command.map(Self.isClose) ?? false {
                throw SVGPathError.expectedCommand(at: start)
            }
            guard let current = command, !builder.isEmpty || current | 0x20 == UInt8(ascii: "m") else {
                throw SVGPathError.mustStartWithMove(at: start)
            }
            try builder.apply(current, from: &reader)
            command = Self.repeated(current)
            reader.skipSeparators()
        }
        return builder.path
    }

    private static func isClose(_ command: UInt8) -> Bool {
        command | 0x20 == UInt8(ascii: "z")
    }

    private static func repeated(_ command: UInt8) -> UInt8 {
        switch command {
        case UInt8(ascii: "M"): UInt8(ascii: "L")
        case UInt8(ascii: "m"): UInt8(ascii: "l")
        default: command
        }
    }
}

private struct Reader {
    let bytes: [UInt8]
    var offset = 0

    init(_ bytes: [UInt8]) {
        self.bytes = bytes
    }

    var isAtEnd: Bool { offset >= bytes.count }
    var peek: UInt8? { isAtEnd ? nil : bytes[offset] }
    var character: Character? { String(decoding: bytes[offset...].prefix(4), as: UTF8.self).first }

    static func startsNumber(_ byte: UInt8) -> Bool {
        isDigit(byte) || byte == UInt8(ascii: "-") || byte == UInt8(ascii: "+") || byte == UInt8(ascii: ".")
    }

    static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }

    private static let commands = Set("MmLlHhVvCcSsQqTtAaZz".utf8)
    private static let separators: Set<UInt8> = [0x20, 0x09, 0x0A, 0x0D, 0x0C, UInt8(ascii: ",")]

    mutating func skipSeparators() {
        while let byte = peek, Self.separators.contains(byte) {
            offset += 1
        }
    }

    mutating func commandLetter() -> UInt8? {
        guard let byte = peek, Self.commands.contains(byte) else {
            return nil
        }
        offset += 1
        return byte
    }

    mutating func number() throws -> CGFloat {
        skipSeparators()
        let start = offset
        if let sign = peek, sign == UInt8(ascii: "-") || sign == UInt8(ascii: "+") {
            offset += 1
        }
        let whole = digits()
        var fraction = 0
        if peek == UInt8(ascii: ".") {
            offset += 1
            fraction = digits()
        }
        guard whole + fraction > 0 else {
            offset = start
            throw SVGPathError.expectedNumber(at: start)
        }
        if let marker = peek, marker == UInt8(ascii: "e") || marker == UInt8(ascii: "E") {
            let beforeExponent = offset
            offset += 1
            if let sign = peek, sign == UInt8(ascii: "-") || sign == UInt8(ascii: "+") {
                offset += 1
            }
            if digits() == 0 {
                offset = beforeExponent
            }
        }
        guard let text = String(bytes: bytes[start..<offset], encoding: .ascii), let value = Double(text), value.isFinite else {
            throw SVGPathError.expectedNumber(at: start)
        }
        return CGFloat(value)
    }

    mutating func flag() throws -> Bool {
        skipSeparators()
        switch peek {
        case UInt8(ascii: "0"):
            offset += 1
            return false
        case UInt8(ascii: "1"):
            offset += 1
            return true
        default:
            throw SVGPathError.expectedFlag(at: offset)
        }
    }

    mutating func point() throws -> CGPoint {
        let x = try number()
        return CGPoint(x: x, y: try number())
    }

    private mutating func digits() -> Int {
        let start = offset
        while let byte = peek, Self.isDigit(byte) {
            offset += 1
        }
        return offset - start
    }
}

private struct Builder {
    let path = CGMutablePath()
    var current = CGPoint.zero
    var subpathStart = CGPoint.zero
    var lastCubicControl: CGPoint?
    var lastQuadControl: CGPoint?
    var isEmpty = true

    mutating func apply(_ command: UInt8, from reader: inout Reader) throws {
        let relative = (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(command)
        let origin = relative ? current : .zero
        var cubicControl: CGPoint?
        var quadControl: CGPoint?
        switch command | 0x20 {
        case UInt8(ascii: "m"):
            let to = try reader.point() + origin
            path.move(to: to)
            current = to
            subpathStart = to
            isEmpty = false
        case UInt8(ascii: "l"):
            let to = try reader.point() + origin
            path.addLine(to: to)
            current = to
        case UInt8(ascii: "h"):
            let to = CGPoint(x: try reader.number() + origin.x, y: current.y)
            path.addLine(to: to)
            current = to
        case UInt8(ascii: "v"):
            let to = CGPoint(x: current.x, y: try reader.number() + origin.y)
            path.addLine(to: to)
            current = to
        case UInt8(ascii: "c"):
            let first = try reader.point() + origin
            let second = try reader.point() + origin
            let to = try reader.point() + origin
            path.addCurve(to: to, control1: first, control2: second)
            cubicControl = second
            current = to
        case UInt8(ascii: "s"):
            let first = Self.reflect(lastCubicControl, about: current)
            let second = try reader.point() + origin
            let to = try reader.point() + origin
            path.addCurve(to: to, control1: first, control2: second)
            cubicControl = second
            current = to
        case UInt8(ascii: "q"):
            let control = try reader.point() + origin
            let to = try reader.point() + origin
            path.addQuadCurve(to: to, control: control)
            quadControl = control
            current = to
        case UInt8(ascii: "t"):
            let control = Self.reflect(lastQuadControl, about: current)
            let to = try reader.point() + origin
            path.addQuadCurve(to: to, control: control)
            quadControl = control
            current = to
        case UInt8(ascii: "a"):
            let radiusX = try reader.number()
            let radiusY = try reader.number()
            let rotation = try reader.number()
            let largeArc = try reader.flag()
            let sweep = try reader.flag()
            let to = try reader.point() + origin
            SVGArc(from: current, to: to, radii: CGSize(width: radiusX, height: radiusY), degrees: rotation, largeArc: largeArc, sweep: sweep).add(to: path)
            current = to
        default:
            path.closeSubpath()
            current = subpathStart
        }
        lastCubicControl = cubicControl
        lastQuadControl = quadControl
    }

    private static func reflect(_ control: CGPoint?, about point: CGPoint) -> CGPoint {
        guard let control else {
            return point
        }
        return CGPoint(x: 2 * point.x - control.x, y: 2 * point.y - control.y)
    }
}

private func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
    CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
}

struct SVGArc {
    let from: CGPoint
    let to: CGPoint
    let radii: CGSize
    let degrees: CGFloat
    let largeArc: Bool
    let sweep: Bool

    private static let quarterTurn = CGFloat.pi / 2

    func add(to path: CGMutablePath) {
        guard from != to else {
            return
        }
        var radiusX = abs(radii.width)
        var radiusY = abs(radii.height)
        guard radiusX > 0, radiusY > 0 else {
            path.addLine(to: to)
            return
        }
        let angle = degrees * .pi / 180
        let cosine = cos(angle), sine = sin(angle)
        let halfX = (from.x - to.x) / 2, halfY = (from.y - to.y) / 2
        let primeX = cosine * halfX + sine * halfY
        let primeY = -sine * halfX + cosine * halfY
        let stretch = (primeX * primeX) / (radiusX * radiusX) + (primeY * primeY) / (radiusY * radiusY)
        if stretch > 1 {
            radiusX *= stretch.squareRoot()
            radiusY *= stretch.squareRoot()
        }
        let numerator = radiusX * radiusX * radiusY * radiusY - radiusX * radiusX * primeY * primeY - radiusY * radiusY * primeX * primeX
        let denominator = radiusX * radiusX * primeY * primeY + radiusY * radiusY * primeX * primeX
        var factor = (max(numerator, 0) / denominator).squareRoot()
        if largeArc == sweep {
            factor = -factor
        }
        let centerPrimeX = factor * radiusX * primeY / radiusY
        let centerPrimeY = -factor * radiusY * primeX / radiusX
        let center = CGPoint(
            x: cosine * centerPrimeX - sine * centerPrimeY + (from.x + to.x) / 2,
            y: sine * centerPrimeX + cosine * centerPrimeY + (from.y + to.y) / 2
        )
        let start = atan2((primeY - centerPrimeY) / radiusY, (primeX - centerPrimeX) / radiusX)
        let end = atan2((-primeY - centerPrimeY) / radiusY, (-primeX - centerPrimeX) / radiusX)
        var delta = end - start
        if sweep, delta < 0 {
            delta += 2 * .pi
        } else if !sweep, delta > 0 {
            delta -= 2 * .pi
        }
        let pieces = max(Int((abs(delta) / Self.quarterTurn - 0.001).rounded(.up)), 1)
        let step = delta / CGFloat(pieces)
        let handle = 4 / 3 * tan(step / 4)
        func onEllipse(_ theta: CGFloat) -> CGPoint {
            let x = radiusX * cos(theta), y = radiusY * sin(theta)
            return CGPoint(x: center.x + cosine * x - sine * y, y: center.y + sine * x + cosine * y)
        }
        func tangent(_ theta: CGFloat) -> CGPoint {
            let x = -radiusX * sin(theta), y = radiusY * cos(theta)
            return CGPoint(x: cosine * x - sine * y, y: sine * x + cosine * y)
        }
        var theta = start
        var point = from
        for piece in 1...pieces {
            let next = theta + step
            let nextPoint = piece == pieces ? to : onEllipse(next)
            let leaving = tangent(theta), arriving = tangent(next)
            path.addCurve(
                to: nextPoint,
                control1: CGPoint(x: point.x + handle * leaving.x, y: point.y + handle * leaving.y),
                control2: CGPoint(x: nextPoint.x - handle * arriving.x, y: nextPoint.y - handle * arriving.y)
            )
            theta = next
            point = nextPoint
        }
    }
}
