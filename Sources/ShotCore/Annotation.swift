import CoreGraphics
import Foundation

public struct Annotation: Identifiable, Equatable, Sendable, Codable {
    public private(set) var id: UUID
    public var kind: Kind
    public var color: RGBA
    public var fill: RGBA?
    public var lineWidth: CGFloat
    public var bend: CGVector?
    public var alignment: TextAlign {
        get { textAlign ?? .left }
        set { textAlign = newValue == .left ? nil : newValue }
    }
    private var textAlign: TextAlign?
    public var verticalAlignment: VerticalTextAlign {
        get { textVerticalAlign ?? .top }
        set { textVerticalAlign = newValue == .top ? nil : newValue }
    }
    private var textVerticalAlign: VerticalTextAlign?
    public var isHidden: Bool {
        get { hidden ?? false }
        set { hidden = newValue ? true : nil }
    }
    private var hidden: Bool?
    public var isLocked: Bool {
        get { locked ?? false }
        set { locked = newValue ? true : nil }
    }
    private var locked: Bool?
    public var name: String? {
        get { customName }
        set {
            let trimmed = newValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            customName = trimmed.isEmpty ? nil : String(trimmed.prefix(Self.maxNameLength))
        }
    }
    private var customName: String?
    public static let maxNameLength = 64
    public var cornerRadius: CGFloat? {
        get { kind.isImage ? imageRadius : boxRadius }
        set {
            if kind.isImage { imageRadius = isSticker ? nil : newValue } else { boxRadius = newValue }
        }
    }
    private var imageRadius: CGFloat?
    private var boxRadius: CGFloat?
    public var imageCrop: ImageCrop? {
        get { crop }
        set { crop = kind.isImage && !isSticker && newValue?.isEmpty == false ? newValue : nil }
    }
    private var crop: ImageCrop?
    public var sticker: Sticker? {
        get { kind.isImage ? stickerSource : nil }
        set {
            stickerSource = kind.isImage ? newValue : nil
            if stickerSource != nil {
                crop = nil
                imageRadius = nil
            }
        }
    }
    private var stickerSource: Sticker?
    public var isSticker: Bool { sticker != nil }
    public var turn: CGFloat {
        get { kind.isImage ? angle ?? 0 : 0 }
        set {
            let wrapped = remainder(newValue, 2 * .pi)
            angle = kind.isImage && abs(wrapped) > Self.straightTurn ? wrapped : nil
        }
    }
    private var angle: CGFloat?
    static let straightTurn: CGFloat = 1e-4
    public var withStoredPicture: Annotation {
        var stored = self
        stored.stickerSource = nil
        return stored
    }
    public var isCroppableImage: Bool { kind.isImage && !isSticker }
    public var textWidth: CGFloat? {
        get { wrapWidth }
        set { wrapWidth = kind.isText ? newValue : nil }
    }
    private var wrapWidth: CGFloat?
    public var textBoxHeight: CGFloat? {
        get { boxHeight }
        set { boxHeight = kind.isText ? newValue : nil }
    }
    private var boxHeight: CGFloat?
    public var noteTextColor: RGBA? {
        get { noteInk }
        set { noteInk = kind.isNote ? newValue : nil }
    }
    private var noteInk: RGBA?
    public var pointerTip: CGPoint? {
        get { calloutTip }
        set { calloutTip = kind.isNote ? newValue : nil }
    }
    private var calloutTip: CGPoint?
    public var isCallout: Bool { calloutTip != nil }
    public var calloutOutline: RGBA? {
        get { outlineInk }
        set { outlineInk = kind.isNote ? newValue.flatMap { $0.a > 0 ? $0 : nil } : nil }
    }
    private var outlineInk: RGBA?
    private var sizeRuns: [ScaledRun]?

    private struct ScaledRun: Equatable, Sendable, Codable {
        var length: Int
        var scale: CGFloat
    }
    public var lineDash: LineDash {
        get { dash ?? .solid }
        set { dash = takesLineDash && newValue != .solid ? newValue : nil }
    }
    private var dash: LineDash?

