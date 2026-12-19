import CoreGraphics
import Testing
@testable import ShotCore

private let windowRadii = CornerRadii(topLeft: 17, topRight: 17, bottomLeft: 17, bottomRight: 17)

private func windowImage(_ radii: CornerRadii, scale: CGFloat = 2, room: CGFloat = 0, alpha: CGFloat = 1, shadow: CGFloat = 0) throws -> CGImage {
    let size = CGSize(width: 300 + room * 2, height: 200 + room * 2)
    let ctx = try #require(CGContext.bitmap(width: Int(size.width * scale), height: Int(size.height * scale), format: .sRGB))
    ctx.scaleBy(x: scale, y: scale)
    ctx.setFillColor(CGColor(gray: 0, alpha: shadow))
    ctx.fill(CGRect(origin: .zero, size: size))
    ctx.setBlendMode(.copy)
    ctx.setFillColor(CGColor(gray: 1, alpha: alpha))
    ctx.fill(radii.outline(of: CGRect(x: room, y: room, width: 300, height: 200)))
    return try #require(ctx.makeImage())
}

private func expectClose(_ measured: CornerRadii, _ expected: CornerRadii, sourceLocation: SourceLocation = #_sourceLocation) {
    for corner in CornerRadii.Corner.allCases {
        #expect(abs(measured[corner] - expected[corner]) < 1, "\(corner): \(measured[corner])", sourceLocation: sourceLocation)
    }
}

@Test(arguments: [CGFloat(1), 2])
func aWindowsCornersAreReadFromItsPicture(scale: CGFloat) throws {
    expectClose(CornerRadii.measured(in: try windowImage(windowRadii, scale: scale), scale: scale), windowRadii)
}

@Test func eachCornerIsReadOnItsOwn() throws {
    let page = CornerRadii(bottomLeft: 12, bottomRight: 26)
    let measured = CornerRadii.measured(in: try windowImage(page), scale: 2)
    expectClose(measured, page)
    #expect(measured.topLeft == 0 && measured.topRight == 0)
}

@Test func aShadowAroundTheWindowIsNotPartOfItsShape() throws {
    expectClose(CornerRadii.measured(in: try windowImage(windowRadii, room: 40, shadow: 0.56), scale: 2), windowRadii)
}

@Test func aSeeThroughWindowStillHasItsCorners() throws {
    expectClose(CornerRadii.measured(in: try windowImage(windowRadii, alpha: 0.7), scale: 2), windowRadii)
}

@Test func anOpaqueOrEmptyPictureIsSquare() throws {
    #expect(CornerRadii.measured(in: try windowImage(.square), scale: 2) == .square)
    #expect(CornerRadii.measured(in: try windowImage(.square, alpha: 0), scale: 2) == .square)
}

@Test func onlyAScreenWithANotchIsRoundAndOnlyAtTheTop() {
    let notched = CornerRadii.screen(notchHeight: 38, includesMenuBar: true)
    #expect(notched.topLeft > 0 && notched.topLeft == notched.topRight)
    #expect(notched.bottomLeft == 0 && notched.bottomRight == 0)
    #expect(CornerRadii.screen(notchHeight: 0, includesMenuBar: true) == .square)
    #expect(CornerRadii.screen(notchHeight: 38, includesMenuBar: false) == .square)
}

@Test func aCornerOffTheScreenIsCutSquare() {
    let frame = CGRect(x: -50, y: 100, width: 300, height: 200)
    let visible = CGRect(x: 0, y: 100, width: 250, height: 200)
    #expect(windowRadii.clipped(from: frame, to: visible) == CornerRadii(topRight: 17, bottomRight: 17))
    #expect(windowRadii.clipped(from: frame, to: frame) == windowRadii)
}

@Test func insettingShrinksRoundCornersAndKeepsSquareOnesSquare() {
    let radii = CornerRadii(topLeft: 17, bottomRight: 2)
    #expect(radii.inset(by: 3) == CornerRadii(topLeft: 14))
}

@Test func theOutlineLeavesOutOnlyTheRoundCorners() {
    let rect = CGRect(x: 0, y: 0, width: 300, height: 200)
    let outline = CornerRadii(topLeft: 20, topRight: 20).outline(of: rect)
    #expect(outline.boundingBoxOfPath == rect)
    #expect(!outline.contains(CGPoint(x: 2, y: 198)) && !outline.contains(CGPoint(x: 298, y: 198)))
    #expect(outline.contains(CGPoint(x: 1, y: 1)) && outline.contains(CGPoint(x: 299, y: 1)))
}

@Test func aBracketFollowsItsCorner() {
    let rect = CGRect(x: 0, y: 0, width: 300, height: 200)
    let square = CornerRadii.square.bracket(at: .bottomLeft, of: rect)
    #expect(square.boundingBoxOfPath.origin == rect.origin)
    #expect(square.copy(strokingWithWidth: 2, lineCap: .butt, lineJoin: .miter, miterLimit: 10).contains(CGPoint(x: 0.5, y: 0.5)))

    let round = CornerRadii(topRight: 40).bracket(at: .topRight, of: rect)
    let roundBox = round.boundingBoxOfPath
    #expect(roundBox.maxX == rect.maxX && roundBox.maxY == rect.maxY)
    #expect(roundBox.width > square.boundingBoxOfPath.width)
    #expect(!round.copy(strokingWithWidth: 2, lineCap: .butt, lineJoin: .miter, miterLimit: 10).contains(CGPoint(x: 299.5, y: 199.5)))
}

@Test func aBracketStaysInsideASmallCapture() {
    let rect = CGRect(x: 0, y: 0, width: 24, height: 24)
    #expect(rect.contains(windowRadii.bracket(at: .topLeft, of: rect).boundingBoxOfPath))
}
