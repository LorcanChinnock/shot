import CoreGraphics

enum ShotStickerArt {
    enum Part: Equatable {
        case shape(String, StickerPalette.Paint)
        case fill(String, StickerPalette.Paint)
        case stroke(String, StickerPalette.Paint, width: CGFloat)
        case label
    }

    static let bold: CGFloat = 4.5
    static let hairline = StickerArt.outlineWidth

    static func parts(of sticker: ShotSticker) -> [Part] {
        switch sticker {
        case .check:
            [.shape(ring, .main), .stroke("M15 24.5 L21 30.5 L33 17.5", .mark, width: bold)]
        case .cross:
            [.shape(ring, .main), .stroke("M17 17 L31 31 M31 17 L17 31", .mark, width: bold)]
        case .question:
            [
                .shape(ring, .main),
                .stroke("M18.5 19 V18.9 A5.5 5.5 0 1 1 26.4948 23.8016 C24.7 24.8 24 25.8 24 27.8", .mark, width: 4),
                .fill("M26.6 34 A2.6 2.6 0 0 1 21.4 34 A2.6 2.6 0 0 1 26.6 34 Z", .mark),
            ]
        case .warning:
            [
                .shape("M24 6 L44 41 H4 Z", .main),
                .stroke("M24 18 V29", .mark, width: bold),
                .fill("M26.6 35 A2.6 2.6 0 0 1 21.4 35 A2.6 2.6 0 0 1 26.6 35 Z", .mark),
            ]
        case .info:
            [
                .shape(ring, .main),
                .stroke("M24 22 V33", .mark, width: bold),
                .fill("M26.8 15.5 A2.8 2.8 0 0 1 21.2 15.5 A2.8 2.8 0 0 1 26.8 15.5 Z", .mark),
            ]
        case .star:
            [.shape("M24 5 L29.6 17 L42.6 18.4 L32.9 27.2 L35.7 40 L24 33.4 L12.3 40 L15.1 27.2 L5.4 18.4 L18.4 17 Z", .main)]
        case .heart:
            [.shape("M24 41 C24 41 6 30 6 18 A9.0554 9.0554 0 0 1 24 16 A9.0554 9.0554 0 0 1 42 18 C42 30 24 41 24 41 Z", .main)]
        case .thumbsUp:
            [
                .shape("M8 21 H15 V41 H8 Z", .paper),
                .shape("M15 22 L22 8 C25 8 27 10 26.5 13 L25 20 H36 Q40 20 40 24.6 L38 36.6 Q37.5 41 33 41 H15 Z", .main),
            ]
        case .thumbsDown:
            [
                .shape("M40 27 H33 V7 H40 Z", .paper),
                .shape("M33 26 L26 40 C23 40 21 38 21.5 35 L23 28 H12 Q8 28 8 23.4 L10 11.4 Q10.5 7 15 7 H33 Z", .main),
            ]
        case .pointer:
            [.shape("M4 24 L24 10 V18 H42 V30 H24 V38 Z", .main)]
        case .click:
            [
                .shape("M19 17 L39 26 L30.5 28.5 L36 37 L32 40 L26.5 31.4 L21 37 Z", .main),
                .stroke("M13 9 L16 13 M9 17 H14 M20 5 V10 M28 8 L25.5 12", .ink, width: hairline),
            ]
        case .bug:
            [
                .shape("M35 27 A11 13 0 0 1 13 27 A11 13 0 0 1 35 27 Z", .main),
                .stroke("M24 15 V40 M13 24 H6 M42 24 H35 M14 33 L8 37 M34 33 L40 37 M15 17 L10 13 M33 17 L38 13", .ink, width: hairline),
                .shape("M30 12 A6 6 0 0 1 18 12 A6 6 0 0 1 30 12 Z", .main),
            ]
        case .pin:
            [
                .stroke("M24 44 V30", .ink, width: hairline),
                .shape("M36 17 A12 12 0 0 1 12 17 A12 12 0 0 1 36 17 Z", .main),
                .fill("M23.5 13 A3.5 3.5 0 0 1 16.5 13 A3.5 3.5 0 0 1 23.5 13 Z", .shine),
            ]
        case .lightbulb:
            [
                .shape("M17 31 C13 28 11 24 11 20 A13 13 0 0 1 37 20 C37 24 35 28 31 31 V35 H17 Z", .main),
                .stroke("M18 40 H30 M20 44 H28", .ink, width: hairline),
            ]
        case .new:
            [.shape("M14 13 H34 A11 11 0 0 1 34 35 H14 A11 11 0 0 1 14 13 Z", .main), .label]
        case .fixed:
            [.shape(starburst, .main), .label]
        }
    }

    static func labelRoom(of sticker: ShotSticker) -> CGFloat {
        sticker == .fixed ? 30 : 34
    }

    private static let starburst = "M24 2.5 L28.05 6.26 L33.33 4.63 L35.35 9.77 L40.81 10.59 L40.4 16.1 L44.96 19.22 L42.2 24 L44.96 28.78 L40.4 31.9 L40.81 37.41 L35.35 38.23 L33.33 43.37 L28.05 41.74 L24 45.5 L19.95 41.74 L14.67 43.37 L12.65 38.23 L7.19 37.41 L7.6 31.9 L3.04 28.78 L5.8 24 L3.04 19.22 L7.6 16.1 L7.19 10.59 L12.65 9.77 L14.67 4.63 L19.95 6.26 Z"

    private static let ring = "M43 24 A19 19 0 0 1 5 24 A19 19 0 0 1 43 24 Z"
}
