import CoreGraphics

/// The ninja's body as angles. They are measured from straight down; positive points the way the ninja faces.
struct NinjaPose {
    var lean, hip: CGFloat
    var thighA, kneeA, thighB, kneeB: CGFloat
    /// Arm A always holds the sword, and `blade` is the sword's own angle.
    var armA, elbowA, armB, elbowB: CGFloat
    var blade: CGFloat

    static func running(_ phase: CGFloat) -> NinjaPose {
        let swing = sin(phase), lift = cos(phase)
        return NinjaPose(
            lean: 0.42, hip: 23 + abs(lift) * 2.5,
            thighA: swing * 0.95 + 0.15, kneeA: 0.25 + max(0, lift) * 1.35,
            thighB: -swing * 0.95 + 0.15, kneeB: 0.25 + max(0, -lift) * 1.35,
            armA: -0.75 + swing * 0.12, elbowA: 0.1, armB: 0.7 - swing * 0.35, elbowB: 1.1, blade: -1.95
        )
    }

    static let rising = NinjaPose(
        lean: 0.2, hip: 25, thighA: 1.35, kneeA: 1.6, thighB: -0.35, kneeB: 0.35, armA: -0.9, elbowA: 0.2, armB: 1.9, elbowB: 0.5, blade: -2.2)
    static let dropping = NinjaPose(
        lean: 0.1, hip: 26, thighA: 0.75, kneeA: 0.9, thighB: -0.45, kneeB: 0.7, armA: -1.5, elbowA: -0.3, armB: 1.6, elbowB: 0.5, blade: -2.5)
    static let wallSlide = NinjaPose(
        lean: -0.3, hip: 22, thighA: 1.25, kneeA: 0.95, thighB: 0.65, kneeB: 0.5, armA: -0.6, elbowA: 0.3, armB: 2.35, elbowB: 0.2, blade: -0.9)
    static let wallBounce = NinjaPose(
        lean: 0.75, hip: 25, thighA: 1.0, kneeA: 1.9, thighB: -0.95, kneeB: 0.15, armA: -1.3, elbowA: 0.2, armB: 1.7, elbowB: 0.2, blade: -1.75)
    static let slam = NinjaPose(
        lean: 0.12, hip: 27, thighA: 1.5, kneeA: 2.1, thighB: 0.05, kneeB: 0.1, armA: 0.5, elbowA: 0.1, armB: 0.7, elbowB: 0.1, blade: 0)
    static let standing = NinjaPose(
        lean: 0.08, hip: 25, thighA: 0.3, kneeA: 0.2, thighB: -0.3, kneeB: 0.05, armA: 0.35, elbowA: 0.35, armB: -0.25, elbowB: 0.35, blade: 0.95)

    static let dashing = NinjaPose(
        lean: 0.95, hip: 22, thighA: 1.1, kneeA: 1.5, thighB: -1.0, kneeB: 0.1, armA: -1.2, elbowA: 0.2, armB: -0.9, elbowB: 0.2, blade: -1.7)

    /// The look of one slash: the sword arm swings from one angle to another, the trail follows, and the body leans in.
    struct Swing {
        let from, to, wide, tall, thick, lean: CGFloat
    }

    static let swings = [
        Swing(from: 2.7, to: 0.5, wide: 60, tall: 52, thick: 17, lean: 0.1),
        Swing(from: 0.1, to: 2.6, wide: 60, tall: 56, thick: 17, lean: -0.12),
        Swing(from: 2.35, to: 0.75, wide: 68, tall: 26, thick: 14, lean: 0.4),
        Swing(from: 4.3, to: -0.3, wide: 74, tall: 64, thick: 24, lean: 0.3)
    ]

    static func goal(for player: PlayerController, phase: CGFloat) -> NinjaPose {
        switch player.movement {
        case .run: abs(player.vx) < 12 ? standing : running(phase)
        case .jump: player.vy > 0 ? rising : dropping
        case .wallSlide: wallSlide
        case .wallBounce: wallBounce
        case .dash: dashing
        case .groundSlam: slam
        case .cleared: abs(player.vx) > 40 && player.vy == 0 ? running(phase) : standing
        }
    }

    /// Moves every angle part of the way to another pose.
    mutating func blend(to goal: NinjaPose, by share: CGFloat) {
        let parts: [WritableKeyPath<NinjaPose, CGFloat>] = [
            \.lean, \.hip, \.thighA, \.kneeA, \.thighB, \.kneeB, \.armA, \.elbowA, \.armB, \.elbowB, \.blade
        ]
        for part in parts { self[keyPath: part] += (goal[keyPath: part] - self[keyPath: part]) * share }
    }

    /// Points around the feet, with y pointing up.
    struct Joints {
        let hip, chest, head: CGPoint
        let legA, legB, armA, armB: [CGPoint]
    }

    func joints(facing: CGFloat) -> Joints {
        func limb(_ from: CGPoint, _ first: CGFloat, _ second: CGFloat, length: CGFloat) -> [CGPoint] {
            let middle = pt(from.x + sin(first) * length * facing, from.y - cos(first) * length)
            return [from, middle, pt(middle.x + sin(second) * length * facing, middle.y - cos(second) * length)]
        }
        let hipPoint = pt(-sin(lean) * 6 * facing, hip)
        let chest = pt(hipPoint.x + sin(lean) * 17 * facing, hipPoint.y + cos(lean) * 17)
        let head = pt(chest.x + sin(lean * 0.8) * 9 * facing, chest.y + cos(lean * 0.8) * 8)
        return Joints(
            hip: hipPoint, chest: chest, head: head,
            legA: limb(hipPoint, thighA, thighA - kneeA, length: 13),
            legB: limb(hipPoint, thighB, thighB - kneeB, length: 13),
            armA: limb(chest, armA, armA + elbowA, length: 9),
            armB: limb(chest, armB, armB + elbowB, length: 9)
        )
    }
}
