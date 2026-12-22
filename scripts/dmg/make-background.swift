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
let iconCentreY: CGFloat = 186
let appIconCentreX: CGFloat = 170
let applicationsCentreX: CGFloat = 470
let tileSize = CGSize(width: 152, height: 160)
let tileTop: CGFloat = 116
let tileCornerRadius: CGFloat = 22
let inkWidth: CGFloat = 3
let cardDrop: CGFloat = 5

let yellow = CGColor(srgbRed: 1, green: 0xD4 / 255, blue: 0x3B / 255, alpha: 1)
let ink = CGColor(srgbRed: 0x14 / 255, green: 0x14 / 255, blue: 0x14 / 255, alpha: 1)
let dot = CGColor(srgbRed: 0x14 / 255, green: 0x14 / 255, blue: 0x14 / 255, alpha: 0.16)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
let dropFill = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.55)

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

func fromTop(_ y: CGFloat) -> CGFloat { windowSize.height - y }

func tileRect(centreX: CGFloat) -> CGRect {
    CGRect(x: centreX - tileSize.width / 2, y: fromTop(tileTop + tileSize.height), width: tileSize.width, height: tileSize.height)
}

func roundedPath(_ rect: CGRect, radius: CGFloat = tileCornerRadius) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func drawHeadline(_ text: String, size: CGFloat, baselineFromTop: CGFloat, in context: CGContext) {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
        .font: headlineFont(size: size),
        .foregroundColor: ink,
        .kern: -0.02 * size,
    ]))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    context.textPosition = CGPoint(x: (windowSize.width - width) / 2, y: fromTop(baselineFromTop))
    CTLineDraw(line, context)
}

func drawShotCard(in context: CGContext) {
    let card = tileRect(centreX: appIconCentreX)
    context.setFillColor(ink)
    context.addPath(roundedPath(card.offsetBy(dx: 0, dy: -cardDrop)))
    context.fillPath()
    context.addPath(roundedPath(card))
    context.fillPath()
    context.setFillColor(white)
    context.addPath(roundedPath(card.insetBy(dx: inkWidth, dy: inkWidth), radius: tileCornerRadius - inkWidth))
    context.fillPath()
}

func drawDropBox(in context: CGContext) {
    let box = tileRect(centreX: applicationsCentreX)
    context.setFillColor(dropFill)
    context.addPath(roundedPath(box))
    context.fillPath()
    context.setStrokeColor(ink)
    context.setLineWidth(inkWidth)
    context.setLineCap(.butt)
    context.setLineDash(phase: 0, lengths: [9, 6])
    context.addPath(roundedPath(box.insetBy(dx: inkWidth / 2, dy: inkWidth / 2), radius: tileCornerRadius - inkWidth / 2))
    context.strokePath()
    context.setLineDash(phase: 0, lengths: [])
}

func drawArrow(in context: CGContext) {
    let y = fromTop(iconCentreY)
    let start = CGPoint(x: appIconCentreX + 98, y: y)
    let tip = CGPoint(x: applicationsCentreX - 98, y: y)
    let head: CGFloat = 21
    let path = CGMutablePath()
    path.move(to: start)
    path.addLine(to: tip)
    path.move(to: CGPoint(x: tip.x - head, y: y + head))
    path.addLine(to: tip)
    path.addLine(to: CGPoint(x: tip.x - head, y: y - head))
    context.setStrokeColor(ink)
    context.setLineWidth(8)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.addPath(path)
    context.strokePath()
}

func render(scale: CGFloat) -> NSBitmapImageRep {
    let pixels = CGSize(width: windowSize.width * scale, height: windowSize.height * scale)
    let context = CGContext(data: nil, width: Int(pixels.width), height: Int(pixels.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(yellow)
    context.fill(CGRect(origin: .zero, size: windowSize))

    let spacing: CGFloat = 22
    context.setFillColor(dot)
    for column in stride(from: spacing / 2, to: windowSize.width, by: spacing) {
        for row in stride(from: spacing / 2, to: windowSize.height, by: spacing) {
            context.fillEllipse(in: CGRect(x: column - 1.5, y: row - 1.5, width: 3, height: 3))
        }
    }

    drawHeadline("Drag Shot into Applications", size: 32, baselineFromTop: 68, in: context)
    drawShotCard(in: context)
    drawDropBox(in: context)
    drawArrow(in: context)

    let representation = NSBitmapImageRep(cgImage: context.makeImage()!)
    representation.size = windowSize
    return representation
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for (scale, name) in [(CGFloat(1), "background.png"), (2, "background@2x.png")] {
    try render(scale: scale).representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
}
print("Wrote background.png and background@2x.png to \(output.path)")