    private enum CodingKeys: String, CodingKey {
        case id, kind, color, fill, lineWidth, bend, textAlign, textVerticalAlign, hidden, locked, objectStyle, boxRadius, crop, wrapWidth, boxHeight, sizeRuns, dash
        case noteInk = "noteTextColor"
        case calloutTip = "pointerTip"
        case outlineInk = "calloutOutline"
        case stickerSource = "sticker"
        case imageRadius = "cornerRadius"
        case customName = "name"
        case angle = "turn"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        kind = try container.decode(Kind.self, forKey: .kind)
        color = try container.decode(RGBA.self, forKey: .color)
        fill = try container.decodeIfPresent(RGBA.self, forKey: .fill)
        lineWidth = try container.decode(CGFloat.self, forKey: .lineWidth)
        bend = try container.decodeIfPresent(CGVector.self, forKey: .bend)
        textAlign = try container.decodeIfPresent(TextAlign.self, forKey: .textAlign)
        textVerticalAlign = try container.decodeIfPresent(VerticalTextAlign.self, forKey: .textVerticalAlign)
        hidden = try container.decodeIfPresent(Bool.self, forKey: .hidden)
        locked = try container.decodeIfPresent(Bool.self, forKey: .locked)
        objectStyle = try container.decodeIfPresent(ObjectStyle.self, forKey: .objectStyle)
        boxRadius = try container.decodeIfPresent(CGFloat.self, forKey: .boxRadius)
        imageRadius = try container.decodeIfPresent(CGFloat.self, forKey: .imageRadius)
        name = try container.decodeIfPresent(String.self, forKey: .customName)
        crop = kind.isImage ? try container.decodeIfPresent(ImageCrop.self, forKey: .crop) : nil
        wrapWidth = kind.isText ? try container.decodeIfPresent(CGFloat.self, forKey: .wrapWidth) : nil
        boxHeight = kind.isText ? try container.decodeIfPresent(CGFloat.self, forKey: .boxHeight) : nil
        noteInk = kind.isNote ? try container.decodeIfPresent(RGBA.self, forKey: .noteInk) : nil
        calloutTip = kind.isNote ? (try? container.decodeIfPresent(CGPoint.self, forKey: .calloutTip)) ?? nil : nil
        outlineInk = kind.isNote ? (try? container.decodeIfPresent(RGBA.self, forKey: .outlineInk)) ?? nil : nil
        stickerSource = kind.isImage ? (try? container.decodeIfPresent(Sticker.self, forKey: .stickerSource)) ?? nil : nil
        angle = kind.isImage ? (try? container.decodeIfPresent(CGFloat.self, forKey: .angle)) ?? nil : nil
        if stickerSource != nil {
            crop = nil
            imageRadius = nil
        }
        sizeRuns = try container.decodeIfPresent([ScaledRun].self, forKey: .sizeRuns)
        if let runs = sizeRuns, runs.count < 2 || runs.contains(where: { $0.length <= 0 || !($0.scale > 0) })
            || runs.reduce(0, { $0 + $1.length }) != text?.utf16.count {
            sizeRuns = nil
        }
        dash = takesLineDash ? (try? container.decodeIfPresent(LineDash.self, forKey: .dash)) ?? nil : nil
        if !kind.isImage {
            if boxRadius == nil, let legacy = try? container.decode(LegacyRoundedBox.self, forKey: .kind) {
                boxRadius = imageRadius ?? min(legacy.rect.width, legacy.rect.height) / 5
            }
            imageRadius = nil
        }
    }

    private struct LegacyRoundedBox: Decodable {
        let rect: CGRect

        private enum Case: String, CodingKey {
            case shape, spotlight
        }
        private enum Fields: String, CodingKey {
            case first = "_0", rect, style
        }
        private struct Style: Decodable {
            let shape: String
        }
        private struct NotRounded: Error {}

        init(from decoder: Decoder) throws {
            let outer = try decoder.container(keyedBy: Case.self)
            if outer.contains(.shape) {
                let fields = try outer.nestedContainer(keyedBy: Fields.self, forKey: .shape)
                guard try fields.decode(String.self, forKey: .first) == "rounded" else { throw NotRounded() }
                rect = try fields.decode(CGRect.self, forKey: .rect)
            } else {
                let fields = try outer.nestedContainer(keyedBy: Fields.self, forKey: .spotlight)
                guard try fields.decode(Style.self, forKey: .style).shape == "rounded" else { throw NotRounded() }
                rect = try fields.decode(CGRect.self, forKey: .first)
            }
        }
    }
    public var style: ObjectStyle {
        get { objectStyle ?? ObjectStyle() }
        set { objectStyle = newValue.isEmpty ? nil : newValue }
    }
    private var objectStyle: ObjectStyle?

    public enum Kind: Equatable, Sendable, Codable {
        case arrow(from: CGPoint, to: CGPoint)
        case line(from: CGPoint, to: CGPoint)
        case shape(BoxShape, rect: CGRect)
        case highlight(CGRect)
        case pixelate(CGRect, amount: CGFloat? = nil)
        case blur(CGRect, amount: CGFloat? = nil)
        case spotlight(CGRect, style: SpotlightStyle)
        case text(String, origin: CGPoint, fontSize: CGFloat)
        case counter(Int, center: CGPoint)
        case note(String, rect: CGRect)
        case freehand([CGPoint])
        case marker([CGPoint])
        case image(AnnotationImage, rect: CGRect)

        public static func redaction(_ redaction: Redaction, rect: CGRect, amount: CGFloat?) -> Kind {
            redaction == .blur ? .blur(rect, amount: amount) : .pixelate(rect, amount: amount)
        }

        fileprivate var isImage: Bool {
            if case .image = self { true } else { false }
        }

        fileprivate var isText: Bool {
            if case .text = self { true } else { false }
        }

        fileprivate var isNote: Bool {
            if case .note = self { true } else { false }
        }
    }

    public init(id: UUID = UUID(), kind: Kind, color: RGBA, fill: RGBA? = nil, lineWidth: CGFloat) {
        self.id = id
        self.kind = kind
        self.color = color
        self.fill = fill
        self.lineWidth = lineWidth
    }

    public func withNewID() -> Annotation {
        var copy = self
        copy.id = UUID()
        return copy
    }

    public static let defaultCornerRadius: CGFloat = 12

    public var cornerBox: (shape: BoxShape, rect: CGRect, radius: CGFloat)? {
        let shape: BoxShape, rect: CGRect
        switch kind {
        case let .shape(boxShape, box): (shape, rect) = (boxShape, box)
        case let .spotlight(box, style): (shape, rect) = (style.shape, box)
        default: return nil
        }
        return shape.hasCorners ? (shape, rect, shape.clampedRadius(cornerRadius, in: rect)) : nil
    }

    public var roundsShape: Bool {
        if case .shape = kind { cornerBox != nil } else { false }
    }

