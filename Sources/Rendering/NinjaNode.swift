import SpriteKit

/// The hooded ninja: a dark figure with a paper rim, a short cloak over one shoulder, a pale mask and a drawn sword.
/// The node stays at (0, 0) of the level and draws at the ninja's position.
final class NinjaNode: SKNode {
    /// One full copy of the body: the paper rim behind, the dark clothes in front.
    private struct Body {
        let armB, legB, torso, legA, skirt, hood: SKShapeNode

        init(isRim: Bool, z: CGFloat, parent: SKNode) {
            let color = isRim ? Theme.torn : Theme.ink
            let extra: CGFloat = isRim ? 3.2 : 0
            armB = .stroke(color, width: 5 + extra)
            legB = .stroke(color, width: 6.5 + extra)
            torso = .stroke(color, width: 12 + extra)
            legA = .stroke(color, width: 6.5 + extra)
            skirt = .area(isRim ? color : Theme.tunic, edge: isRim ? color : nil, width: extra)
            hood = .area(color, edge: color, width: 1.5 + extra)
            for (order, part) in [armB, legB, torso, legA, skirt, hood].enumerated() {
                part.zPosition = z + CGFloat(order) * 0.1
                parent.addChild(part)
            }
        }

        func show(_ joints: NinjaPose.Joints, skirt skirtPath: CGPath, hood hoodPath: CGPath) {
            armB.path = .open(joints.armB)
            legB.path = .open(joints.legB)
            torso.path = .open([joints.hip, joints.chest])
            legA.path = .open(joints.legA)
            skirt.path = skirtPath
            hood.path = hoodPath
        }
    }

    private let figure: SKNode
    private let shade = PaperArt.groundShadow()
    private let cloakNode = SKShapeNode.area(Theme.cloak, edge: Theme.torn, width: 1.6)
    private let cloakFold = SKShapeNode.area(Theme.cloakFold)
    private let bodies: [Body]
    private let sash = SKShapeNode.stroke(Theme.cloak, width: 3)
    private let strap = SKShapeNode.stroke(Theme.tunic, width: 2)
    private let mask = SKShapeNode.area(Theme.torn)
    private let swordArm = SKShapeNode.stroke(Theme.ink, width: 5)
    private let handle = SKShapeNode.stroke(Theme.ink, width: 4.5)
    private let blade = SKShapeNode.area(Theme.blade, edge: Theme.ink, width: 1.7)
    private let guardNode = SKShapeNode.stroke(Theme.gold, width: 7)
    private let slash = SKShapeNode.area(Theme.torn)
    private let slashEdge = SKShapeNode.stroke(Theme.ink, width: 2)
    private let diveLines = SKShapeNode.stroke(Theme.ink.faded(0.4), width: 3)
    private var pose = NinjaPose.standing
    private var phase: CGFloat = 0
    private var cloak: [CGPoint] = []

    override init() {
        let figure = SKNode()
        self.figure = figure
        bodies = [Body(isRim: true, z: 2, parent: figure), Body(isRim: false, z: 3, parent: figure)]
        super.init()
        addChild(shade)
        addChild(figure)
        for (order, part) in [cloakNode, cloakFold].enumerated() {
            part.zPosition = 0.5 + CGFloat(order) * 0.1
            addChild(part)
        }
        for (order, part) in [diveLines, handle, blade, guardNode].enumerated() {
            part.zPosition = 1 + CGFloat(order) * 0.1
            figure.addChild(part)
        }
        for (order, part) in [sash, strap, mask, swordArm, slash, slashEdge].enumerated() {
            part.zPosition = 4 + CGFloat(order) * 0.1
            figure.addChild(part)
        }
        let path = CGMutablePath()
        for dx in [-9, 0, 9] as [CGFloat] { path.addLines(between: [pt(dx, 62), pt(dx, 94 - abs(dx) * 2)]) }
        diveLines.path = path
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("The ninja is created in code")
    }

    func reset(at position: CGPoint) {
        phase = 0
        pose = .standing
        cloak = Array(repeating: pt(position.x, position.y + 42), count: 5)
    }

    /// `place` lies between the last two steps, so movement is smooth at any frame rate.
    func show(_ player: PlayerController, at place: CGPoint, elapsed: CGFloat, clock: CGFloat) {
        let facing = CGFloat(player.facing)
        if player.isGrounded { phase += CGFloat(abs(player.vx)) * elapsed * 0.062 }
        pose.blend(to: .goal(for: player, phase: phase), by: 1 - exp(-elapsed * 26))

        var shown = pose
        let isStriking = player.action == .attacking
        let progress = CGFloat(player.attackTime / player.config.attack.duration)
        // The strike moves only the sword arm, so any movement goes on below it.
        if isStriking {
            shown.armA = 2.7 - 2.2 * min(1, progress * 2.2)
            shown.elbowA = 0.1
            shown.blade = shown.armA + 0.15
        }
        let joints = shown.joints(facing: facing)
        /// Points beside a joint, mirrored to the side the ninja faces.
        func near(_ joint: CGPoint, _ points: [(CGFloat, CGFloat)]) -> [CGPoint] {
            points.map { pt(joint.x + $0.0 * facing, joint.y + $0.1) }
        }
        figure.position = place
        let skirt = CGPath.closed(near(joints.hip, [(-7, 5), (7, 5), (10, -8), (2, -5), (-4, -11), (-10, -8)]))
        let hood = CGPath.closed(near(joints.head, [(-8, -8), (-11, 1), (-8, 8), (-1, 11.5), (6, 8), (12, 1.5), (6, 0), (5, -8)]))
        bodies.forEach { $0.show(joints, skirt: skirt, hood: hood) }
        sash.path = .open(near(joints.hip, [(-6, 4), (6, 5)]))
        strap.path = .open([joints.chest] + near(joints.hip, [(5, 6)]))
        mask.path = .closed(near(joints.head, [(3, -1.5), (8.5, -1), (7.5, -6), (3.5, -8)]))
        swordArm.path = .open(joints.armA)
        diveLines.isHidden = player.movement != .groundSlam

        showSword(hand: joints.armA[2], angle: shown.blade, facing: facing)
        showSlash(isStriking, progress, facing: facing)
        showCloak(
            from: pt(place.x + joints.chest.x - facing * 3, place.y + joints.chest.y + 2),
            player: player, elapsed: elapsed, clock: clock
        )
        showShade(player, at: place)
    }

