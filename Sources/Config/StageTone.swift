import UIKit

/// The light of a stage. `TONES` in Web/index.html holds the same values.
/// The hills and the mist stay light enough for dark figures; `ToneTests` checks that.
struct StageTone {
    /// What stands on the hills.
    enum Scenery: Int {
        case valley, bridges, bamboo, tower, oni
    }

    struct Sun {
        let color: UIColor
        /// A share of the width of the view, and points from the top.
        let x, y: CGFloat
        let size: CGFloat
        /// How strong the light around it is.
        let glow: CGFloat
    }

    let scenery: Scenery
    let skyTop, skyLow: UIColor
    let sun: Sun
    /// From far to near.
    let ridges: [UIColor]
    /// From 0, round hills, to 1, sharp ones.
    let rough: CGFloat
    /// The blocks of the level: the front at the top and further down, and the floor.
    let face, faceDeep, top: UIColor
    /// A light veil between the hills and the fighters.
    let mist: UIColor
    let mistStrength: CGFloat
    /// The afterimages of a dash.
    let ghost: UIColor

    /// The place of a level in the lists of tones and sound beds. Endless mode borrows the night of the Lantern Tower,
    /// and the practice levels the first morning.
    static func index(of level: LevelLayout) -> Int {
        let index = level.isEndless ? 3 : (level.stage?.number ?? 1) - 1
        return all.indices.contains(index) ? index : 0
    }

    static func of(_ level: LevelLayout) -> StageTone { all[index(of: level)] }

    static let all = [
        // Paper Valley: a warm morning
        StageTone(
            scenery: .valley, skyTop: UIColor(hex: 0xE9B98C), skyLow: UIColor(hex: 0xF6E6C6),
            sun: Sun(color: UIColor(hex: 0xD9472F), x: 0.68, y: 118, size: 62, glow: 0.35),
            ridges: [UIColor(hex: 0xCFA694), UIColor(hex: 0x9B8795), UIColor(hex: 0x666A88)], rough: 0,
            face: UIColor(hex: 0x2F3C5C), faceDeep: UIColor(hex: 0x222B45), top: UIColor(hex: 0xF8EED8),
            mist: UIColor(hex: 0xFBE3C0), mistStrength: 0.34, ghost: UIColor(hex: 0x2F3C5C)
        ),
        // Crane Bridges: clear noon over water
        StageTone(
            scenery: .bridges, skyTop: UIColor(hex: 0x7FBCC4), skyLow: UIColor(hex: 0xEEF4DD),
            sun: Sun(color: UIColor(hex: 0xFFF6D8), x: 0.3, y: 92, size: 46, glow: 0.7),
            ridges: [UIColor(hex: 0xB7D3C6), UIColor(hex: 0x86B0AA), UIColor(hex: 0x578A8E)], rough: 0,
            face: UIColor(hex: 0x2B5560), faceDeep: UIColor(hex: 0x1C3944), top: UIColor(hex: 0xFBF6E2),
            mist: UIColor(hex: 0xEAF6E6), mistStrength: 0.32, ghost: UIColor(hex: 0x1F5561)
        ),
        // Ink Steps: rain mist, almost without color
        StageTone(
            scenery: .bamboo, skyTop: UIColor(hex: 0xA3A5A8), skyLow: UIColor(hex: 0xF1EFEA),
            sun: Sun(color: UIColor(hex: 0xC4483A), x: 0.76, y: 104, size: 34, glow: 0.12),
            ridges: [UIColor(hex: 0xC9C8C6), UIColor(hex: 0xA09FA1), UIColor(hex: 0x77767C)], rough: 0.5,
            face: UIColor(hex: 0x3B3A42), faceDeep: UIColor(hex: 0x24232A), top: UIColor(hex: 0xF7F5EF),
            mist: UIColor(hex: 0xF4F2EE), mistStrength: 0.42, ghost: UIColor(hex: 0x3B3A42)
        ),
        // Lantern Tower: blue night, warm light from below
        StageTone(
            scenery: .tower, skyTop: UIColor(hex: 0x1F2C5A), skyLow: UIColor(hex: 0xEEA765),
            sun: Sun(color: UIColor(hex: 0xFBEEC2), x: 0.22, y: 84, size: 38, glow: 0.45),
            ridges: [UIColor(hex: 0xA07A92), UIColor(hex: 0x8773A0), UIColor(hex: 0x6B67A0)], rough: 0,
            face: UIColor(hex: 0x252A55), faceDeep: UIColor(hex: 0x171A38), top: UIColor(hex: 0xFFE3AD),
            mist: UIColor(hex: 0xFFC98A), mistStrength: 0.4, ghost: UIColor(hex: 0x2B2F6B)
        ),
        // The Oni's Gate: a red moon over ash
        StageTone(
            scenery: .oni, skyTop: UIColor(hex: 0x3D1424), skyLow: UIColor(hex: 0xEFA878),
            sun: Sun(color: UIColor(hex: 0xC22A22), x: 0.5, y: 150, size: 104, glow: 0.5),
            ridges: [UIColor(hex: 0xBD8078), UIColor(hex: 0x9C6A70), UIColor(hex: 0x80596A)], rough: 1,
            face: UIColor(hex: 0x3A2230), faceDeep: UIColor(hex: 0x22131D), top: UIColor(hex: 0xF3DCC4),
            mist: UIColor(hex: 0xF7C9A4), mistStrength: 0.36, ghost: UIColor(hex: 0x5A1A2C)
        )
    ]
}