    public var takesCornerRadius: Bool {
        (styleKind?.takesCorners == true && !isSticker) || roundsShape
    }

    public var takesLineDash: Bool {
        switch kind {
        case .arrow, .line: true
        case .shape, .highlight, .pixelate, .blur, .spotlight, .text, .counter, .note, .freehand, .marker, .image: false
        }
    }

    public var takesGlow: Bool {
        switch kind {
        case .arrow, .line, .shape, .freehand, .counter: true
        case .highlight, .pixelate, .blur, .spotlight, .text, .note, .marker, .image: false
        }
    }

    public var glows: Bool { style.shadow?.tint == .object }

    public mutating func setGlow(_ on: Bool, scale: CGFloat) {
        if on, !glows {
            style.shadow = ShadowPreset.glow.shadow(scale: scale)
        } else if !on, glows {
            style.shadow = nil
        }
    }

    public var supportsFill: Bool {
        switch kind {
        case .shape: true
        case .arrow, .line, .highlight, .pixelate, .blur, .spotlight, .text, .counter, .note, .freehand, .marker, .image: false
        }
    }

    public var isFilled: Bool { supportsFill && (fill?.a ?? 0) > 0 }

    public var mainColor: RGBA {
        guard isFilled, color.a == 0, let fill else {
            return color
        }
        return fill
    }

    public var sizesText: Bool {
        switch kind {
        case .text, .note, .counter: true
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .freehand, .marker, .image: false
        }
    }

    public var alignsText: Bool {
        switch kind {
        case .text, .note: true
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker, .image: false
        }
    }

    public var redaction: Redaction? {
        switch kind {
        case .blur: .blur
        case .pixelate: .pixelate
        case .arrow, .line, .shape, .highlight, .spotlight, .text, .counter, .note, .freehand, .marker, .image: nil
        }
    }

    public func redactionAmount(imageLength: CGFloat) -> CGFloat? {
        switch kind {
        case let .pixelate(rect, amount): amount ?? Redaction.clamped(max(8, rect.width / 20) / imageLength)
        case let .blur(rect, amount): amount ?? Redaction.clamped(max(12, min(rect.width, rect.height) / 4) / imageLength)
        default: nil
        }
    }

    public mutating func setRedaction(_ redaction: Redaction) {
        switch kind {
        case let .blur(rect, amount), let .pixelate(rect, amount): kind = .redaction(redaction, rect: rect, amount: amount)
        default: break
        }
    }

    public mutating func setRedactionAmount(_ amount: CGFloat) {
        let clamped = Redaction.clamped(amount)
        switch kind {
        case let .blur(rect, _): kind = .blur(rect, amount: clamped)
        case let .pixelate(rect, _): kind = .pixelate(rect, amount: clamped)
        default: break
        }
    }

    public var takesColorAndWidth: Bool {
        switch kind {
        case .arrow, .line, .shape, .text, .counter, .note, .freehand, .marker: true
        case .highlight, .pixelate, .blur, .spotlight, .image: false
        }
    }

    public static let textSizePerLineWidth: CGFloat = 6
    public static let noteTextSizePerLineWidth: CGFloat = 3
    public static let noteTextSizeBase: CGFloat = 8
    public static let counterRadiusPerLineWidth: CGFloat = 3
    public static let counterRadiusBase: CGFloat = 10
    public static let counterNumberSizePerRadius: CGFloat = 1.1

    public var counterRadius: CGFloat { lineWidth * Self.counterRadiusPerLineWidth + Self.counterRadiusBase }
    public var noteFontSize: CGFloat { lineWidth * Self.noteTextSizePerLineWidth + Self.noteTextSizeBase }
    public var markerWidth: CGFloat { lineWidth * 4.5 }

    public var noteLayout: NoteLayout? {
        guard case let .note(string, rect) = kind else {
            return nil
        }
        return NoteLayout(
            string: string, rect: rect, fontSize: noteFontSize, color: color, textColor: noteTextColor, verticalAlignment: verticalAlignment, runs: mixedRuns,
            bubble: isCallout
        )
    }

    public var textSize: CGFloat? {
        switch kind {
        case let .text(_, _, fontSize): fontSize
        case .note: noteFontSize
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker, .image: nil
        }
    }

    public var textRuns: TextRuns? {
        guard let string = text, let size = textSize else {
            return nil
        }
        let length = string.utf16.count
        guard let sizeRuns, sizeRuns.reduce(0, { $0 + $1.length }) == length else {
            return TextRuns(length: length, size: size)
        }
        return TextRuns(sizeRuns.map { TextRun(length: $0.length, size: size * $0.scale) })
    }

    var mixedRuns: TextRuns? {
        sizeRuns == nil ? nil : textRuns
    }

    public mutating func setTextRuns(_ runs: TextRuns) {
        guard let string = text, runs.length == string.utf16.count, let largest = runs.largest else {
            return
        }
        setTextSize(largest)
        sizeRuns = runs.isUniform ? nil : runs.runs.map { ScaledRun(length: $0.length, scale: $0.size / largest) }
    }

    private mutating func setTextSize(_ size: CGFloat) {
        switch kind {
        case let .text(string, origin, fontSize):
            kind = .text(string, origin: origin, fontSize: size)
            lineWidth = fontSize > 0 && lineWidth > 0 ? lineWidth * size / fontSize : size / Self.textSizePerLineWidth
        case .note:
            lineWidth = (size - Self.noteTextSizeBase) / Self.noteTextSizePerLineWidth
        default:
            break
        }
    }

