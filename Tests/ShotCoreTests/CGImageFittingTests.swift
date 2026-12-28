import CoreGraphics
import Testing
@testable import ShotCore

private func image(_ width: Int, _ height: Int) throws -> CGImage {
    let context = try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    return try #require(context.makeImage())
}

@Test func aVeryLongCaptureIsShrunkToTheLimitKeepingItsShape() throws {
    let long = try #require(try image(100, 2000).fitting(longestSide: 500))
    #expect(long.width == 25 && long.height == 500)
}

@Test func aCaptureWithinTheLimitIsLeftAlone() throws {
    let small = try image(300, 200)
    #expect(small.fitting(longestSide: 300) === small)
}
