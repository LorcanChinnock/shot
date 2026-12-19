import CoreGraphics
import CoreText
import Foundation
import Synchronization
import Testing
@testable import ShotCore

func textImage(width: Int, height: Int, _ lines: [(text: String, x: CGFloat, top: CGFloat)], size: CGFloat = 28) throws -> CGImage {
    let context = try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
    for line in lines {
        let string = NSAttributedString(string: line.text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0, green: 0, blue: 0, alpha: 1),
        ])
        context.textPosition = CGPoint(x: line.x, y: CGFloat(height) - line.top - CTFontGetAscent(font))
        CTLineDraw(CTLineCreateWithAttributedString(string), context)
    }
    return try #require(context.makeImage())
}

@Test func textIsReadInReadingOrderWithBoxesFromTheTopLeft() async throws {
    let picture = try textImage(width: 800, height: 300, [
        ("Invoice settings", 40, 30),
        ("Billing email", 40, 150),
    ])
    let text = try await TextRecognizer.recognize(picture)
    #expect(text.width == 800 && text.height == 300)
    #expect(text.lines.map(\.text) == ["Invoice settings", "Billing email"])
    let first = try #require(text.lines.first)
    #expect(first.box.minY >= 20 && first.box.maxY <= 75)
    #expect(first.box.minX >= 30 && first.box.minX <= 50)
    #expect(first.confidence >= fastModelsFixedConfidence)
    #expect(first.words.map(\.text) == ["Invoice", "settings"])
    let invoice = try #require(first.words.first?.box), settings = try #require(first.words.last?.box)
    #expect(invoice.maxX <= settings.minX + 2)
    #expect(first.box.contains(invoice) && first.box.contains(settings))
    #expect(invoice == invoice.integral)
}

private let fastModelsFixedConfidence = 0.5

private func theAccurateModelRuns() async -> Bool {
    guard let probe = try? textImage(width: 200, height: 80, [("Shot", 20, 20)]) else {
        return false
    }
    return (try? await TextRecognizer.recognize(probe, level: .accurate)) != nil
}

@Test(.enabled("needs Vision's accurate text model") { await theAccurateModelRuns() })
func theAccurateModelIsSureOfCleanTextWhereTheMacCanRunIt() async throws {
    let picture = try textImage(width: 800, height: 200, [("Invoice settings", 40, 60)])
    let text = try await TextRecognizer.recognize(picture, level: .accurate)
    let line = try #require(text.lines.first)
    #expect(line.text == "Invoice settings")
    #expect(line.confidence == 1)
}

@Test func theFastModelThatAccurateFallsBackToReadsTheTextAndItsBoxes() async throws {
    let picture = try textImage(width: 600, height: 200, [("Save changes", 40, 60)])
    let text = try await TextRecognizer.recognize(picture, level: .fast)
    #expect(text.lines.map(\.text) == ["Save changes"])
    let line = try #require(text.lines.first)
    #expect(line.words.map(\.text) == ["Save", "changes"])
    #expect(line.box.minY >= 50 && line.box.maxY <= 105)
}

@Test func anImageWithNoTextHasNoLines() async throws {
    let text = try await TextRecognizer.recognize(try textImage(width: 200, height: 100, []))
    #expect(text.lines.isEmpty)
    #expect(text.string.isEmpty)
}

@Test func aFileThatIsntAnImageReadsAsNil() async throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appendingPathComponent("notes.txt")
    try Data("not an image".utf8).write(to: file)
    #expect(try await TextRecognizer.recognize(fileAt: file) == nil)
}

@Test func theIndexReadsEachScreenshotOnceAndFollowsARename() async throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = TextIndexStore(url: folder.appendingPathComponent("index/text-index.json"))
    let captures = folder.appendingPathComponent("captures", isDirectory: true)
    try FileManager.default.createDirectory(at: captures, withIntermediateDirectories: true)
    let shot = captures.appendingPathComponent("Shot 1.png")
    try #require(ImageCodec.data(from: textImage(width: 800, height: 200, [("Quarterly invoice", 40, 60)]), scale: 1)).write(to: shot)
    try Data("not an image".utf8).write(to: captures.appendingPathComponent("Broken.png"))
    try Data().write(to: captures.appendingPathComponent("Clip.mov"))

    let saves = Mutex(0)
    #expect(try await store.update(folder: captures) { saves.withLock { $0 += 1 } } == 2)
    #expect(saves.withLock { $0 } >= 1)
    let item = try #require(Gallery.items(in: captures).first { $0.name == "Shot 1.png" })
    #expect(store.load().text(of: item.textFile) == "Quarterly invoice")
    #expect(store.load().entries.count == 2)
    #expect(try await store.update(folder: captures) == 0)

    let renamed = captures.appendingPathComponent("Report.png")
    try FileManager.default.moveItem(at: shot, to: renamed)
    #expect(try await store.update(folder: captures) == 0)
    let moved = try #require(Gallery.items(in: captures).first { $0.name == "Report.png" })
    #expect(store.load().text(of: moved.textFile) == "Quarterly invoice")
    #expect(store.load().entries[shot.path] == nil)
}
