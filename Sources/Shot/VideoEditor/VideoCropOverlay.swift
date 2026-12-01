import AppKit
import ShotCore
import SwiftUI

struct VideoCropOverlay: View {
    private static let hitSize: CGFloat = 24

    let model: VideoEditorModel
    @State private var dragStart: CGRect?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        GeometryReader { geometry in
            if let target = model.cropTarget, let draft = model.cropDraft, let bounds = model.cropBounds, let mapping = mapping(target, in: geometry.size) {
                let box = mapping.box(draft)
                let local = CGRect(origin: .zero, size: box.size)
                let increased = contrast == .increased
                ZStack {
                    Path { path in
                        path.addLines(corners(of: bounds).map(mapping.toView))
                        path.closeSubpath()
                        path.addLines(corners(of: draft).map(mapping.toView))
                        path.closeSubpath()
                    }
                    .fill(VideoEditorSurface.well.opacity(increased ? 0.85 : 0.72), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                            .fill(Color.white.opacity(0.001))
                            .gesture(drag(within: bounds, mapping: mapping) { start, from, to in
                                CropGeometry.move(start, dx: to.x - from.x, dy: to.y - from.y, within: bounds)
                            })
                        CropFrameMarks(size: box.size, increased: increased)
                            .allowsHitTesting(false)
                        ForEach(CropHandle.allCases, id: \.self) { handle in
                            Color.clear
                                .contentShape(Rectangle())
                                .frame(width: Self.hitSize, height: Self.hitSize)
                                .position(handle.point(on: local))
                                .gesture(drag(within: bounds, mapping: mapping) { start, _, to in
                                    let shift = NSEvent.modifierFlags.contains(.shift) && start.height > 0
                                    let ratio = shift ? start.width / start.height : model.cropAspect.ratio(for: start.size)
                                    return CropGeometry.resize(start, handle: handle, to: to, within: bounds, ratio: ratio)
                                })
                        }
                    }
                    .frame(width: box.size.width, height: box.size.height)
                    .rotationEffect(.radians(box.angle))
                    .position(box.center)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(model.cropBarName))
                .accessibilityValue(Text(model.cropSizeText))
                .accessibilityHint(Text("Arrow keys move the crop and Option-arrow keys resize it. Return applies it."))
                .accessibilityActions {
                    let step = KeyboardArea.step
                    Button("Move Left") { model.stepCrop(right: -step, up: 0, resizing: false) }
                    Button("Move Right") { model.stepCrop(right: step, up: 0, resizing: false) }
                    Button("Move Up") { model.stepCrop(right: 0, up: step, resizing: false) }
                    Button("Move Down") { model.stepCrop(right: 0, up: -step, resizing: false) }
                    Button("Make Wider") { model.stepCrop(right: step, up: 0, resizing: true) }
                    Button("Make Narrower") { model.stepCrop(right: -step, up: 0, resizing: true) }
                    Button("Make Taller") { model.stepCrop(right: 0, up: step, resizing: true) }
                    Button("Make Shorter") { model.stepCrop(right: 0, up: -step, resizing: true) }
                }
                .onChange(of: mapping.transform, initial: true) { _, transform in
                    model.cropViewTransform = transform
                }
            }
        }
        .coordinateSpace(name: "crop")
    }

    private struct Mapping {
        var transform: CGAffineTransform

        func toView(_ point: CGPoint) -> CGPoint { point.applying(transform) }
        func fromView(_ point: CGPoint) -> CGPoint { point.applying(transform.inverted()) }

        func box(_ rect: CGRect) -> (center: CGPoint, size: CGSize, angle: CGFloat) {
            let scale = hypot(transform.a, transform.b)
            return (toView(CGPoint(x: rect.midX, y: rect.midY)), CGSize(width: rect.width * scale, height: rect.height * scale), atan2(transform.b, transform.a))
        }
    }

    private func mapping(_ target: VideoCropTarget, in size: CGSize) -> Mapping? {
        let frame = model.shownFrame
        guard frame.width > 0, frame.height > 0 else {
            return nil
        }
        let fit = min(size.width / frame.width, size.height / frame.height)
        let toView = CGAffineTransform(translationX: -frame.minX, y: -frame.minY)
            .concatenating(CGAffineTransform(scaleX: fit, y: fit))
            .concatenating(CGAffineTransform(translationX: (size.width - frame.width * fit) / 2, y: (size.height - frame.height * fit) / 2))
        switch target {
        case .frame:
            return Mapping(transform: toView)
        case let .clip(id):
            guard var clip = model.project.clip(id) else {
                return nil
            }
            clip.transform = clip.transform(atTimeline: model.playhead)
            return Mapping(transform: LayerGeometry.transform(for: clip, canvas: model.project.canvasSize).concatenating(toView))
        }
    }

    private func corners(of rect: CGRect) -> [CGPoint] {
        [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
    }

    private func drag(within bounds: CGRect, mapping: Mapping, change: @escaping (CGRect, CGPoint, CGPoint) -> CGRect) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("crop"))
            .onChanged { value in
                if dragStart == nil {
                    dragStart = model.cropDraft
                }
                if let start = dragStart {
                    model.cropDraft = change(start, mapping.fromView(value.startLocation), mapping.fromView(value.location))
                }
            }
            .onEnded { _ in
                dragStart = nil
            }
    }
}

