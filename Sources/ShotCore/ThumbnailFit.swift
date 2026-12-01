import CoreGraphics

public enum ThumbnailFit {
    public static let widestFilled: CGFloat = 1.6

    public static func showsWhole(_ image: CGSize, in frame: CGSize) -> Bool {
        guard image.width > 0, image.height > 0, frame.width > 0, frame.height > 0 else {
            return false
        }
        return (image.width / image.height) / (frame.width / frame.height) > widestFilled
    }
}