    /// Always in sight: a light, slightly curved blade with a dark edge and a gold guard.
    private func showSword(hand: CGPoint, angle: CGFloat, facing: CGFloat) {
        func point(_ far: CGFloat, _ wide: CGFloat = 0) -> CGPoint {
            pt(hand.x + (sin(angle) * far + cos(angle) * wide) * facing, hand.y - cos(angle) * far + sin(angle) * wide)
        }
        handle.path = .open([point(-7), point(3)])
        guardNode.path = .open([point(3.4), point(4.2)])
        blade.path = .closed([point(4, 1.7), point(20, 0.6), point(36, -3.2), point(30, -3.6), point(18, -2.2), point(4, -1.7)])
    }

    private func showSlash(_ isStriking: Bool, _ progress: CGFloat, facing: CGFloat) {
        let hasTrail = isStriking && progress > 0.08 && progress < 0.85
        slash.isHidden = !hasTrail
        slashEdge.isHidden = !hasTrail
        guard hasTrail else { return }
        let end = min(1, progress * 2.4)
        let fade = min(1, max(0, 1 - (progress - 0.4) / 0.45))
        var outer: [CGPoint] = [], inner: [CGPoint] = []
        for step in 0...14 {
            let share = CGFloat(step) / 14
            let turn = 2.65 - 2.0 * share * end
            let thick = 17 * sin(share * .pi) * fade
            outer.append(pt(sin(turn) * 60 * facing, 34 - cos(turn) * 52))
            inner.append(pt(sin(turn) * (60 - thick) * facing, 34 - cos(turn) * (52 - thick)))
        }
        slash.path = .closed(outer + inner.reversed())
        slashEdge.path = .open(outer)
        slash.alpha = fade
        slashEdge.alpha = fade
    }

    /// A short cloak over the back shoulder. It trails behind and swings with every turn.
    private func showCloak(from shoulder: CGPoint, player: PlayerController, elapsed: CGFloat, clock: CGFloat) {
        guard !cloak.isEmpty else { return }
        let facing = CGFloat(player.facing)
        let drag = min(1, CGFloat(abs(player.vx) / player.config.run.speed))
        let lift = max(-1, min(1, CGFloat(player.vy) / 500))
        let share = 1 - pow(0.5, elapsed * 60)
        cloak[0] = shoulder
        for index in 1..<cloak.count {
            let wave = sin(clock * 9 + CGFloat(index)) * 0.5 * drag
            let goalX = cloak[index - 1].x - facing * (2.2 + 4 * drag)
            let goalY = cloak[index - 1].y - 5.5 + 3.6 * drag - lift * 3 + wave
            cloak[index].x += (goalX - cloak[index].x) * share
            cloak[index].y += (goalY - cloak[index].y) * share
        }
        cloakNode.path = cloth(from: 0, width: 1, facing: facing)
        cloakFold.path = cloth(from: 1, width: 0.35, facing: facing)
    }

    private func cloth(from first: Int, width: CGFloat, facing: CGFloat) -> CGPath {
        var one: [CGPoint] = [], two: [CGPoint] = []
        for index in first..<cloak.count {
            let before = cloak[max(0, index - 1)], after = cloak[min(cloak.count - 1, index + 1)]
            let length = max(0.001, hypot(after.x - before.x, after.y - before.y))
            let half = (4 + CGFloat(index) * 1.7) * width
            let side = pt(-(after.y - before.y) / length * half, (after.x - before.x) / length * half)
            // The hem is cut at a slant.
            let cut: CGFloat = index == cloak.count - 1 ? 5 : 0
            one.append(pt(cloak[index].x + side.x, cloak[index].y + side.y))
            two.append(pt(cloak[index].x - side.x + facing * cut, cloak[index].y - side.y + cut * 0.4))
        }
        return .closed(one + two.reversed())
    }

    private func showShade(_ player: PlayerController, at place: CGPoint) {
        let floor = player.level.solids
            .filter { place.x > $0.left && place.x < $0.right && $0.top <= place.y + 1 }
            .map(\.top).max()
        guard let floor, place.y - floor < 200 else {
            shade.isHidden = true
            return
        }
        shade.isHidden = false
        shade.position = pt(place.x, floor)
        shade.setScale(0.85 * (1 - (place.y - floor) / 260))
    }
}
