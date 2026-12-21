import AppKit
import CoreText

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: swift make-background.swift <Bricolage Grotesque .woff2> <output folder>\n".utf8))
    exit(64)
}
let fontURL = URL(fileURLWithPath: arguments[1])
let output = URL(fileURLWithPath: arguments[2])

let windowSize = CGSize(width: 640, height: 400)
let iconCentreY: CGFloat = 214
let appIconCentreX: CGFloat = 170
let applicationsCentreX: CGFloat = 470

let yellow = CGColor(srgbRed: 1, green: 0xD4 / 255, blue: 0x3B / 255, alpha: 1)
let ink = CGColor(srgbRed: 0x16 / 255, green: 0x16 / 255, blue: 0x1A / 255, alpha: 1)
let dot = CGColor(srgbRed: 20 / 255, green: 20 / 255, blue: 20 / 255, alpha: 0.16)
let markupRed = CGColor(srgbRed: 0xD9 / 255, green: 0x2D / 255, blue: 0x23 / 255, alpha: 1)

func headlineFont(size: CGFloat) -> CTFont {
    guard let data = try? Data(contentsOf: fontURL) as CFData,
          let descriptors = CTFontManagerCreateFontDescriptorsFromData(data) as? [CTFontDescriptor],
          let descriptor = descriptors.first else {
        FileHandle.standardError.write(Data("error: couldn't read \(fontURL.path)\n".utf8))
        exit(1)
    }
    let weightAxis = 0x7767_6874
    let heavy = CTFontDescriptorCreateCopyWithAttributes(descriptor, [kCTFontVariationAttribute: [weightAxis: 800]] as CFDictionary)
    return CTFontCreateWithFontDescriptor(heavy, size, nil)
}

func draw(_ text: String, font: CTFont, colour: CGColor, centreX: CGFloat, baselineFromTop: CGFloat, in context: CGContext) {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
        .font: font,
        .foregroundColor: colour,
    ]))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    context.textPosition = CGPoint(x: centreX - width / 2, y: windowSize.height - baselineFromTop)
    CTLineDraw(line, context)
}

func drawArrow(in context: CGContext) {
    let start = CGPoint(x: appIconCentreX + 82, y: windowSize.height - iconCentreY + 6)
    let end = CGPoint(x: applicationsCentreX - 84, y: windowSize.height - iconCentreY + 6)
    let lift: CGFloat = 26
    let path = CGMutablePath()
    path.move(to: start)
    path.addQuadCurve(to: end, control: CGPoint(x: (start.x + end.x) / 2, y: start.y + lift))
    context.setStrokeColor(markupRed)
    context.setLineWidth(7)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.addPath(path)
    context.strokePath()

    let incoming = atan2(end.y - (start.y + lift), end.x - (start.x + end.x) / 2)
    let headLength: CGFloat = 20
    let spread: CGFloat = .pi / 5
    let head = CGMutablePath()
    head.move(to: CGPoint(x: end.x - headLength * cos(incoming - spread), y: end.y - headLength * sin(incoming - spread)))
    head.addLine(to: end)
    head.addLine(to: CGPoint(x: end.x - headLength * cos(incoming + spread), y: end.y - headLength * sin(incoming + spread)))
    context.addPath(head)
    context.strokePath()
}

func render(scale: CGFloat) -> NSBitmapImageRep {
    let pixels = CGSize(width: windowSize.width * scale, height: windowSize.height * scale)
    let context = CGContext(data: nil, width: Int(pixels.width), height: Int(pixels.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(yellow)
    context.fill(CGRect(origin: .zero, size: windowSize))

    let spacing: CGFloat = 26
    context.setFillColor(dot)
    for column in stride(from: spacing / 2, to: windowSize.width, by: spacing) {
        for row in stride(from: spacing / 2, to: windowSize.height, by: spacing) {
            context.fillEllipse(in: CGRect(x: column - 1.6, y: row - 1.6, width: 3.2, height: 3.2))
        }
    }

    draw("Drag Shot to Applications.", font: headlineFont(size: 34), colour: ink, centreX: windowSize.width / 2, baselineFromTop: 72, in: context)
    drawArrow(in: context)
    draw("Then open Shot from Applications.", font: CTFontCreateUIFontForLanguage(.system, 14, nil)!, colour: ink,
         centreX: windowSize.width / 2, baselineFromTop: 322, in: context)

    let representation = NSBitmapImageRep(cgImage: context.makeImage()!)
    representation.size = windowSize
    return representation
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for (scale, name) in [(CGFloat(1), "background.png"), (2, "background@2x.png")] {
    try render(scale: scale).representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
}
print("Wrote background.png and background@2x.png to \(output.path)")