    public var curve: (from: CGPoint, to: CGPoint, control: CGPoint)? {
        guard let bend else {
            return nil
        }
        switch kind {
        case let .arrow(from, to), let .line(from, to):
            return (from, to, CGPoint(x: (from.x + to.x) / 2 + 2 * bend.dx, y: (from.y + to.y) / 2 + 2 * bend.dy))
        default:
            return nil
        }
    }

    public var bounds: CGRect {
        if let curve {
            let path = CGMutablePath()
            path.move(to: curve.from)
            path.addQuadCurve(to: curve.to, control: curve.control)
            return path.boundingBoxOfPath
        }
        switch kind {
        case let .arrow(from, to), let .line(from, to):
            return CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(to.x - from.x), height: abs(to.y - from.y))
        case let .shape(_, rect), let .highlight(rect), let .pixelate(rect, _), let .blur(rect, _), let .spotlight(rect, _), let .image(_, rect):
            return rect
        case let .text(string, origin, fontSize):
            let text = TextLayout(string: string, fontSize: fontSize, color: color, width: textWidth, runs: mixedRuns).size
            return CGRect(origin: origin, size: TextLayout.boxSize(text: text, minHeight: textBoxHeight))
        case let .counter(_, center):
            return CGRect(x: center.x - counterRadius, y: center.y - counterRadius, width: counterRadius * 2, height: counterRadius * 2)
        case .note:
            return noteLayout?.frame ?? .null
        case let .freehand(points), let .marker(points):
            return Freehand.bounds(of: points)
        }
    }

    public var paintedBounds: CGRect {
        guard styleKind != nil else {
            return plainPaintedBounds().turnedBox(by: turn)
        }
        return style.paintedRect(around: plainPaintedBounds(), turn: turn)
    }

    public var selectionBounds: CGRect {
        bounds.insetBy(dx: -lineWidth, dy: -lineWidth).union(plainPaintedBounds())
    }

    static let textBoxPadding = (horizontal: 0.4, vertical: 0.2)

    public var textBox: CGRect? {
        guard case let .text(_, _, fontSize) = kind, fill != nil else {
            return nil
        }
        return bounds.insetBy(dx: -fontSize * Self.textBoxPadding.horizontal, dy: -fontSize * Self.textBoxPadding.vertical)
    }

    public var textBoxCornerRadius: CGFloat {
        guard case let .text(_, _, fontSize) = kind else {
            return 0
        }
        return cornerRadius ?? fontSize * 0.2
    }

    private func plainPaintedBounds() -> CGRect {
        let bounds = bounds
        switch kind {
        case .arrow:
            let head = max(12, lineWidth * 4) * 0.45
            let outset = max(head, lineWidth / 2)
            return bounds.insetBy(dx: -outset, dy: -outset)
        case .line, .shape:
            return bounds.insetBy(dx: -lineWidth / 2, dy: -lineWidth / 2)
        case .text:
            return textBox ?? bounds
        case .highlight, .pixelate, .blur, .spotlight, .counter, .image:
            return bounds
        case .note:
            guard let layout = noteLayout else {
                return bounds
            }
            let shape = isCallout ? calloutOutline(layout).boundingBoxOfPath.union(layout.frame) : layout.frame
            let shadow = shape.offsetBy(dx: 0, dy: layout.shadowOffset).insetBy(dx: -layout.shadowBlur, dy: -layout.shadowBlur)
            return shape.union(shadow)
        case let .freehand(points):
            return bounds.union(Freehand.path(through: points).boundingBoxOfPath).insetBy(dx: -lineWidth / 2, dy: -lineWidth / 2)
        case let .marker(points):
            return bounds.union(Freehand.path(through: points).boundingBoxOfPath).insetBy(dx: -markerWidth / 2, dy: -markerWidth / 2)
        }
    }

    public func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        let slop = tolerance + lineWidth / 2
        switch kind {
        case .arrow where curve != nil, .line where curve != nil:
            let points = Self.flattened(curve!)
            return zip(points, points.dropFirst()).contains { Self.distance(from: point, toSegment: $0, $1) <= slop }
        case let .arrow(from, to), let .line(from, to):
            return Self.distance(from: point, toSegment: from, to) <= slop
        case let .shape(shape, rect):
            let path = shape.path(in: rect, cornerRadius: cornerRadius)
            let outline = path.copy(strokingWithWidth: slop * 2, lineCap: .butt, lineJoin: .miter, miterLimit: 10)
            return outline.contains(point) || (fill != nil && path.contains(point))
        case .text:
            return (textBox ?? bounds).insetBy(dx: -tolerance, dy: -tolerance).contains(point)
        case .note:
            return bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point) || hitsPointer(point, tolerance: tolerance)
        case .highlight, .pixelate, .blur, .spotlight:
            return bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point)
        case .image:
            return bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(unturned(point))
        case let .counter(_, center):
            return hypot(point.x - center.x, point.y - center.y) <= counterRadius + tolerance
        case let .freehand(points):
            return Freehand.path(through: points).copy(strokingWithWidth: slop * 2, lineCap: .round, lineJoin: .round, miterLimit: 10).contains(point)
        case let .marker(points):
            return Freehand.path(through: points).copy(strokingWithWidth: tolerance * 2 + markerWidth, lineCap: .butt, lineJoin: .round, miterLimit: 10).contains(point)
        }
    }

    public mutating func offset(by delta: CGVector) {
        movePositions { CGPoint(x: $0.x + delta.dx, y: $0.y + delta.dy) }
    }

    public mutating func movePositions(_ move: (CGPoint) -> CGPoint) {
        func moved(_ rect: CGRect) -> CGRect { CGRect(origin: move(rect.origin), size: rect.size) }
        switch kind {
        case let .arrow(from, to): kind = .arrow(from: move(from), to: move(to))
        case let .line(from, to): kind = .line(from: move(from), to: move(to))
        case let .shape(shape, rect): kind = .shape(shape, rect: moved(rect))
        case let .highlight(rect): kind = .highlight(moved(rect))
        case let .pixelate(rect, amount): kind = .pixelate(moved(rect), amount: amount)
        case let .blur(rect, amount): kind = .blur(moved(rect), amount: amount)
        case let .spotlight(rect, style): kind = .spotlight(moved(rect), style: style)
        case let .text(string, origin, size): kind = .text(string, origin: move(origin), fontSize: size)
        case let .counter(number, center): kind = .counter(number, center: move(center))
        case let .note(string, rect): kind = .note(string, rect: moved(rect))
        case let .freehand(points): kind = .freehand(points.map(move))
        case let .marker(points): kind = .marker(points.map(move))
        case let .image(image, rect): kind = .image(image, rect: moved(rect))
        }
        calloutTip = calloutTip.map(move)
    }

    public mutating func moveBubble(by delta: CGVector) {
        let tip = calloutTip
        offset(by: delta)
        calloutTip = tip
    }

    public mutating func setSpotlightLook(effect: SpotlightStyle.Effect, strength: Double) {
        restyleSpotlight {
            $0.effect = effect
            $0.strength = strength
        }
    }

    public mutating func restyleSpotlight(_ change: (inout SpotlightStyle) -> Void) {
        if case let .spotlight(rect, style) = kind {
            var restyled = style
            change(&restyled)
            kind = .spotlight(rect, style: restyled)
        }
    }

    public var text: String? {
        switch kind {
        case let .text(string, _, _), let .note(string, _): string
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker, .image: nil
        }
    }

    public mutating func setText(_ string: String) {
        let edited = mixedRuns.flatMap { runs in text.map { runs.edited(from: $0, to: string, fallback: textSize ?? 0) } }
        replaceText(string)
        if let edited {
            sizeRuns = nil
            setTextRuns(edited)
        }
    }

    public mutating func setText(_ string: String, runs: TextRuns) {
        replaceText(string)
        sizeRuns = nil
        setTextRuns(runs)
    }

    private mutating func replaceText(_ string: String) {
        switch kind {
        case let .text(_, origin, fontSize): kind = .text(string, origin: origin, fontSize: fontSize)
        case let .note(_, rect): kind = .note(string, rect: rect)
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker, .image: break
        }
    }

    public mutating func setLineWidth(_ width: CGFloat) {
        if case let .text(string, origin, fontSize) = kind, lineWidth > 0 {
            kind = .text(string, origin: origin, fontSize: fontSize * width / lineWidth)
        }
        lineWidth = width
    }

    public var handles: [(handle: AnnotationHandle, point: CGPoint)] {
        switch kind {
        case let .arrow(from, to), let .line(from, to):
            let middle = curve.map { Self.curvePoint($0, at: 0.5) } ?? CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            return [(.start, from), (.end, to), (.mid, middle)]
        case .text where textWidth != nil, .shape, .highlight, .pixelate, .blur, .spotlight, .note, .freehand, .marker:
            let frame = bounds
            return AnnotationHandle.box.map { ($0, $0.point(in: frame)) } + (pointerTip.map { [(.tip, $0)] } ?? [])
        case let .image(_, rect):
            return AnnotationHandle.corners.map { ($0, $0.point(in: rect).turned(around: rect.centre, by: turn)) }
        case .text, .counter:
            return []
        }
    }

    public func radiusHandles(tolerance: CGFloat) -> [(handle: AnnotationHandle, point: CGPoint)] {
        guard let (shape, rect, radius) = cornerBox, min(rect.width, rect.height) >= tolerance * 10 else {
            return []
        }
        let inset = Self.radiusHandleInset(radius: radius, tolerance: tolerance)
        return shape.vertices(in: rect).rounded.sorted().compactMap { index in
            Self.radiusAxis(of: index, shape: shape, in: rect).map { corner, inward in
                (.radius(index), CGPoint(x: corner.x + inward.dx * inset, y: corner.y + inward.dy * inset))
            }
        }
    }

    private static func radiusHandleInset(radius: CGFloat, tolerance: CGFloat) -> CGFloat {
        tolerance * 2 + radius / 2
    }

    private static func radiusAxis(of index: Int, shape: BoxShape, in rect: CGRect) -> (corner: CGPoint, inward: CGVector)? {
        let points = shape.vertices(in: rect).points
        guard points.indices.contains(index) else {
            return nil
        }
        let corner = points[index]
        if shape == .rectangle {
            let handle = AnnotationHandle.corners[index]
            return (corner, CGVector(dx: -CGFloat(handle.dx), dy: -CGFloat(handle.dy)))
        }
        let toCentre = CGVector(dx: rect.midX - corner.x, dy: rect.midY - corner.y)
        let length = hypot(toCentre.dx, toCentre.dy)
        let step = 2.0.squareRoot() / length
        return length > 0 ? (corner, CGVector(dx: toCentre.dx * step, dy: toCentre.dy * step)) : nil
    }

    public func handle(at point: CGPoint, tolerance: CGFloat) -> AnnotationHandle? {
        func distance(_ p: CGPoint) -> CGFloat { hypot(point.x - p.x, point.y - p.y) }
        let bounds = bounds
        let centre = distance(CGPoint(x: bounds.midX, y: bounds.midY))
        let bendable = hypot(bounds.width, bounds.height) > tolerance * 4
        func isGrabbable(_ handle: AnnotationHandle, at handlePoint: CGPoint) -> Bool {
            switch handle {
            case .mid: bendable
            case .tip, .turn: true
            default: distance(handlePoint) < centre
            }
        }
        let turnKnob = turnStem(tolerance: tolerance).map { [(handle: AnnotationHandle.turn, point: $0.to)] } ?? []
        return (handles + radiusHandles(tolerance: tolerance) + turnKnob)
            .filter { abs(point.x - $0.point.x) <= tolerance && abs(point.y - $0.point.y) <= tolerance && isGrabbable($0.handle, at: $0.point) }
            .min { distance($0.point) < distance($1.point) }?
            .handle
    }

    public mutating func resize(_ handle: AnnotationHandle, to point: CGPoint, tolerance: CGFloat = 0, constrain: Bool = false, fromCenter: Bool = false) {
        if case let .radius(index) = handle {
            if let (shape, rect, _) = cornerBox, let (corner, inward) = Self.radiusAxis(of: index, shape: shape, in: rect) {
                let inset = ((point.x - corner.x) * inward.dx + (point.y - corner.y) * inward.dy) / 2
                cornerRadius = shape.clampedRadius(max(0, (inset - tolerance * 2) * 2), in: rect)
            }
            return
        }
        if handle == .tip {
            pointerTip = pointerTip == nil ? nil : point
            return
        }
        if handle == .turn {
            if takesTurn {
                turn(towards: point, snaps: constrain)
            }
            return
        }
        func corners(_ rect: CGRect) -> (min: CGPoint, max: CGPoint) {
            Self.boxCorners(of: rect, handle: handle, to: point, constrain: constrain, fromCenter: fromCenter)
        }
        func ends(_ from: CGPoint, _ to: CGPoint) -> (from: CGPoint, to: CGPoint) {
            let middle = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            let fixed = handle == .start ? to : from
            let anchor = fromCenter ? middle : fixed
            let moved = constrain ? Geometry.snapped(from: anchor, to: point) : point
            let other = fromCenter ? CGPoint(x: 2 * middle.x - moved.x, y: 2 * middle.y - moved.y) : fixed
            return handle == .start ? (moved, other) : (other, moved)
        }
        func box(_ rect: CGRect) -> CGRect {
            let (min, max) = corners(rect)
            return Geometry.normalized(from: min, to: max)
        }
        switch (kind, handle) {
        case let (.arrow(from, to), .start), let (.arrow(from, to), .end):
            let moved = ends(from, to)
            kind = .arrow(from: moved.from, to: moved.to)
        case let (.line(from, to), .start), let (.line(from, to), .end):
            let moved = ends(from, to)
            kind = .line(from: moved.from, to: moved.to)
        case (.arrow(let from, let to), .mid), (.line(let from, let to), .mid):
            let drag = CGVector(dx: point.x - (from.x + to.x) / 2, dy: point.y - (from.y + to.y) / 2)
            bend = hypot(drag.dx, drag.dy) < Self.minBend ? nil : drag
        case let (.text(string, origin, fontSize), _) where textWidth != nil:
            resizeTextBox(string, origin: origin, fontSize: fontSize, handle: handle, to: point, constrain: constrain)
        case (.arrow, _), (.line, _), (_, .start), (_, .end), (.text, _), (.counter, _): break
        case let (.shape(shape, rect), _): kind = .shape(shape, rect: box(rect))
        case let (.highlight(rect), _): kind = .highlight(box(rect))
        case let (.pixelate(rect, amount), _): kind = .pixelate(box(rect), amount: amount)
        case let (.blur(rect, amount), _): kind = .blur(box(rect), amount: amount)
        case let (.spotlight(rect, style), _): kind = .spotlight(box(rect), style: style)
        case let (.note(string, rect), _): resizeNote(string, rect: rect, handle: handle, to: point)
        case let (.freehand(points), _):
            let rect = bounds
            let (min, max) = corners(rect)
            kind = .freehand(Freehand.scaled(points, from: rect, min: min, max: max))
        case let (.marker(points), _):
            let rect = bounds
            let (min, max) = corners(rect)
            kind = .marker(Freehand.scaled(points, from: rect, min: min, max: max))
        case let (.image(image, rect), _):
            let local = unturned(point)
            let resized = Self.resizedImageRect(rect, handle: handle, to: local, free: constrain && !isSticker, fromCenter: fromCenter)
            let shaped = isSticker ? Self.squared(resized, handle: handle, fromCenter: fromCenter) : resized
            let placed = reanchored(shaped, from: rect, handle: handle, fromCenter: fromCenter)
            kind = .image(image, rect: placed)
            keepEdgeInProportion(from: rect.size, to: placed.size)
        }
    }

    private mutating func keepEdgeInProportion(from old: CGSize, to new: CGSize) {
        guard style.border == Sticker.edgeBorder(side: min(old.width, old.height)) else {
            return
        }
        style.border = Sticker.edgeBorder(side: min(new.width, new.height))
    }

    private static func boxCorners(of rect: CGRect, handle: AnnotationHandle, to point: CGPoint, constrain: Bool, fromCenter: Bool) -> (min: CGPoint, max: CGPoint) {
        let sideX = CGFloat(handle.dx), sideY = CGFloat(handle.dy)
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        var point = point
        if constrain, sideX != 0, sideY != 0, rect.width > 0, rect.height > 0 {
            let anchor = fromCenter ? centre : handle.opposite.point(in: rect)
            let half: CGFloat = fromCenter ? 0.5 : 1
            let dx = point.x - anchor.x, dy = point.y - anchor.y
            let factor = max(abs(dx) / (rect.width * half), abs(dy) / (rect.height * half))
            point = CGPoint(
                x: anchor.x + (dx == 0 ? sideX : dx < 0 ? -1 : 1) * rect.width * half * factor,
                y: anchor.y + (dy == 0 ? sideY : dy < 0 ? -1 : 1) * rect.height * half * factor
            )
        }
        func axis(_ side: CGFloat, to value: CGFloat, low: CGFloat, high: CGFloat) -> (low: CGFloat, high: CGFloat) {
            switch side {
            case -1: (value, fromCenter ? low + high - value : high)
            case 1: (fromCenter ? low + high - value : low, value)
            default: (low, high)
            }
        }
        var (minX, maxX) = axis(sideX, to: point.x, low: rect.minX, high: rect.maxX)
        var (minY, maxY) = axis(sideY, to: point.y, low: rect.minY, high: rect.maxY)
        if constrain, (sideX == 0) != (sideY == 0), rect.width > 0, rect.height > 0 {
            if sideX != 0 {
                let height = abs(maxX - minX) * rect.height / rect.width
                (minY, maxY) = (centre.y - height / 2, centre.y + height / 2)
            } else {
                let width = abs(maxY - minY) * rect.width / rect.height
                (minX, maxX) = (centre.x - width / 2, centre.x + width / 2)
            }
        }
        return (CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: maxY))
    }

    private static func resizedImageRect(_ rect: CGRect, handle: AnnotationHandle, to point: CGPoint, free: Bool, fromCenter: Bool) -> CGRect {
        guard handle.dx != 0, handle.dy != 0, rect.width > 0, rect.height > 0 else {
            return rect
        }
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let anchor = fromCenter ? centre : handle.opposite.point(in: rect)
        let reachX = (point.x - anchor.x) * CGFloat(handle.dx), reachY = (point.y - anchor.y) * CGFloat(handle.dy)
        let share: CGFloat = fromCenter ? 2 : 1
        let width: CGFloat, height: CGFloat
        if free {
            width = max(reachX * share, AnnotationImage.minSide)
            height = max(reachY * share, AnnotationImage.minSide)
        } else {
            let factor = max(reachX * share / rect.width, reachY * share / rect.height, AnnotationImage.minSide / min(rect.width, rect.height))
            width = rect.width * factor
            height = rect.height * factor
        }
        if fromCenter {
            return CGRect(x: centre.x - width / 2, y: centre.y - height / 2, width: width, height: height)
        }
        return CGRect(x: handle.dx < 0 ? anchor.x - width : anchor.x, y: handle.dy < 0 ? anchor.y - height : anchor.y, width: width, height: height)
    }

    private static func squared(_ rect: CGRect, handle: AnnotationHandle, fromCenter: Bool) -> CGRect {
        guard handle.dx != 0, handle.dy != 0, rect.width != rect.height else {
            return rect
        }
        let side = max(rect.width, rect.height)
        if fromCenter {
            return CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        }
        let anchor = handle.opposite.point(in: rect)
        return CGRect(x: handle.dx < 0 ? anchor.x - side : anchor.x, y: handle.dy < 0 ? anchor.y - side : anchor.y, width: side, height: side)
    }

    private mutating func resizeNote(_ string: String, rect: CGRect, handle: AnnotationHandle, to point: CGPoint) {
        guard let layout = noteLayout else {
            return
        }
        let frame = layout.frame
        let minWidth = NoteLayout.minWidth(fontSize: layout.fontSize)
        let minX: CGFloat, width: CGFloat
        switch handle.dx {
        case -1:
            minX = min(point.x, frame.maxX - minWidth)
            width = frame.maxX - minX
        case 1:
            minX = frame.minX
            width = max(point.x - frame.minX, minWidth)
        default:
            minX = frame.minX
            width = frame.width
        }
        let resized: CGRect
        switch handle.dy {
        case -1:
            let textHeight = NoteLayout(string: string, rect: CGRect(x: minX, y: 0, width: width, height: 0), fontSize: layout.fontSize, color: color, runs: mixedRuns, bubble: isCallout).frame.height
            let minY = min(point.y, frame.maxY - textHeight)
            resized = CGRect(x: minX, y: minY, width: width, height: frame.maxY - minY)
        case 1:
            resized = CGRect(x: minX, y: frame.minY, width: width, height: max(0, point.y - frame.minY))
        default:
            resized = CGRect(x: minX, y: rect.minY, width: width, height: rect.height)
        }
        kind = .note(string, rect: resized)
    }

    private mutating func resizeTextBox(_ string: String, origin: CGPoint, fontSize: CGFloat, handle: AnnotationHandle, to point: CGPoint, constrain: Bool) {
        let frame = bounds
        var point = point
        if constrain, handle.dx != 0, handle.dy != 0 {
            let (min, max) = Self.boxCorners(of: frame, handle: handle, to: point, constrain: true, fromCenter: false)
            point = CGPoint(x: handle.dx < 0 ? min.x : max.x, y: handle.dy < 0 ? min.y : max.y)
        }
        let resized = TextLayout.resizedBox(frame, handle: handle, to: point, minWidth: TextLayout.minWidth(fontSize: fontSize)) { width in
            TextLayout(string: string, fontSize: fontSize, color: color, width: width, runs: mixedRuns).size.height
        }
        kind = .text(string, origin: resized.origin, fontSize: fontSize)
        textWidth = resized.width
        if handle.dy != 0 {
            textBoxHeight = resized.height
        }
    }

    static let minBend: CGFloat = 3

    static func curvePoint(_ curve: (from: CGPoint, to: CGPoint, control: CGPoint), at t: CGFloat) -> CGPoint {
        let u = 1 - t
        return CGPoint(
            x: u * u * curve.from.x + 2 * u * t * curve.control.x + t * t * curve.to.x,
            y: u * u * curve.from.y + 2 * u * t * curve.control.y + t * t * curve.to.y
        )
    }

    private static func flattened(_ curve: (from: CGPoint, to: CGPoint, control: CGPoint)) -> [CGPoint] {
        (0...24).map { curvePoint(curve, at: CGFloat($0) / 24) }
    }

    static func distance(from p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else {
            return hypot(p.x - a.x, p.y - a.y)
        }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }
}

