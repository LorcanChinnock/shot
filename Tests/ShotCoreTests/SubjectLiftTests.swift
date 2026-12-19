import CoreGraphics
import CoreVideo
import Foundation
import Testing
@testable import ShotCore

private func filled(width: Int, height: Int, red: CGFloat, green: CGFloat, blue: CGFloat) throws -> CGImage {
    let ctx = try #require(CGContext.bitmap(width: width, height: height, format: .sRGB))
    ctx.setFillColor(CGColor(srgbRed: red, green: green, blue: blue, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return try #require(ctx.makeImage())
}

private func floatMask(width: Int, height: Int, values: [Float32], format: OSType = kCVPixelFormatType_OneComponent32Float) throws -> CVPixelBuffer {
    var buffer: CVPixelBuffer?
    let status = CVPixelBufferCreate(nil, width, height, format, nil, &buffer)
    #expect(status == kCVReturnSuccess)
    let mask = try #require(buffer)
    CVPixelBufferLockBaseAddress(mask, [])
    defer { CVPixelBufferUnlockBaseAddress(mask, []) }
    let base = try #require(CVPixelBufferGetBaseAddress(mask))
    let stride = CVPixelBufferGetBytesPerRow(mask)
    if format == kCVPixelFormatType_OneComponent32Float {
        for y in 0..<height {
            let row = (base + y * stride).assumingMemoryBound(to: Float32.self)
            for x in 0..<width {
                row[x] = values[y * width + x]
            }
        }
    }
    return mask
}

@Test func theMaskKeepsTheSubjectAndClearsTheRest() throws {
    let photo = try filled(width: 4, height: 2, red: 1, green: 0, blue: 0)
    let alpha: [UInt8] = [255, 255, 0, 0, 255, 128, 0, 0]
    let lifted = try #require(SubjectLift.masked(photo, alpha: alpha, width: 4, height: 2))
    #expect(lifted.width == 4 && lifted.height == 2)
    #expect(try pixelBytes(lifted, 0, 0) == [255, 0, 0, 255])
    #expect(try pixelBytes(lifted, 2, 0) == [0, 0, 0, 0])
    #expect(try pixelBytes(lifted, 1, 1) == [128, 0, 0, 128])
}

@Test func aSmallerMaskIsStretchedOverThePhoto() throws {
    let photo = try filled(width: 4, height: 4, red: 0, green: 0, blue: 1)
    let lifted = try #require(SubjectLift.masked(photo, alpha: [255, 0, 0, 255], width: 2, height: 2))
    #expect(try pixelBytes(lifted, 0, 0)[3] == 255)
    #expect(try pixelBytes(lifted, 1, 1)[3] == 255)
    #expect(try pixelBytes(lifted, 3, 0)[3] == 0)
    #expect(try pixelBytes(lifted, 0, 3)[3] == 0)
    #expect(try pixelBytes(lifted, 3, 3)[3] == 255)
}

@Test func anEmptyOrMismatchedMaskLiftsNothing() throws {
    let photo = try filled(width: 4, height: 4, red: 0, green: 1, blue: 0)
    #expect(SubjectLift.masked(photo, alpha: [UInt8](repeating: 0, count: 16), width: 4, height: 4) == nil)
    #expect(SubjectLift.masked(photo, alpha: [255, 255, 255], width: 2, height: 2) == nil)
    #expect(SubjectLift.masked(photo, alpha: [], width: 0, height: 0) == nil)
}

@Test func visionsFloatMaskBecomesCoverage() throws {
    let mask = try floatMask(width: 2, height: 2, values: [0, 0.5, 1, 2])
    let alpha = try #require(SubjectLift.alpha(of: mask))
    #expect(alpha.width == 2 && alpha.height == 2)
    #expect(alpha.values == [0, 128, 255, 255])
    let other = try floatMask(width: 2, height: 2, values: [], format: kCVPixelFormatType_32BGRA)
    #expect(SubjectLift.alpha(of: other)?.width == nil)
}

private func visionCanLiftSubjects() async -> Bool {
    guard let probe = try? filled(width: 64, height: 64, red: 0.5, green: 0.5, blue: 0.5) else {
        return false
    }
    do {
        _ = try await SubjectLift.lift(probe)
        return true
    } catch {
        return false
    }
}

@Test(.enabled("needs Vision's subject lifting") { await visionCanLiftSubjects() })
func aPlainPictureHasNoSubjectWhereTheMacCanRunVision() async throws {
    let plain = try filled(width: 320, height: 240, red: 0.5, green: 0.5, blue: 0.5)
    guard let lifted = try await SubjectLift.lift(plain) else {
        return
    }
    let bounds = try #require(Bitmap(lifted)?.visibleBounds)
    #expect(bounds.width < 320 || bounds.height < 240, "a lift of a plain picture should not keep all of it")
}

@Test(.enabled("needs Vision's subject lifting") { await visionCanLiftSubjects() })
func aCutOutKeepsTheMiddleAndClearsTheCornersWhereTheMacCanRunVision() async throws {
    let ctx = try #require(CGContext.bitmap(width: 400, height: 300, format: .sRGB))
    ctx.setFillColor(CGColor(srgbRed: 0.95, green: 0.95, blue: 0.95, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
    ctx.setFillColor(CGColor(srgbRed: 0.85, green: 0.1, blue: 0.1, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: 130, y: 80, width: 140, height: 140))
    let photo = try #require(ctx.makeImage())
    let lifted = try #require(try await SubjectLift.lift(photo))
    #expect(lifted.width == 400 && lifted.height == 300)
    #expect(try pixelBytes(lifted, 2, 2)[3] == 0)
    #expect(try pixelBytes(lifted, 397, 297)[3] == 0)
    #expect(try pixelBytes(lifted, 200, 150)[3] > 200)
}
