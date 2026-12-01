import AppKit

let ink = NSColor(srgbRed: 0.07, green: 0.07, blue: 0.10, alpha: 1)
let yellow = NSColor(srgbRed: 1, green: 0.83, blue: 0.23, alpha: 1)
let yellowLight = NSColor(srgbRed: 1, green: 0.89, blue: 0.40, alpha: 1)
let pink = NSColor(srgbRed: 1, green: 0.48, blue: 0.71, alpha: 1)

func render(size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let canvasSide: CGFloat = 1024
    let iconGridMargin: CGFloat = 100
    let bodySide = canvasSide - iconGridMargin * 2
    let bodyCornerRadius: CGFloat = 185
    let bracketStrokeWidth: CGFloat = 56
    let dotDiameter: CGFloat = 190
    let s = CGFloat(size) / canvasSide
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: s, y: s)

    let body = CGRect(x: iconGridMargin, y: iconGridMargin, width: bodySide, height: bodySide)
    let tile = NSBezierPath(roundedRect: body, xRadius: bodyCornerRadius, yRadius: bodyCornerRadius)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.3).cgColor)
    yellow.setFill()
    tile.fill()
    ctx.restoreGState()
    NSGradient(starting: yellowLight, ending: yellow)!.draw(in: tile, angle: -90)

    let bracketInset: CGFloat = 195, bracketArm: CGFloat = 150
    let frame = body.insetBy(dx: bracketInset, dy: bracketInset)
    let brackets = NSBezierPath()
    for (corner, dx, dy) in [(CGPoint(x: frame.minX, y: frame.maxY), 1.0, -1.0), (CGPoint(x: frame.maxX, y: frame.maxY), -1.0, -1.0), (CGPoint(x: frame.minX, y: frame.minY), 1.0, 1.0), (CGPoint(x: frame.maxX, y: frame.minY), -1.0, 1.0)] {
        brackets.move(to: CGPoint(x: corner.x, y: corner.y + dy * bracketArm))
        brackets.line(to: corner)
        brackets.line(to: CGPoint(x: corner.x + dx * bracketArm, y: corner.y))
    }
    ink.setStroke()
    brackets.lineWidth = bracketStrokeWidth
    brackets.lineCapStyle = .round
    brackets.lineJoinStyle = .round
    brackets.stroke()

    let circle = NSBezierPath(ovalIn: CGRect(x: body.midX - dotDiameter / 2, y: body.midY - dotDiameter / 2, width: dotDiameter, height: dotDiameter))
    pink.setFill()
    circle.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
let assets = root.appendingPathComponent("Resources/Assets.xcassets")
let iconset = assets.appendingPathComponent("AppIcon.appiconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
var images: [[String: String]] = []
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let file = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try render(size: base * scale).write(to: iconset.appendingPathComponent(file))
        images.append(["filename": file, "idiom": "mac", "scale": "\(scale)x", "size": "\(base)x\(base)"])
    }
}
let info = ["author": "xcode", "version": 1] as [String: Any]
let encode = { (object: Any) in
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
}
try encode(["images": images, "info": info]).write(to: iconset.appendingPathComponent("Contents.json"))
try encode(["info": info]).write(to: assets.appendingPathComponent("Contents.json"))
try render(size: 512).write(to: root.appendingPathComponent("docs/icon.png"))
print("Wrote Resources/Assets.xcassets/AppIcon.appiconset and docs/icon.png")
