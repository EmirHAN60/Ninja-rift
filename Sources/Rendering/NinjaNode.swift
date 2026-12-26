import SpriteKit

/// The hooded ninja: a dark figure with a paper rim, a short cloak over one shoulder, a pale mask and a drawn sword.
/// The node stays at (0, 0) of the level and draws at the ninja's position.
final class NinjaNode: SKNode {
    /// One full copy of the body: the paper rim behind, the dark clothes in front.
    private struct Body {
        let armA, armB, legB, torso, legA, skirt, hood: SKShapeNode
        /// What sits on the hood: in the color of the body, and in the one of the cloak.
        let crest, crestCloth: SKShapeNode
        private let isRim: Bool

        init(isRim: Bool, z: CGFloat, parent: SKNode) {
            self.isRim = isRim
            // `wear` sets the colors.
            let color = UIColor.clear
            let extra: CGFloat = isRim ? 4 : 0
            armA = .stroke(color, width: 5 + extra)
            armB = .stroke(color, width: 5 + extra)
            legB = .stroke(color, width: 6.5 + extra)
            torso = .stroke(color, width: 12 + extra)
            legA = .stroke(color, width: 6.5 + extra)
            skirt = .area(color, edge: isRim ? color : nil, width: extra)
            hood = .area(color, edge: color, width: 1.5 + extra)
            crest = .area(color, edge: color, width: 1 + extra)
            crestCloth = .area(color, edge: color, width: 1 + extra)
            for (order, part) in [armA, armB, legB, torso, legA, skirt, hood, crest, crestCloth].enumerated() {
                part.zPosition = z + CGFloat(order) * 0.1
                parent.addChild(part)
            }
        }

        func wear(_ outfit: Outfit) {
            let color = isRim ? outfit.rim : outfit.body
            [armA, armB, legB, torso, legA].forEach { $0.strokeColor = color }
            skirt.fillColor = isRim ? color : outfit.tunic
            if isRim { skirt.strokeColor = color }
            [hood, crest].forEach {
                $0.fillColor = color
                $0.strokeColor = color
            }
            crestCloth.fillColor = isRim ? color : outfit.cloak
            crestCloth.strokeColor = crestCloth.fillColor
        }

