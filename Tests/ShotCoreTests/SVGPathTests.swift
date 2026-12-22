import CoreGraphics
import Testing
@testable import ShotCore

private struct Element: Equatable, CustomStringConvertible {
    let type: CGPathElementType
    let points: [CGPoint]

    var description: String { "\(type.rawValue) \(points)" }

    static func move(_ x: CGFloat, _ y: CGFloat) -> Element { Element(type: .moveToPoint, points: [CGPoint(x: x, y: y)]) }
    static func line(_ x: CGFloat, _ y: CGFloat) -> Element { Element(type: .addLineToPoint, points: [CGPoint(x: x, y: y)]) }
    static let close = Element(type: .closeSubpath, points: [])
}

private func elements(of path: CGPath) -> [Element] {
    var found: [Element] = []
    path.applyWithBlock { pointer in
        let element = pointer.pointee
        let count = switch element.type {
        case .moveToPoint, .addLineToPoint: 1
        case .addQuadCurveToPoint: 2
        case .addCurveToPoint: 3
        default: 0
        }
        let points = (0..<count).map { index in
            let point = element.points[index]
            return CGPoint(x: (point.x * 1000).rounded() / 1000, y: (point.y * 1000).rounded() / 1000)
        }
        found.append(Element(type: element.type, points: points))
    }
    return found
}

private func parsed(_ data: String) throws -> [Element] {
    elements(of: try SVGPath.path(data))
}

private func failure(of data: String) -> SVGPathError? {
    do {
        _ = try SVGPath.path(data)
        return nil
    } catch let error as SVGPathError {
        return error
    } catch {
        return nil
    }
}

@Test func straightLinesReadTheSameAbsoluteAndRelative() throws {
    let expected: [Element] = [.move(10, 10), .line(20, 10), .line(20, 20), .line(10, 20), .close]
    #expect(try parsed("M10 10 H20 V20 H10 Z") == expected)
    #expect(try parsed("m10,10 h10 v10 h-10 z") == expected)
    #expect(try parsed("M10 10 L20 10 L20 20 L10 20 Z") == expected)
    #expect(try parsed("m10 10 l10 0 l0 10 l-10 0z") == expected)
}

@Test func pointsAfterAMoveAreLines() throws {
    #expect(try parsed("M0 0 10 10 20 0") == [.move(0, 0), .line(10, 10), .line(20, 0)])
    #expect(try parsed("m5 5 10 0 0 10") == [.move(5, 5), .line(15, 5), .line(15, 15)])
    #expect(try parsed("M0 0 L1 1 2 2") == [.move(0, 0), .line(1, 1), .line(2, 2)])
}

@Test func numbersCanBeWrittenWithoutSeparators() throws {
    #expect(try parsed("M1.5.5L-2-3") == [.move(1.5, 0.5), .line(-2, -3)])
    #expect(try parsed("M1e1 2E-1 L+3,.25") == [.move(10, 0.2), .line(3, 0.25)])
    #expect(try parsed("  M 0\t0\n\rL 1 , 1  ") == [.move(0, 0), .line(1, 1)])
}

@Test func aSmoothCubicMirrorsTheLastControlPoint() throws {
    let curve = try parsed("M0 0 C0 10 10 10 10 0 S20 -10 20 0")
    #expect(curve.count == 3)
    #expect(curve[2] == Element(type: .addCurveToPoint, points: [CGPoint(x: 10, y: -10), CGPoint(x: 20, y: -10), CGPoint(x: 20, y: 0)]))
    #expect(try parsed("m0 0 c0 10 10 10 10 0 s10 -10 10 0") == curve)
    let alone = try parsed("M0 0 S5 5 10 0")
    #expect(alone[1].points.first == .zero)
}

@Test func aSmoothQuadraticMirrorsTheLastControlPoint() throws {
    let curve = try parsed("M0 0 Q5 10 10 0 T20 0")
    #expect(curve[1] == Element(type: .addQuadCurveToPoint, points: [CGPoint(x: 5, y: 10), CGPoint(x: 10, y: 0)]))
    #expect(curve[2] == Element(type: .addQuadCurveToPoint, points: [CGPoint(x: 15, y: -10), CGPoint(x: 20, y: 0)]))
    #expect(try parsed("m0 0 q5 10 10 0 t10 0") == curve)
    let afterLine = try parsed("M0 0 L10 0 T20 0")
    #expect(afterLine[2].points.first == CGPoint(x: 10, y: 0))
}