extension Array where Element == Annotation {
    public func topmostIndex(at point: CGPoint, tolerance: CGFloat, includingLocked: Bool = false) -> Int? {
        indices.reversed().first { !self[$0].isHidden && (includingLocked || !self[$0].isLocked) && self[$0].hitTest(point, tolerance: tolerance) }
    }

    public var spotlightStyle: SpotlightStyle? {
        lazy.compactMap { annotation -> SpotlightStyle? in
            if case let .spotlight(_, style) = annotation.kind { style } else { nil }
        }.first
    }

    public var nextCounterNumber: Int {
        compactMap { annotation -> Int? in
            if case let .counter(number, _) = annotation.kind {
                return number
            }
            return nil
        }.max().map { $0 + 1 } ?? 1
    }
}

public enum AnnotationHandle: Hashable, Sendable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left
    case start, end
    case mid
    case tip
    case turn
    case radius(Int)

    public static let box: [AnnotationHandle] = [.topLeft, .topRight, .bottomRight, .bottomLeft, .top, .right, .bottom, .left]
    public static let corners: [AnnotationHandle] = Array(box.prefix(4))

    var opposite: AnnotationHandle {
        switch self {
        case .topLeft: .bottomRight
        case .top: .bottom
        case .topRight: .bottomLeft
        case .right: .left
        case .bottomRight: .topLeft
        case .bottom: .top
        case .bottomLeft: .topRight
        case .left: .right
        case .start: .end
        case .end: .start
        case .mid, .tip, .turn, .radius: self
        }
    }

    var dx: Int {
        switch self {
        case .topLeft, .left, .bottomLeft: -1
        case .topRight, .right, .bottomRight: 1
        default: 0
        }
    }

    var dy: Int {
        switch self {
        case .topLeft, .top, .topRight: -1
        case .bottomLeft, .bottom, .bottomRight: 1
        default: 0
        }
    }

    public func point(in rect: CGRect) -> CGPoint {
        CGPoint(x: [rect.minX, rect.midX, rect.maxX][dx + 1], y: [rect.minY, rect.midY, rect.maxY][dy + 1])
    }
}