        func show(_ joints: NinjaPose.Joints, skirt skirtPath: CGPath, hood hoodPath: CGPath) {
            armA.path = .open(joints.armA)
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
    private let steel = SKShapeNode.area(Theme.blade, edge: Theme.ink, width: 1.7)
    private let guardNode = SKShapeNode.stroke(Theme.gold, width: 7)
    /// The trail of the sword: a dark edge, the paper and a streak of color.
    private let slashParts = [Theme.ink, Theme.torn, Theme.red].map { SKShapeNode.area($0) }
    private let diveLines = SKShapeNode.stroke(Theme.ink.faded(0.4), width: 3)
    private var pose = NinjaPose.standing
    private var phase: CGFloat = 0
    private var cloak: [CGPoint] = []
    private var ghosts: [GhostNode] = []
    private var nextGhost = 0
    /// How far the dash has gone since the last afterimage.
    private var trail: CGFloat = 0
    private var lastJoints: NinjaPose.Joints?
    private var lastHood: CGPath?
    private var outfit = Outfit.all[0]
    private var blade = Blade.all[0]
    private var stageGhost: UIColor
    /// The jagged line along the slash of a lightning blade: a dark edge and a bright core.
    private let boltParts = [SKShapeNode.stroke(Theme.ink, width: 5), .stroke(Theme.torn, width: 2.2)]
    private static let hoodShape: [(CGFloat, CGFloat)] = [
        (-8, -8), (-11, 1), (-8, 8), (-1, 11.5), (6, 8), (12, 1.5), (6, 0), (5, -8)
    ]

    init(ghosts count: Int, color: UIColor) {
        let figure = SKNode()
        self.figure = figure
        stageGhost = color
        bodies = [Body(isRim: true, z: 2, parent: figure), Body(isRim: false, z: 3, parent: figure)]
        super.init()
        ghosts = (0..<count).map { _ in GhostNode(color: color) }
        ghosts.forEach(addChild)
        addChild(shade)
        addChild(figure)
        for (order, part) in [cloakNode, cloakFold].enumerated() {
            part.zPosition = 0.5 + CGFloat(order) * 0.1
            addChild(part)
        }
        for (order, part) in [diveLines, handle, steel, guardNode].enumerated() {
            part.zPosition = 1 + CGFloat(order) * 0.1
            figure.addChild(part)
        }
        for (order, part) in ([sash, strap, mask, swordArm] + slashParts + boltParts).enumerated() {
            part.zPosition = 4 + CGFloat(order) * 0.1
            figure.addChild(part)
        }
        let path = CGMutablePath()
        for dx in [-9, 0, 9] as [CGFloat] { path.addLines(between: [pt(dx, 62), pt(dx, 94 - abs(dx) * 2)]) }
        diveLines.path = path
        wear(outfit, blade)
    }

    /// Changes only the picture.
    func wear(_ outfit: Outfit, _ blade: Blade) {
        self.outfit = outfit
        self.blade = blade
        bodies.forEach { $0.wear(outfit) }
        cloakNode.fillColor = outfit.cloak
        cloakNode.strokeColor = outfit.rim
        cloakFold.fillColor = outfit.fold
        sash.strokeColor = outfit.cloak
        strap.strokeColor = outfit.tunic
        mask.fillColor = outfit.mask
        swordArm.strokeColor = outfit.body
        steel.fillColor = blade.steel
        steel.strokeColor = blade.edge
        guardNode.strokeColor = blade.grip
        slashParts[0].fillColor = blade.edge
        slashParts[1].fillColor = blade.light
        boltParts[0].strokeColor = blade.edge
        boltParts[1].strokeColor = blade.light
        ghosts.forEach { $0.color = blade.ghost ?? stageGhost }
    }

    /// Endless mode: the afterimages follow the light.
    func setGhost(_ color: UIColor) {
        stageGhost = color
        ghosts.forEach { $0.color = blade.ghost ?? color }
    }

    /// The parts of a crest in points around the head: in the color of the body, and in the one of the cloak.
    private var crestShapes: (body: [[(CGFloat, CGFloat)]], cloth: [[(CGFloat, CGFloat)]]) {
        switch outfit.crest {
        case .none: ([], [])
        case .topknot: ([[(-6, 9), (-11, 17), (-6, 20), (-1, 11)]], [[(-9, 5), (-19, 9), (-22, 4), (-10, 2)]])
        case .ears: ([[(-8, 8), (-9, 20), (-2, 11)], [(0, 11), (4, 21), (7, 8)]], [])
        case .moon: ([], [[(3, 9), (-5, 15), (-6, 24), (2, 17), (6, 16), (14, 20), (11, 12)]])
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("The ninja is created in code")
    }

    func reset(at position: CGPoint) {
        phase = 0
        pose = .standing
        ghosts.forEach { $0.hide() }
        cloak = Array(repeating: pt(position.x, position.y + 42), count: 5)
    }

    /// `place` lies between the last two steps, so movement is smooth at any frame rate.
    func show(_ player: PlayerController, at place: CGPoint, elapsed: CGFloat, clock: CGFloat) {
        let facing = CGFloat(player.facing)
        if player.isGrounded, player.ultimate == nil { phase += CGFloat(abs(player.vx)) * elapsed * 0.062 }
        pose.blend(to: .goal(for: player, phase: phase), by: 1 - exp(-elapsed * 26))

        var shown = pose
        let isStriking = player.action != .none
        let slash = player.config.attack.slashes[player.slash], swing = NinjaPose.swings[player.slash % NinjaPose.swings.count]
        let progress = CGFloat(player.attackTime / (slash.cut + slash.recovery))
        let swung = min(1, CGFloat(player.attackTime / (slash.cut * 0.75)))
        // The strike moves only the sword arm and the lean, so any movement goes on below it.
        if isStriking {
            shown.armA = swing.from + (swing.to - swing.from) * swung
            shown.elbowA = 0.1
            shown.blade = shown.armA + 0.15
            shown.lean += swing.lean * (1 - progress)
        }
        // The ultimate: the blade goes up behind the head and comes down in one stroke.
        if let time = player.ultimate {
            let isDrawn = time < player.config.ultimate.windup
            shown.armA = isDrawn ? 3.6 * CGFloat(min(1, time / 0.1)) : 0.6
            shown.elbowA = 0.1
            shown.blade = shown.armA + 0.15
            shown.lean += isDrawn ? -0.18 : 0.45
        }
        let joints = shown.joints(facing: facing)
        /// Points beside a joint, mirrored to the side the ninja faces.
        func near(_ joint: CGPoint, _ points: [(CGFloat, CGFloat)]) -> [CGPoint] {
            points.map { pt(joint.x + $0.0 * facing, joint.y + $0.1) }
        }
        figure.position = place
        let skirt = CGPath.closed(near(joints.hip, [(-7, 5), (7, 5), (10, -8), (2, -5), (-4, -11), (-10, -8)]))
        let hood = CGPath.closed(near(joints.head, Self.hoodShape))
        func crest(_ shapes: [[(CGFloat, CGFloat)]]) -> CGPath {
            let path = CGMutablePath()
            shapes.forEach { path.addPath(.closed(near(joints.head, $0))) }
            return path
        }
        let shapes = crestShapes, crestPath = crest(shapes.body), clothPath = crest(shapes.cloth)
        for body in bodies {
            body.show(joints, skirt: skirt, hood: hood)
            body.crest.path = crestPath
            body.crestCloth.path = clothPath
        }
        sash.path = .open(near(joints.hip, [(-6, 4), (6, 5)]))
        strap.path = .open([joints.chest] + near(joints.hip, [(5, 6)]))
        mask.path = .closed(near(joints.head, [(3, -1.5), (8.5, -1), (7.5, -6), (3.5, -8)]))
        swordArm.path = .open(joints.armA)
        diveLines.isHidden = player.movement != .groundSlam

        showSword(hand: joints.armA[2], angle: shown.blade, facing: facing)
        slashParts[2].fillColor = player.slash == 3 ? blade.last : blade.streak
        showSlash(isStriking && player.ultimate == nil && (player.movement != .dash || player.isPassing), swing, swung, progress, facing: facing)
        lastJoints = joints
        lastHood = hood
        ghosts.forEach { $0.fade(elapsed, life: CGFloat(player.config.dash.trailLife)) }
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
        steel.path = .closed([point(4, 1.7), point(20, 0.6), point(36, -3.2), point(30, -3.6), point(18, -2.2), point(4, -1.7)])
    }

    private func showSlash(_ isStriking: Bool, _ swing: NinjaPose.Swing, _ swung: CGFloat, _ progress: CGFloat, facing: CGFloat) {
        let hasTrail = isStriking && swung > 0.15 && progress < 0.9
        slashParts.forEach { $0.isHidden = !hasTrail }
        boltParts.forEach { $0.isHidden = !hasTrail || blade.spark != .bolt }
        guard hasTrail else { return }
        let fade = min(1, max(0, (0.9 - progress) / 0.4))
        /// A crescent with two sharp ends, thickest close behind the sword. `outside` and `inside` are shares of its thickness.
        func crescent(_ outside: CGFloat, _ inside: CGFloat) -> CGPath {
            var outer: [CGPoint] = [], inner: [CGPoint] = []
            for step in 0...28 {
                let share = CGFloat(step) / 28
                let turn = swing.from + (swing.to - swing.from) * share * swung
                let thick = swing.thick * sin(.pi * pow(share, 1.7)) * fade
                for (far, isOuter) in [(thick * outside, true), (-thick * inside, false)] {
                    let place = pt(sin(turn) * (swing.wide + far) * facing, 34 - cos(turn) * (swing.tall + far))
                    if isOuter { outer.append(place) } else { inner.append(place) }
                }
            }
            return .closed(outer + inner.reversed())
        }
        for (part, (outside, inside)) in zip(slashParts, [(0.16, 1.1), (0, 1), (-0.62, 0.86)] as [(CGFloat, CGFloat)]) {
            part.path = crescent(outside, inside)
            part.alpha = fade
        }
        guard blade.spark == .bolt else { return }
        let bolt = CGPath.open((0..<9).map { step in
            let turn = swing.from + (swing.to - swing.from) * CGFloat(step) / 8 * swung, far: CGFloat = step % 2 == 0 ? -3 : 9
            return pt(sin(turn) * (swing.wide + far) * facing, 34 - cos(turn) * (swing.tall + far))
        })
        for part in boltParts {
            part.path = bolt
            part.alpha = fade
        }
    }

    /// The whole body as one shape, so no part of an afterimage darkens another.
    private static func outline(of joints: NinjaPose.Joints, hood: CGPath) -> CGPath {
        let parts: [(CGFloat, [CGPoint])] = [
            (6.5, joints.legA), (6.5, joints.legB), (5, joints.armA), (5, joints.armB), (12, [joints.hip, joints.chest])
        ]
        return parts.reduce(hood) { whole, part in
            whole.union(CGPath.open(part.1).copy(strokingWithWidth: part.0, lineCap: .round, lineJoin: .round, miterLimit: 1))
        }
    }

    /// Ink afterimages lie on the path the dash really took: one every few points between the last place and this one.
    /// The scene calls this for every step of the rules, so the frame rate changes nothing.
    func leaveTrail(_ player: PlayerController, from last: CGPoint, wasDashing: Bool) {
        let isDashing = player.movement == .dash, spacing = CGFloat(player.config.dash.trailSpacing)
        if isDashing, !wasDashing { trail = spacing }
        let way = pt(CGFloat(player.x) - last.x, CGFloat(player.y) - last.y), moved = hypot(way.x, way.y)
        // A fall puts the ninja back at a lantern. That is not a path.
        guard isDashing || wasDashing, moved > 0, !player.events.contains(where: { $0.kind == .returned }), !ghosts.isEmpty, let joints = lastJoints, let hood = lastHood else { return }
        var at = spacing - trail
        let outline = at <= moved ? Self.outline(of: joints, hood: hood) : nil
        while at <= moved {
            ghosts[nextGhost].show(outline, at: pt(last.x + way.x * at / moved, last.y + way.y * at / moved))
            nextGhost = (nextGhost + 1) % ghosts.count
            at += spacing
        }
        trail = moved - (at - spacing)
    }

    /// The shop: afterimages behind a ninja that stands still.
    func showSampleTrail(at place: CGPoint) {
        guard let joints = lastJoints, let hood = lastHood else { return }
        let outline = Self.outline(of: joints, hood: hood)
        for step in 1...min(5, ghosts.count) {
            ghosts[ghosts.count - step].show(outline, at: pt(place.x - 24 * CGFloat(step), place.y), age: CGFloat(step - 1) * 0.03)
        }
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
            // Cloth does not stretch: at dash speed it streams behind instead of turning into a long bar.
            let dx = cloak[index].x - cloak[index - 1].x, dy = cloak[index].y - cloak[index - 1].y, far = hypot(dx, dy)
            if far > 10 { cloak[index] = pt(cloak[index - 1].x + dx * 10 / far, cloak[index - 1].y + dy * 10 / far) }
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

/// One paper cut-out of the ninja on the path of a dash. The newest is the clearest, the older ones dissolve.
private final class GhostNode: SKNode {
    private static let strength: CGFloat = 0.5
    private let shape: SKShapeNode
    private var age: CGFloat = 0
    var color: UIColor {
        get { shape.fillColor }
        set { shape.fillColor = newValue }
    }

    init(color: UIColor) {
        shape = .area(color)
        super.init()
        addChild(shape)
        hide()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func hide() {
        isHidden = true
    }

    func show(_ outline: CGPath?, at place: CGPoint, age: CGFloat = 0) {
        shape.path = outline
        position = place
        self.age = age
        alpha = Self.strength
        isHidden = false
    }

    func fade(_ elapsed: CGFloat, life: CGFloat) {
        guard !isHidden else { return }
        age += elapsed
        alpha = Self.strength * pow(max(0, 1 - age / life), 1.5)
        if age >= life { isHidden = true }
    }
}