private struct CropFrameMarks: View {
    let size: CGSize
    let increased: Bool

    private static let ink = Color(light: Theme.line, dark: Color(hex: 0xEDEBE6))
    private static let edge = Color(light: .white, dark: .black)

    var body: some View {
        let crop = CGRect(origin: .zero, size: size)
        ZStack(alignment: .topLeading) {
            Path { path in
                for third in [1.0 / 3, 2.0 / 3] {
                    path.addRect(CGRect(x: crop.width * third - 0.5, y: 0, width: 1, height: crop.height))
                    path.addRect(CGRect(x: 0, y: crop.height * third - 0.5, width: crop.width, height: 1))
                }
            }
            .fill(Color.white.opacity(increased ? 1 : 0.8))
            Path(crop.insetBy(dx: -0.5, dy: -0.5)).stroke(Self.edge, lineWidth: 1)
            Path(crop.insetBy(dx: 0.75, dy: 0.75)).stroke(Self.ink, lineWidth: 1.5)
            let marks = marks(crop)
            marks.stroke(Self.edge, lineWidth: 2)
            marks.fill(Self.ink)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func marks(_ crop: CGRect) -> Path {
        var path = Path()
        for corner in CropMarks.corners(of: crop) {
            path.addLines(corner)
            path.closeSubpath()
        }
        for bar in CropMarks.bars(of: crop) {
            path.addRoundedRect(in: bar, cornerSize: CGSize(width: CropMarks.barRadius, height: CropMarks.barRadius), style: .circular)
        }
        return path
    }
}

extension VideoEditorModel: CropBarEditing {
    var showsCropBar: Bool { isCropping && cropDraft != nil }

    var cropBarFoot: CGSize { showsDrawTools ? CGSize(width: 40, height: 0) : .zero }

    var cropKeptSize: CGSize {
        guard let cropDraft else {
            return .zero
        }
        return CropBar.keptSize(videoDraft: cropDraft, croppingFrame: cropTarget == .frame, canvas: project.canvasSize)
    }

    var canResetCrop: Bool { cropDraft != nil && cropDraft != cropBounds }

    var cropSizeText: String {
        let size = cropKeptSize
        return String(localized: "\(Int(size.width.rounded())) by \(Int(size.height.rounded())) pixels")
    }

    @discardableResult
    func stepCrop(right: CGFloat, up: CGFloat, resizing: Bool, announcing: Bool = true) -> Bool {
        guard let draft = cropDraft, let bounds = cropBounds else {
            return false
        }
        let linear = CGAffineTransform(a: cropViewTransform.a, b: cropViewTransform.b, c: cropViewTransform.c, d: cropViewTransform.d, tx: 0, ty: 0)
        if resizing {
            let scale = max(hypot(linear.a, linear.b), .leastNonzeroMagnitude)
            cropDraft = KeyboardArea.stepped(draft, right: right / scale, up: up / scale, resizing: true, ratio: cropAspect.ratio(for: draft.size), in: bounds)
        } else {
            let delta = CGPoint(x: right, y: -up).applying(linear.inverted())
            cropDraft = CropGeometry.move(draft, dx: delta.x, dy: delta.y, within: bounds)
        }
        if announcing, let window = NSApp.keyWindow {
            NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [.announcement: cropSizeText, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        }
        return true
    }

    var cropBarName: LocalizedStringResource {
        if cropTarget == .frame {
            return "Crop Frame"
        }
        return "Crop Clip"
    }

    var cropResetDetail: LocalizedStringResource {
        if cropTarget == .frame {
            return "Shows the whole frame again, so nothing is cropped off."
        }
        return "Shows the clip's whole picture again, so nothing is cropped off."
    }

    var cropApplyDetail: LocalizedStringResource { "Keeps what's inside the crop. Undo takes it back." }
}