extension Annotation {
    public var layerName: String {
        name ?? automaticName
    }

    public mutating func rename(to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != layerName else {
            return
        }
        name = trimmed
    }

    private var automaticName: String {
        switch kind {
        case let .text(string, _, _): Self.firstWords(of: string) ?? kindTitle
        case let .note(string, _) where isCallout: Self.firstWords(of: string).map { String(localized: "Callout \($0)") } ?? kindTitle
        case let .note(string, _): Self.firstWords(of: string) ?? kindTitle
        case let .counter(number, _): String(localized: "Step \(number)")
        case .image where isSticker: sticker?.name ?? kindTitle
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .freehand, .marker, .image: kindTitle
        }
    }

    public var kindTitle: String {
        switch kind {
        case .arrow: String(localized: "Arrow")
        case .line: String(localized: "Line")
        case let .shape(shape, _): shape.title
        case .highlight: String(localized: "Highlight")
        case .pixelate: String(localized: "Pixelate")
        case .blur: String(localized: "Blur")
        case .spotlight: String(localized: "Spotlight")
        case .text: String(localized: "Text")
        case .note where isCallout: String(localized: "Callout")
        case .note: String(localized: "Note")
        case .counter: String(localized: "Step")
        case .freehand: String(localized: "Pen")
        case .marker: String(localized: "Highlighter")
        case .image where isSticker: String(localized: "Sticker")
        case .image: String(localized: "Image")
        }
    }

    public var accessibilityKind: String {
        layerName == kindTitle ? String(localized: "annotation") : kindTitle.localizedLowercase
    }


    private static func firstWords(of string: String, limit: Int = 24) -> String? {
        let words = string.split(whereSeparator: \.isWhitespace)
        guard let first = words.first else {
            return nil
        }
        var name = String(first.prefix(limit))
        for word in words.dropFirst() {
            guard name.count + 1 + word.count <= limit else {
                return name + "…"
            }
            name += " " + word
        }
        return name
    }
}
