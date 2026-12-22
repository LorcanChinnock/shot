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
            [.shape(pill, .main), .label]
        case .fixed:
            [.shape(starburst, .main), .label]
        case .beta:
            [.shape("M13 11 H35 L45 24 L35 37 H13 L3 24 Z", .main), .label]
        case .pro:
            [.shape("M5 9 H43 V24 C43 34 35 40 24 45 C13 40 5 34 5 24 Z", .main), .label]
        case .before:
            [.shape("M3 24 L15 7 V13 H45 V35 H15 V41 Z", .main), .label]
        case .after:
            [.shape("M45 24 L33 7 V13 H3 V35 H33 V41 Z", .main), .label]
        case .soon:
            [.shape("M3 11 H45 V20 A4 4 0 0 0 45 28 V37 H3 V28 A4 4 0 0 0 3 20 Z", .main), .label]
        case .sale:
            [
                .shape("M15 10 H41 Q45 10 45 14 V34 Q45 38 41 38 H15 L3 24 Z", .main),
                .shape("M13 24 A2.5 2.5 0 0 1 8 24 A2.5 2.5 0 0 1 13 24 Z", .paper),
                .label,
            ]
        case .example:
            [.shape("M9 12 H46 L39 36 H2 Z", .main), .label]
        case .tip:
            [.shape("M9 7 H39 Q45 7 45 13 V28 Q45 34 39 34 H23 L12 44 L14 34 H9 Q3 34 3 28 V13 Q3 7 9 7 Z", .main), .label]
        case .draft:
            [
                .shape("M4 9 H34 L44 19 V39 H4 Z", .main),
                .shape("M34 9 V19 H44 Z", .paper),
                .label,
            ]
        case .yourText:
            [.shape("M3 12 H45 L41 24 L45 36 H3 L7 24 Z", .main), .label]
        case .done:
            [
                .shape("M11 6 H37 Q42 6 42 11 V37 Q42 42 37 42 H11 Q6 42 6 37 V11 Q6 6 11 6 Z", .main),
                .stroke("M14 25 L21 32 L35 16", .mark, width: bold),
            ]
        case .blocked:
            [.shape(ring, .main), .shape("M13 20 H35 V28 H13 Z", .paper)]
        case .inProgress:
            [
                .shape(ring, .main),
                .stroke("M14 22 A10 10 0 0 1 31.5 17.5 M32 11 V18 H25 M34 26 A10 10 0 0 1 16.5 30.5 M16 37 V30 H23", .mark, width: 3.5),
            ]
        case .waiting:
            [
                .shape("M13 9 H35 C35 17 29 20 27 24 C29 28 35 31 35 39 H13 C13 31 19 28 21 24 C19 20 13 17 13 9 Z", .paper),
                .fill("M18 15 H30 C28.5 18 26 20 24 22 C22 20 19.5 18 18 15 Z M24 29 C27 31 31 33.5 32 37 H16 C17 33.5 21 31 24 29 Z", .main),
                .stroke("M9 8 H39 M9 40 H39", .ink, width: bold),
            ]
        case .lock:
            [
                .shape("M14 24 V16 A10 10 0 0 1 34 16 V24 H28 V16 A4 4 0 0 0 20 16 V24 Z", .paper),
                .shape("M12 22 H36 Q39 22 39 25 V40 Q39 43 36 43 H12 Q9 43 9 40 V25 Q9 22 12 22 Z", .main),
                .fill("M27 30.5 A3 3 0 0 1 25.5 33.1 V37 H22.5 V33.1 A3 3 0 1 1 27 30.5 Z", .mark),
            ]
        case .doubleClick:
            [
                .shape("M20 19 L40 28 L31.5 30.5 L37 39 L33 42 L27.5 33.4 L22 39 Z", .main),
                .stroke("M12.5 19 A7.5 7.5 0 0 1 20 11.5 A7.5 7.5 0 0 1 27 16 M6.5 19 A13.5 13.5 0 0 1 20 5.5 A13.5 13.5 0 0 1 32.5 14", .ink, width: hairline),
            ]
        case .drag:
            [
                .shape("M24 4 L31 12 H27 V21 H36 V17 L44 24 L36 31 V27 H27 V36 H31 L24 44 L17 36 H21 V27 H12 V31 L4 24 L12 17 V21 H21 V12 H17 Z", .main),
            ]
        case .scroll:
            [
                .shape("M12.5 21.5 A11.5 11.5 0 0 1 35.5 21.5 V26.5 A11.5 11.5 0 0 1 12.5 26.5 Z", .main),
                .stroke("M24 17 V24", .mark, width: bold),
                .stroke("M18 8 L24 3.5 L30 8 M18 40 L24 44.5 L30 40", .ink, width: hairline),
            ]
        case .tap:
            [
                .shape("M19 34 V15 A3.75 3.75 0 0 1 26.5 15 V25 L36 26.8 Q40 27.8 39.4 32 L38 40 Q37.3 44 33 44 H25 Q22.5 44 21 42 L12.5 32.5 Q11 30 13.5 28.6 Q15.5 27.6 17.5 29.6 Z", .main),
                .stroke("M15.5 21 A9.5 9.5 0 1 1 30 21", .ink, width: hairline),
            ]
        case .command:
            keycap("M20 20 H28 V28 H20 Z M20 20 V16.5 A3.5 3.5 0 1 0 16.5 20 H31.5 A3.5 3.5 0 1 0 28 16.5 V31.5 A3.5 3.5 0 1 0 31.5 28 H16.5 A3.5 3.5 0 1 0 20 31.5 V20")
        case .shift:
            keycap("M24 14 L34 24.5 H29 V33 H19 V24.5 H14 Z")
        case .option:
            keycap("M13 16 H19 L29 32 H35 M27 16 H35")
        case .control:
            keycap("M15 27 L24 18 L33 27")
        case .returnKey:
            keycap("M33 16 V22 Q33 27 28 27 H15 M21 21 L15 27 L21 33")
        case .escape:
            keycap("M11 24.5 H18 C18 22 16.5 20 14.5 20 C12.2 20 11 22 11 24.5 C11 27.5 12.8 29 15 29 C16.3 29 17.3 28.6 18 28 M27 21 C26 20.2 25 20 24 20 C22.3 20 21.3 20.9 21.3 22.2 C21.3 25 27 23.8 27 26.6 C27 28.2 25.6 29 24 29 C22.8 29 21.8 28.7 21 28 M37 21.5 C36 20.5 35 20 33.8 20 C31.5 20 30 22 30 24.5 C30 27 31.5 29 33.8 29 C35 29 36 28.5 37 27.5", width: 2.5)
        case .fire:
            [
                .shape("M25 4 C27 12 39 18 39 29 C39 38 32.5 44 24 44 C15.5 44 9 38 9 29.5 C9 23 12 19 15 17 C15 21 17 23 19.5 23 C17.5 15 21 8 25 4 Z", .main),
                .shape("M25 25 C28 29 31 32 31 36 C31 40 28 42 24 42 C20 42 17 40 17 36 C17 32 22 30 25 25 Z", .paper),
            ]
        case .eyes:
            [
                .shape("M23 24 A9.5 14 0 0 1 4 24 A9.5 14 0 0 1 23 24 Z", .main),
                .shape("M44 24 A9.5 14 0 0 1 25 24 A9.5 14 0 0 1 44 24 Z", .main),
                .fill("M21 27 A5 6 0 0 1 11 27 A5 6 0 0 1 21 27 Z M42 27 A5 6 0 0 1 32 27 A5 6 0 0 1 42 27 Z", .ink),
            ]
        case .oops:
            [
                .shape(ring, .main),
                .fill(faceEyes, .ink),
                .shape("M17 27 H31 Q35 27 35 31 Q35 35 31 35 H17 Q13 35 13 31 Q13 27 17 27 Z", .paper),
                .stroke("M13.5 31 H34.5 M20 27.5 V34.5 M28 27.5 V34.5", .ink, width: 2),
            ]
        case .party:
            [
                .shape("M6 43 L15 18 L31 34 Z", .main),
                .stroke("M22 18 C22 13 26 12 25 6 M31 24 C36 22 37 18 43 19", .ink, width: hairline),
                .fill("M36 9 A3 3 0 0 1 30 9 A3 3 0 0 1 36 9 Z M43 31 A3 3 0 0 1 37 31 A3 3 0 0 1 43 31 Z M17 8 A2.5 2.5 0 0 1 12 8 A2.5 2.5 0 0 1 17 8 Z", .ink),
            ]
        case .smile:
            [
                .shape(ring, .main),
                .fill(faceEyes, .ink),
                .stroke("M15 29 C19 36 29 36 33 29", .ink, width: hairline),
            ]
        case .sad:
            [
                .shape(ring, .main),
                .fill(faceEyes, .ink),
                .stroke("M16 34 C19.5 28.5 28.5 28.5 32 34", .ink, width: hairline),
            ]
        case .rocket:
            [
                .shape("M18 26 L9 35 V41 L18 36 Z", .paper),
                .shape("M30 26 L39 35 V41 L30 36 Z", .paper),
                .shape("M20 37 L24 45 L28 37 Z", .paper),
                .shape("M24 3 C32 9 34 20 31 37 H17 C14 20 16 9 24 3 Z", .main),
                .shape("M29 18 A5 5 0 0 1 19 18 A5 5 0 0 1 29 18 Z", .paper),
            ]
        }
    }

    static func labelRoom(of sticker: ShotSticker) -> CGFloat {
        switch sticker {
        case .before, .after: 27
        case .sale: 25
        case .soon, .example: 27
        case .yourText: 29
        case .fixed, .beta: 30
        case .pro, .draft: 32
        default: 34
        }
    }

    static func labelCenter(of sticker: ShotSticker) -> CGPoint {
        switch sticker {
        case .before: CGPoint(x: 28, y: 24)
        case .after: CGPoint(x: 20, y: 24)
        case .sale: CGPoint(x: 29.5, y: 24)
        case .pro: CGPoint(x: 24, y: 23)
        case .tip: CGPoint(x: 24, y: 20.5)
        case .draft: CGPoint(x: 23, y: 27)
        default: CGPoint(x: 24, y: 24)
        }
    }

    private static let starburst = "M24 2.5 L28.05 6.26 L33.33 4.63 L35.35 9.77 L40.81 10.59 L40.4 16.1 L44.96 19.22 L42.2 24 L44.96 28.78 L40.4 31.9 L40.81 37.41 L35.35 38.23 L33.33 43.37 L28.05 41.74 L24 45.5 L19.95 41.74 L14.67 43.37 L12.65 38.23 L7.19 37.41 L7.6 31.9 L3.04 28.78 L5.8 24 L3.04 19.22 L7.6 16.1 L7.19 10.59 L12.65 9.77 L14.67 4.63 L19.95 6.26 Z"

    private static func keycap(_ glyph: String, width: CGFloat = 3.5) -> [Part] {
        [
            .shape("M10 6 H38 Q43 6 43 11 V37 Q43 42 38 42 H10 Q5 42 5 37 V11 Q5 6 10 6 Z", .main),
            .stroke(glyph, .mark, width: width),
        ]
    }

    private static let pill = "M14 13 H34 A11 11 0 0 1 34 35 H14 A11 11 0 0 1 14 13 Z"

    private static let faceEyes = "M20 19 A3 3 0 0 1 14 19 A3 3 0 0 1 20 19 Z M34 19 A3 3 0 0 1 28 19 A3 3 0 0 1 34 19 Z"

    private static let ring = "M43 24 A19 19 0 0 1 5 24 A19 19 0 0 1 43 24 Z"
}
