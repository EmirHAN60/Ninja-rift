import SpriteKit

/// The ninja: an ink silhouette with a paper rim, a scarf, and a blade that swings on top of any movement.
/// The node stays at (0, 0) of the level and draws at the ninja's position.
final class NinjaNode: SKNode {
    /// One full copy of the body: the paper rim behind, the ink in front.
    private struct Body {
        let armB, legB, torso, legA, head, armA: SKShapeNode

        init(color: UIColor, extra: CGFloat, z: CGFloat, parent: SKNode) {
            armB = .stroke(color, width: 5 + extra)
            legB = .stroke(color, width: 6.5 + extra)
            torso = .stroke(color, width: 12 + extra)
            legA = .stroke(color, width: 6.5 + extra)
            head = .area(color)
            head.path = CGPath(ellipseIn: CGRect(x: -7.5, y: -7.5, width: 15, height: 15).insetBy(dx: -extra / 2, dy: -extra / 2), transform: nil)
            armA = .stroke(color, width: 5 + extra)
            for (order, part) in [armB, legB, torso, legA, head, armA].enumerated() {
                part.zPosition = z + CGFloat(order) * 0.1
                parent.addChild(part)
            }
        }

        func show(_ joints: NinjaPose.Joints) {
            armB.path = .open(joints.armB)
            legB.path = .open(joints.legB)
            torso.path = .open([joints.hip, joints.chest])
            legA.path = .open(joints.legA)
            head.position = joints.head
            armA.path = .open(joints.armA)
        }
    }

    private let figure: SKNode
    private let shade = PaperArt.groundShadow()
    private let scarfNode = SKShapeNode.area(Theme.red)
    private let eyes = SKShapeNode.stroke(Theme.torn, width: 2.6)
    private let band = SKShapeNode.stroke(Theme.red, width: 2.4)
    private let blade = SKShapeNode.stroke(Theme.blade, width: 2.8)
    private let slash = SKShapeNode.area(Theme.torn)
    private let slashEdge = SKShapeNode.stroke(Theme.ink, width: 2)
    private let diveLines = SKShapeNode.stroke(Theme.ink.faded(0.4), width: 3)
    private let bodies: [Body]
    private var pose = NinjaPose.standing
    private var phase: CGFloat = 0
    private var scarf: [CGPoint] = []

    override init() {
        let figure = SKNode()
        self.figure = figure
        bodies = [
            Body(color: Theme.torn, extra: 3.2, z: 1, parent: figure),
            Body(color: Theme.ink, extra: 0, z: 2, parent: figure)
        ]
        super.init()
        shade.zPosition = 0
        scarfNode.zPosition = 0.5
        diveLines.zPosition = 0.4
        addChild(shade)
        addChild(scarfNode)
        addChild(figure)
        for (order, part) in [eyes, band, blade, slash, slashEdge, diveLines].enumerated() {
            if part !== diveLines { part.zPosition = 3 + CGFloat(order) * 0.1 }
            figure.addChild(part)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("The ninja is created in code")
    }

    func reset(at position: CGPoint) {
        phase = 0
        scarf = Array(repeating: pt(position.x, position.y + 42), count: 7)
    }

    /// `position` lies between the last two steps, so movement is smooth at any frame rate.
    func show(_ player: PlayerController, at place: CGPoint, elapsed: CGFloat, clock: CGFloat) {
        let facing = CGFloat(player.facing)
        if player.isGrounded { phase += CGFloat(abs(player.vx)) * elapsed * 0.062 }
        pose.blend(to: .goal(for: player, phase: phase), by: 1 - exp(-elapsed * 26))

        var shown = pose
        let isStriking = player.action == .attacking
        let progress = CGFloat(player.attackTime / player.config.attack.duration)
        // The strike moves only the front arm, so any movement goes on below it.
        if isStriking {
            shown.armA = 2.7 - 2.2 * min(1, progress * 2.2)
            shown.elbowA = 0.1
        }
        let joints = shown.joints(facing: facing)
        figure.position = place
        bodies.forEach { $0.show(joints) }

        let head = joints.head
        eyes.path = .open([pt(head.x + facing * 1.5, head.y + 0.5), pt(head.x + facing * 6, head.y + 0.5)])
        band.path = .open([pt(head.x - facing * 7, head.y + 4), pt(head.x + facing * 6.5, head.y + 4)])
        diveLines.isHidden = player.movement != .groundSlam
        if !diveLines.isHidden, diveLines.path == nil {
            let path = CGMutablePath()
            for dx in [-9, 0, 9] as [CGFloat] { path.addLines(between: [pt(dx, 60), pt(dx, 92 - abs(dx) * 2)]) }
            diveLines.path = path
        }
        showBlade(isStriking, progress, hand: joints.armA[2], swing: shown.armA + 0.15, facing: facing)
        showScarf(from: pt(place.x + joints.chest.x - facing * 2, place.y + joints.chest.y + 3), facing: facing, elapsed: elapsed, clock: clock)
        showShade(player, at: place)
    }

    private func showBlade(_ isStriking: Bool, _ progress: CGFloat, hand: CGPoint, swing: CGFloat, facing: CGFloat) {
        blade.isHidden = !isStriking
        let hasTrail = isStriking && progress > 0.08 && progress < 0.85
        slash.isHidden = !hasTrail
        slashEdge.isHidden = !hasTrail
        if isStriking {
            blade.path = .open([hand, pt(hand.x + sin(swing) * 30 * facing, hand.y - cos(swing) * 30)])
        }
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

    private func showScarf(from neck: CGPoint, facing: CGFloat, elapsed: CGFloat, clock: CGFloat) {
        guard !scarf.isEmpty else { return }
        scarf[0] = neck
        let share = 1 - pow(0.55, elapsed * 60)
        for index in 1..<scarf.count {
            let goal = pt(
                scarf[index - 1].x - facing * 6,
                scarf[index - 1].y + 0.6 - sin(clock * 11 + CGFloat(index)) * 1.3
            )
            scarf[index].x += (goal.x - scarf[index].x) * share
            scarf[index].y += (goal.y - scarf[index].y) * share
        }
        let upper = scarf.enumerated().map { pt($1.x, $1.y + 3.4 - CGFloat($0) * 0.25) }
        let lower = scarf.enumerated().map { pt($1.x, $1.y - 3.4 + CGFloat($0) * 0.1) }
        scarfNode.path = .closed(upper + lower.reversed())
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