@Test func anArcFollowsItsCircle() throws {
    let path = try SVGPath.path("M0 0 A10 10 0 0 1 20 0")
    let box = path.boundingBoxOfPath
    #expect(abs(box.minX) < 0.001 && abs(box.maxX - 20) < 0.001)
    #expect(abs(box.minY + 10) < 0.001 && abs(box.maxY) < 0.001)
    let other = try SVGPath.path("M0 0 A10 10 0 0 0 20 0").boundingBoxOfPath
    #expect(abs(other.maxY - 10) < 0.001 && abs(other.minY) < 0.001)
    #expect(try parsed("M0 0 a10 10 0 0 1 20 0") == elements(of: path))
}

@Test func twoHalfArcsMatchCoreGraphicsCircle() throws {
    let drawn = try SVGPath.path("M43 24 A19 19 0 0 1 5 24 A19 19 0 0 1 43 24 Z")
    let circle = CGPath(ellipseIn: CGRect(x: 5, y: 5, width: 38, height: 38), transform: nil)
    #expect(drawn.boundingBoxOfPath.insetBy(dx: -0.001, dy: -0.001).contains(circle.boundingBoxOfPath))
    for angle in stride(from: 0.0, to: 2 * Double.pi, by: 0.1) {
        let inside = CGPoint(x: 24 + 18.9 * cos(angle), y: 24 + 18.9 * sin(angle))
        let outside = CGPoint(x: 24 + 19.1 * cos(angle), y: 24 + 19.1 * sin(angle))
        #expect(drawn.contains(inside) && !drawn.contains(outside))
    }
}

@Test func anArcFlagNeedsNoSeparator() throws {
    #expect(try parsed("M0 0a5 5 0 1010 0") == parsed("M0 0 A5 5 0 1 0 10 0"))
}

@Test func anArcTooSmallToReachGrowsAndAFlatOneIsALine() throws {
    let grown = try SVGPath.path("M0 0 A1 1 0 0 1 20 0").boundingBoxOfPath
    #expect(abs(grown.height - 10) < 0.001)
    #expect(try parsed("M0 0 A0 5 0 0 1 20 0") == [.move(0, 0), .line(20, 0)])
    #expect(try parsed("M5 5 A5 5 0 0 1 5 5") == [.move(5, 5)])
}

@Test func aTurnedEllipseKeepsItsEnds() throws {
    let arc = try parsed("M0 0 A20 10 45 0 1 20 20")
    #expect(arc.last?.points.last == CGPoint(x: 20, y: 20))
    #expect(arc.dropFirst().allSatisfy { $0.type == .addCurveToPoint })
}

@Test func relativeCommandsAfterACloseStartFromTheSubpath() throws {
    #expect(try parsed("M10 10 l5 0 z l0 5") == [.move(10, 10), .line(15, 10), .close, .line(10, 15)])
    #expect(try parsed("M10 10 h5 z m1 1 h2") == [.move(10, 10), .line(15, 10), .close, .move(11, 11), .line(13, 11)])
}

@Test func emptyDataIsAnEmptyPath() throws {
    #expect(try SVGPath.path("").isEmpty)
    #expect(try SVGPath.path(" \n ").isEmpty)
}

@Test func badDataSaysWhatWentWrongAndWhere() {
    #expect(failure(of: "L10 10") == .mustStartWithMove(at: 0))
    #expect(failure(of: "10 10") == .mustStartWithMove(at: 0))
    #expect(failure(of: "M0 0 X") == .unknownCommand("X", at: 5))
    #expect(failure(of: "M0 0 L1 1e") == .unknownCommand("e", at: 9))
    #expect(failure(of: "M0 0 L1 1 🙂") == .unknownCommand("🙂", at: 10))
    #expect(failure(of: "M0") == .expectedNumber(at: 2))
    #expect(failure(of: "M0 0 L.") == .expectedNumber(at: 6))
    #expect(failure(of: "M0 0 L-") == .expectedNumber(at: 6))
    #expect(failure(of: "M1e999 0") == .expectedNumber(at: 1))
    #expect(failure(of: "M0 0 C1 1 2 2") == .expectedNumber(at: 13))
    #expect(failure(of: "M0 0 A5 5 0 2 0 1 1") == .expectedFlag(at: 12))
    #expect(failure(of: "M0 0 A5 5 0 1") == .expectedFlag(at: 13))
    #expect(failure(of: "M0 0 Z 5") == .expectedCommand(at: 7))
}
