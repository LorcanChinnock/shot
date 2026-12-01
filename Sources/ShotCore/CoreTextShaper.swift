import CoreGraphics
import CoreText
import Foundation

public enum CoreTextShaper {
    public static func metrics(of font: TextFont) -> TextMetrics {
        let font = ctFont(font)
        return TextMetrics(ascent: CTFontGetAscent(font), descent: CTFontGetDescent(font), leading: CTFontGetLeading(font))
    }

    public static func line(_ string: String, font: TextFont, color: RGBA) -> CoreTextLine {
        CoreTextLine(CTLineCreateWithAttributedString(attributed(string, font: font, color: color)))
    }

    public static func line(_ string: String, fonts: [(length: Int, font: TextFont)], color: RGBA) -> CoreTextLine {
        CoreTextLine(CTLineCreateWithAttributedString(attributed(string, fonts: fonts, color: color)))
    }

    public static func paragraph(_ string: String, font: TextFont, color: RGBA) -> CoreTextParagraph {
        CoreTextParagraph(attributed(string, font: font, color: color))
    }

    public static func paragraph(_ string: String, fonts: [(length: Int, font: TextFont)], color: RGBA) -> CoreTextParagraph {
        CoreTextParagraph(attributed(string, fonts: fonts, color: color))
    }

    private static func ctFont(_ font: TextFont) -> CTFont {
        let regular = CTFontCreateUIFontForLanguage(.system, font.size, nil) ?? CTFontCreateWithName("Helvetica" as CFString, font.size, nil)
        guard font.bold else {
            return regular
        }
        return CTFontCreateCopyWithSymbolicTraits(regular, font.size, nil, .traitBold, .traitBold) ?? regular
    }

    private static func attributed(_ string: String, font: TextFont, color: RGBA) -> CFAttributedString {
        let attributes = [kCTFontAttributeName: ctFont(font), kCTForegroundColorAttributeName: color.cgColor] as CFDictionary
        return CFAttributedStringCreate(nil, string as CFString, attributes)
    }

    private static func attributed(_ string: String, fonts: [(length: Int, font: TextFont)], color: RGBA) -> CFAttributedString {
        guard fonts.count > 1, let text = CFAttributedStringCreateMutable(nil, 0) else {
            return attributed(string, font: fonts.first?.font ?? TextFont(size: 12), color: color)
        }
        CFAttributedStringReplaceString(text, CFRange(location: 0, length: 0), string as CFString)
        let length = CFAttributedStringGetLength(text)
        CFAttributedStringSetAttribute(text, CFRange(location: 0, length: length), kCTForegroundColorAttributeName, color.cgColor)
        var start = 0
        for (count, font) in fonts where start < length {
            let range = CFRange(location: start, length: min(count, length - start))
            CFAttributedStringSetAttribute(text, range, kCTFontAttributeName, ctFont(font))
            start += count
        }
        return text
    }
}

public struct CoreTextLine {
    public let line: CTLine
    public let width: CGFloat
    public let ascent: CGFloat
    public let descent: CGFloat

    init(_ line: CTLine) {
        self.line = line
        var ascent: CGFloat = 0, descent: CGFloat = 0
        width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        self.ascent = ascent
        self.descent = descent
    }

    public var trailingWhitespaceWidth: CGFloat { CTLineGetTrailingWhitespaceWidth(line) }
}

public final class CoreTextParagraph {
    private let text: CFAttributedString
    private lazy var typesetter = CTTypesetterCreateWithAttributedString(text)

    init(_ text: CFAttributedString) {
        self.text = text
    }

    var length: Int { CFAttributedStringGetLength(text) }

    func lineBreak(from start: Int, width: CGFloat) -> Int {
        CTTypesetterSuggestLineBreak(typesetter, start, width)
    }

    func clusterBreak(from start: Int, width: CGFloat) -> Int {
        CTTypesetterSuggestClusterBreak(typesetter, start, width)
    }

    func line(from start: Int, count: Int) -> CoreTextLine {
        CoreTextLine(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count)))
    }
}
