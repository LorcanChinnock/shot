import CoreGraphics
import Foundation

public enum AnnotationClipboard {
    public static let pasteboardType = "com.lorcanwashere.Shot.annotation"

    public static func data(for annotation: Annotation) throws -> Data {
        try JSONEncoder().encode(annotation)
    }

    public static func annotation(from data: Data) throws -> Annotation {
        try JSONDecoder().decode(Annotation.self, from: data)
    }
}

public enum NudgeDirection: Sendable {
    case left, right, up, down

    public func offset(large: Bool) -> CGVector {
        let step: CGFloat = large ? 10 : 1
        switch self {
        case .left: return CGVector(dx: -step, dy: 0)
        case .right: return CGVector(dx: step, dy: 0)
        case .up: return CGVector(dx: 0, dy: -step)
        case .down: return CGVector(dx: 0, dy: step)
        }
    }
}
