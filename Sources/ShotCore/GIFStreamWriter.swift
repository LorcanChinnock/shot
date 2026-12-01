import CoreGraphics
import Foundation

package final class GIFStreamWriter {
    private let output: (Data) throws -> Void
    private var encoder: GIFEncoder?
    private var pixels: [UInt32] = []
    var bytesWritten: Int { encoder?.bytesWritten ?? 0 }

    package init(output: @escaping (Data) throws -> Void) {
        self.output = output
    }

    func add(_ image: CGImage, delay: Double) throws {
        let encoder = encoder ?? GIFEncoder(width: image.width, height: image.height, output: output)
        if self.encoder == nil {
            self.encoder = encoder
            pixels = Array(repeating: 0, count: encoder.width * encoder.height)
        }
        try draw(image, width: encoder.width, height: encoder.height)
        try encoder.add(&pixels, delay: delay)
    }

    func finish() throws {
        guard let encoder else {
            throw GIFExporter.ExportError.finalizeFailed
        }
        try encoder.finish()
    }

    private func draw(_ image: CGImage, width: Int, height: Int) throws {
        guard let canvas = CGContext.bitmap(width: width, height: height, format: .sRGB) else {
            throw GIFExporter.ExportError.cannotCreateDestination
        }
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let bitmap = canvas.makeBitmap() else {
            throw GIFExporter.ExportError.cannotCreateDestination
        }
        pixels.withUnsafeMutableBytes { pixels in
            _ = bitmap.pixels.copyBytes(to: pixels)
        }
    }
}
