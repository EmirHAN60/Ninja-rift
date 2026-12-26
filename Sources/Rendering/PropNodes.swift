import SpriteKit

/// The straw target. Its head flies off when it is cut.
final class TargetNode: SKNode {
    private let head = PaperArt.targetHead()
    private var cutAge: CGFloat?

    init(at spot: LevelLayout.Spot) {
        super.init()
        position = CGPoint(x: spot.x, y: spot.y)
        let post = PaperArt.targetPost()
        head.zPosition = 1
        let shade = PaperArt.groundShadow()
        shade.zPosition = -0.5
        [shade, post, head].forEach(addChild)
        reset()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        cutAge = nil
        head.position = pt(0, 38)
        head.zRotation = 0
        head.alpha = 1
    }

    func cut() { cutAge = 0 }

    func update(_ elapsed: CGFloat) {
        guard var age = cutAge else { return }
        age += elapsed
        cutAge = age
        head.position = pt(age * 90, 38 - age * age * 420 + age * 60)
        head.zRotation = -age * 4
        head.alpha = max(0, 1 - age * 1.5)
    }
}

/// A guard. It grows out of the tear while it steps forward, and a cut makes its two halves slide apart.
class EnemyNode: SKNode {
    private let halves = PaperArt.enemyHalves()
    private var role: EnemyRole
    private var dress: PaperArt.EnemyDress?
    /// Only in Endless mode.
    private let hunt: HuntNode?
    /// A walking guard rocks from foot to foot like a paper puppet.
    private var stride: CGFloat = 0
    private let shade = PaperArt.groundShadow()
    fileprivate let figure = SKNode()
    fileprivate let glow = SKShapeNode.area(Theme.red)
    fileprivate let mark = PaperArt.warning()
    fileprivate let arc = SKShapeNode.area(Theme.red)
    private var cutAge: CGFloat = 0

    init(at spot: LevelLayout.EnemySpot, hunts: Bool = false) {
        role = spot.role
        hunt = hunts ? HuntNode() : nil
        super.init()
        position = CGPoint(x: spot.x, y: spot.y)
        shade.zPosition = -0.5
        addChild(shade)
        addChild(figure)
        halves.forEach(figure.addChild)
        glow.path = CGPath(ellipseIn: CGRect(x: -58, y: -16, width: 116, height: 120), transform: nil)
        glow.zPosition = 1
        mark.position = pt(0, 128)
        mark.zPosition = 2
        arc.zPosition = 2
        [glow, mark, arc].forEach(addChild)
        if let hunt { addChild(hunt) }
        reset()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        cutAge = 0
        isHidden = true
    }

    /// Endless mode uses its guards again, in another place and often with another weapon.
    func become(_ enemy: Enemy) {
        role = enemy.role
        position = pt(enemy.x, enemy.y)
        reset()
    }

    func update(_ enemy: Enemy, times: GameConfig.Entrance, elapsed: CGFloat) {
        let state = enemy.phase
        isHidden = state.rawValue < EnemyState.step.rawValue || (state == .cut && cutAge >= 0.7)
        guard !isHidden else { return }
        let plates = GameConfig.standard.plates(of: enemy)
        wear(PaperArt.EnemyDress(
            role: role, isTorn: role == .shield && enemy.hits < 2, plates: plates,
            accent: hunt == nil ? nil : StageTone.rift[StageTone.riftIndex(enemy.theme)].accent
        ))
        position = pt(enemy.x, enemy.y)
        if state == .cut { cutAge += elapsed }
        let facing = CGFloat(enemy.facing)
        let share = state == .step ? min(1, CGFloat(enemy.time / times.step)) : 1
        // Phase 4: out of the dark and forwards. The shadow is full when the step is complete.
        let size = 0.72 + 0.28 * share
        figure.xScale = -facing * size
        figure.yScale = size
        figure.position = pt(-facing * 12 * (1 - share), 9 * (1 - share))
        figure.alpha = min(1, share * 3)
        shade.isHidden = state == .cut || (hunt != nil && enemy.move == .air)
        shade.setScale(max(0.01, 1.7 * share))
        for (half, way) in zip(halves, [1, -1] as [CGFloat]) {
            half.position = pt(way * facing * cutAge * 46, way * cutAge * 34)
            half.alpha = max(0, 1 - cutAge / 0.7)
        }
        showMove(enemy, facing: facing)
        if let hunt {
            hunt.show(enemy, plates: share == 1 && state != .cut ? plates : nil)
            mark.position.y = enemy.hits > 1 ? 144 : 128
            lean(enemy, facing: facing)
        }
        guard enemy.walk != 0 else { return }
        // A guard who runs takes faster steps.
        stride += elapsed * (11 + max(0, CGFloat(abs(enemy.walk)) - 62) * 0.06)
        let step = sin(stride + CGFloat(enemy.home))
        figure.zRotation += step * 0.045
        figure.position.y += abs(step) * 3
    }

    /// Into the run, the charge and the leap, and low before the leap.
    private func lean(_ enemy: Enemy, facing: CGFloat) {
        let runs = abs(enemy.walk) > 75 && enemy.walk * enemy.facing > 0
        switch enemy.move {
        case .rush: figure.zRotation -= facing * 0.24
        case .air: figure.zRotation -= facing * 0.12
        case .crouch: figure.yScale *= 1 - 0.2 * min(1, CGFloat(enemy.moveTime) / 0.15)
        default: if runs { figure.zRotation -= facing * 0.1 }
        }
    }

    private func wear(_ dress: PaperArt.EnemyDress) {
        guard self.dress != dress else { return }
        self.dress = dress
        for (half, texture) in zip(halves, PaperArt.enemyTextures(dress)) { half.texture = texture }
    }

    /// The warning: the enemy leans back and a red mark appears. The strike: it lunges forwards.
    /// A spear thrusts in a straight line, and an archer keeps still.
    fileprivate func showMove(_ enemy: Enemy, facing: CGFloat) {
        let isWarning = enemy.move == .windup, isStriking = enemy.move == .strike
        let time = CGFloat(enemy.moveTime)
        glow.isHidden = !isWarning
        mark.isHidden = !isWarning
        arc.isHidden = !isStriking || role == .archer
        figure.zRotation = 0
        if isWarning {
            let share = min(1, time / 0.15)
            figure.zRotation = role == .sword || role == .shield ? facing * 0.13 * share : 0
            figure.position.x = -facing * 7 * share
            glow.alpha = 0.16 + 0.14 * (0.5 + 0.5 * sin(time * 22))
        } else if isStriking, role == .spear {
            figure.position.x = facing * 34
            let reach = CGFloat(GameConfig.standard.rules(for: .spear).strikeReach)
            arc.path = .closed([pt(facing * 30, 52), pt(facing * reach, 45), pt(facing * 30, 36)])
        } else if isStriking, role != .archer {
            figure.zRotation = -facing * 0.16
            figure.position.x = facing * 16
            var outer: [CGPoint] = [], inner: [CGPoint] = []
            for step in 0...12 {
                let share = CGFloat(step) / 12, turn = 2.4 - 1.9 * share, thick = 16 * sin(share * .pi)
                outer.append(pt(facing * (8 + sin(turn) * 66), 42 - cos(turn) * 50))
                inner.append(pt(facing * (8 + sin(turn) * (66 - thick)), 42 - cos(turn) * (50 - thick)))
            }
            arc.path = .closed(outer + inner.reversed())
        }
    }
}

/// What a hunting guard is about to do: arrows on the floor along the way of a charge, and a ring where a leap will end.
/// Diamonds over its head count the hits it still takes.
private final class HuntNode: SKNode {
    /// Red for the last hit, paper for a shield and steel for every plate.
    private static let marks = [Theme.red, Theme.torn, UIColor(hex: 0xC3CCD5)].map(PaperArt.hitMark)

    private let rules = GameConfig.standard.hunt
    private let lane = SKShapeNode.area(Theme.red)
    private let chevronRims = SKShapeNode.stroke(Theme.torn, width: 8)
    private let chevrons = SKShapeNode.stroke(Theme.red, width: 4.5)
    private let streaks = SKShapeNode.stroke(Theme.torn, width: 3)
    private let ring = SKShapeNode.area(Theme.red.faded(0.4), edge: Theme.red, width: 2.5)
    private let hits = (0..<3).map { _ in SKSpriteNode(texture: HuntNode.marks[0]) }

    override init() {
        super.init()
        lane.alpha = 0.35
        ring.path = CGPath(ellipseIn: CGRect(x: -34, y: -10, width: 68, height: 16), transform: nil)
        for (order, node) in [lane, chevronRims, chevrons, streaks, ring].enumerated() {
            node.zPosition = -0.4 + CGFloat(order) * 0.05
            addChild(node)
        }
        for hit in hits {
            hit.zPosition = 1.5
            addChild(hit)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    /// `plates` is nil while the guard is not whole: before its entrance ends and after the last cut.
    func show(_ enemy: Enemy, plates: Int?) {
        let isAlive = plates != nil, time = CGFloat(enemy.moveTime), facing = CGFloat(enemy.facing)
        showWay(isAlive && enemy.move == .windup && enemy.isRushing, facing: facing, share: min(1, time / 0.35))
        streaks.isHidden = !isAlive || enemy.move != .rush
        if !streaks.isHidden {
            let path = CGMutablePath()
            for (y, long) in [(18, 46), (42, 74), (66, 54)] as [(CGFloat, CGFloat)] {
                path.addLines(between: [pt(-facing * 26, y), pt(-facing * (26 + long), y)])
            }
            streaks.path = path
        }
        ring.isHidden = !isAlive || !enemy.isLeaping
        ring.position = pt(enemy.leapTo - enemy.x, enemy.leapToFloor - enemy.y)
        ring.alpha = 0.8 + 0.2 * sin(time * 22)
        for (index, hit) in hits.enumerated() {
            hit.isHidden = !isAlive || enemy.hits < 2 || index >= enemy.hits
            guard !hit.isHidden else { continue }
            hit.position = pt((CGFloat(index) - CGFloat(enemy.hits - 1) / 2) * 18, 118)
            hit.texture = Self.marks[index == 0 ? 0 : index >= enemy.hits - (plates ?? 0) ? 2 : 1]
        }
    }

    private func showWay(_ isWarning: Bool, facing: CGFloat, share: CGFloat) {
        [lane, chevronRims, chevrons].forEach { $0.isHidden = !isWarning }
        guard isWarning else { return }
        let long = CGFloat(rules.rush.speed * rules.rush.time + rules.rush.reach) * share, path = CGMutablePath()
        lane.path = .closed([pt(0, 4), pt(facing * long, 4), pt(facing * long, -7), pt(0, -7)])
        for far in stride(from: 40, to: long, by: 44) {
            path.addLines(between: [pt(facing * (far - 9), 20), pt(facing * (far + 4), 11), pt(facing * (far - 9), 2)])
        }
        chevrons.path = path
        chevronRims.path = path
    }
}

/// The Oni. Every warning also shows on the floor where the attack will hit, and a golden glow shows when it can be hurt.
final class OniNode: EnemyNode {
    private let config = GameConfig.standard
    private let ring = SKShapeNode.stroke(Theme.gold, width: 4)
    /// Where a sweep or a landing will hit.
    private let area = SKShapeNode.area(Theme.red.faded(0.5), edge: Theme.red, width: 2.5)
    private let chevronRims = SKShapeNode.stroke(Theme.torn, width: 9)
    private let chevrons = SKShapeNode.stroke(Theme.red, width: 5)
    private let homeX: CGFloat

    init(at spot: LevelLayout.EnemySpot) {
        homeX = CGFloat(spot.x)
        super.init(at: spot)
        let circle = CGPath(ellipseIn: CGRect(x: -74, y: -20, width: 148, height: 152), transform: nil)
        glow.path = circle
        ring.path = circle
        // The glow lies behind the Oni.
        glow.zPosition = -0.4
        for (node, order) in [(ring, -0.3), (area, -0.2), (chevronRims, 1.8), (chevrons, 1.9)] as [(SKShapeNode, CGFloat)] {
            node.zPosition = order
            node.isHidden = true
            addChild(node)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    override func reset() {
        super.reset()
        position.x = homeX
    }

    fileprivate override func showMove(_ enemy: Enemy, facing: CGFloat) {
        let rules = config.oni, part = config.part(of: enemy), time = CGFloat(enemy.moveTime)
        let isLeap = enemy.attack == .leap, isWarning = enemy.move == .windup
        let share = isWarning ? min(1, time / 0.2) : 0, beat = 0.5 + 0.5 * sin(time * 22)
        let rise = CGFloat(config.height(of: enemy))
        position.x = CGFloat(enemy.x)

        var turn: CGFloat = 0, push: CGFloat = 0, low: CGFloat = 1
        switch enemy.move {
        case .windup:
            turn = (enemy.attack == .sweep ? 0.16 : isLeap ? -0.05 : 0.24) * share
            push = -9 * share
            low = isLeap ? 1 - 0.16 * share : 1
        case .strike:
            turn = isLeap ? 0 : -0.22
            push = isLeap ? 0 : 20
            low = isLeap ? 0.88 : 1
        case .open:
            turn = -0.12
            low = 0.94 + 0.015 * sin(time * 9)
        case .roar:
            push = UIAccessibility.isReduceMotionEnabled ? 0 : 3 * sin(time * 70)
            low = 1.05
        case .rest, .air, .crouch, .rush:
            break
        }
        figure.zRotation = facing * turn
        figure.position = pt(figure.position.x + facing * push, figure.position.y + rise)
        figure.yScale *= low
        mark.isHidden = !isWarning
        mark.position = pt(0, 146)

        let left = enemy.move == .open ? max(0, min(1, (CGFloat(rules.open[part]) - time) / 0.25)) : 0
        ring.isHidden = left == 0
        glow.isHidden = left == 0 && enemy.move != .roar
        glow.fillColor = left > 0 ? Theme.gold : Theme.red
        glow.alpha = left > 0 ? 0.5 * left : 0.3 + 0.3 * beat

        area.isHidden = !(isWarning && enemy.attack == .sweep) && !(isLeap && (isWarning || enemy.move == .air))
        area.alpha = 0.6 + 0.4 * beat
        if !area.isHidden {
            if isLeap {
                let reach = CGFloat(rules.leap.reach), middle = CGFloat(enemy.leapTo - enemy.x)
                area.path = CGPath(ellipseIn: CGRect(x: middle - reach, y: -11, width: reach * 2, height: 18), transform: nil)
            } else {
                let end = facing * CGFloat(rules.sweep.reach)
                area.path = .closed([pt(0, 5), pt(end, 5), pt(end, -8), pt(0, -8)])
            }
        }
        showChevrons(isWarning && enemy.attack == .wave ? (part == 2 ? [-1, 1] : [facing]) : [], beat: beat)
        showSweep(enemy.move == .strike && enemy.attack == .sweep, facing: facing)
    }

    /// The way the waves will run.
    private func showChevrons(_ ways: [CGFloat], beat: CGFloat) {
        chevrons.isHidden = ways.isEmpty
        chevronRims.isHidden = ways.isEmpty
        guard !ways.isEmpty else { return }
        let path = CGMutablePath()
        for way in ways {
            for step in 0..<4 {
                let x = way * (56 + CGFloat(step) * 34 + 12 * beat)
                path.addLines(between: [pt(x - way * 8, 24), pt(x + way * 5, 13), pt(x - way * 8, 2)])
            }
        }
        chevrons.path = path
        chevronRims.path = path
    }

    private func showSweep(_ isStriking: Bool, facing: CGFloat) {
        arc.isHidden = !isStriking
        guard isStriking else { return }
        let reach = CGFloat(config.oni.sweep.reach)
        var outer: [CGPoint] = [], inner: [CGPoint] = []
        for step in 0...14 {
            let share = CGFloat(step) / 14, turn = .pi - 2.5 * share, thick = 22 * sin(share * .pi)
            outer.append(pt(facing * sin(turn) * reach, 30 + cos(turn) * 34))
            inner.append(pt(facing * sin(turn) * (reach - thick), 30 + cos(turn) * (34 - thick * 0.6)))
        }
        arc.path = .closed(outer + inner.reversed())
    }
}

/// The first three phases of the entrance: the tip of a blade comes through the paper, cuts a slit from top to bottom,
/// and the cut edges curl outwards. The tear closes once the enemy stands.
final class TearNode: SKNode {
    private static let top: CGFloat = 122
    private static let bottom: CGFloat = 4
    private static let closeTime: CGFloat = 0.5

    private let glow = SKShapeNode.area(Theme.red)
    private let layers = [(4.5, Theme.red), (2.5, Theme.torn), (0, Theme.ink)].map { extra, color in
        (extra: CGFloat(extra), node: SKShapeNode.area(color))
    }
    private let eyes = SKShapeNode.area(Theme.gold)
    private let curls = (0..<2).map { _ in
        (shade: SKShapeNode.area(Theme.shadow.faded(0.3)), paper: SKShapeNode.area(Theme.torn), edge: SKShapeNode.stroke(Theme.paperEdge, width: 1.2))
    }
    private let tip = SKShapeNode.area(Theme.blade, edge: Theme.ink, width: 1.6)
    private var age: CGFloat = 0
    private var closing: CGFloat = 0

    init(at spot: LevelLayout.EnemySpot) {
        super.init()
        position = CGPoint(x: spot.x, y: spot.y)
        addChild(glow)
        for (order, layer) in layers.enumerated() {
            layer.node.zPosition = CGFloat(order + 1)
            addChild(layer.node)
        }
        let path = CGMutablePath()
        for dx in [-6, 5] as [CGFloat] { path.addEllipse(in: CGRect(x: dx - 3.4, y: 70, width: 6.8, height: 4)) }
        eyes.path = path
        eyes.zPosition = 4
        addChild(eyes)
        for curl in curls {
            for (order, node) in [curl.shade, curl.paper, curl.edge].enumerated() {
                node.zPosition = 5 + CGFloat(order) * 0.1
                addChild(node)
            }
        }
        tip.zPosition = 6
        addChild(tip)
        reset()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        age = 0
        closing = 0
        isHidden = true
    }

    /// Endless mode: the paper opens at another place.
    func open(at place: CGPoint) {
        position = place
        reset()
    }

    func update(_ enemy: Enemy, times: GameConfig.Entrance, elapsed: CGFloat) {
        let state = enemy.phase
        guard state != .hidden, closing < 1 else { return }
        age += elapsed
        if state == .standing || state == .cut { closing += elapsed / Self.closeTime }
        isHidden = closing >= 1
        guard !isHidden else { return }

        /// How far a phase is, from 0 to 1.
        func share(_ phase: EnemyState, _ time: Double) -> CGFloat {
            if state.rawValue > phase.rawValue { return 1 }
            return state == phase ? min(1, CGFloat(enemy.time / time)) : 0
        }
        let blade = share(.blade, times.blade), slit = share(.slit, times.slit), curl = share(.curl, times.curl)
        let open = 1 - closing
        let height = 14 * blade + (Self.top - Self.bottom - 14) * slit
        let edges = edgeLines(half: (3 * blade + 25 * curl) * open, height: height)
        for layer in layers { layer.node.path = .closed(grown(edges, by: layer.extra)) }

        let glowHalf = pt(34 + 34 * curl, 84 * max(0.4 * blade, slit))
        glow.path = CGPath(ellipseIn: CGRect(x: -glowHalf.x, y: 62 - glowHalf.y, width: glowHalf.x * 2, height: glowHalf.y * 2), transform: nil)
        glow.alpha = (0.14 + 0.14 * (0.5 + 0.5 * sin(age * 14))) * open
        eyes.isHidden = state != .curl || curl < 0.5
        showCurls(edges, amount: curl, open: open)
        showTip(state, blade: blade, tipY: Self.top - height + 4, side: CGFloat(-enemy.facing))
    }

    private func edgeLines(half: CGFloat, height: CGFloat) -> (left: [CGPoint], right: [CGPoint]) {
        var random = PaperRandom(seed: 9)
        func line(_ way: CGFloat) -> [CGPoint] {
            (0...14).map { step in
                let share = CGFloat(step) / 14, bulge = sin(share * .pi)
                let jag = (step % 2 == 0 ? -1.2 : 1.6) * bulge
                let x = way * (half * bulge + jag) + sin(share * 5) * 3 + random.next() - 0.5
                return pt(x, Self.top - share * height)
            }
        }
        let left = line(-1)
        return (left, line(1))
    }

    private func grown(_ edges: (left: [CGPoint], right: [CGPoint]), by extra: CGFloat) -> [CGPoint] {
        func moved(_ line: [CGPoint], _ way: CGFloat) -> [CGPoint] {
            line.enumerated().map { pt($1.x + way * extra, $1.y - (CGFloat($0) / 14 - 0.5) * extra) }
        }
        return moved(edges.left, -1) + moved(edges.right, 1).reversed()
    }

    /// The cut paper rolls outwards on both sides.
    private func showCurls(_ edges: (left: [CGPoint], right: [CGPoint]), amount: CGFloat, open: CGFloat) {
        for (curl, (way, line)) in zip(curls, [(-1, edges.left), (1, edges.right)] as [(CGFloat, [CGPoint])]) {
            [curl.shade, curl.paper, curl.edge].forEach { $0.isHidden = amount == 0 }
            guard amount > 0 else { continue }
            let inner = Array(line[1..<14])
            let outer = inner.enumerated().map { index, point in
                let bulge = sin(CGFloat(index + 1) / 14 * .pi) * (1 + 0.25 * sin(CGFloat(index) * 1.9))
                return pt(point.x + way * 15 * amount * open * bulge, point.y + 3 * amount)
            }
            curl.shade.path = .closed(inner.map { pt($0.x + way * 3, $0.y - 4) } + outer.map { pt($0.x + way * 4, $0.y - 5) }.reversed())
            curl.paper.path = .closed(inner + outer.reversed())
            curl.edge.path = .open(inner)
        }
    }

    /// The blade comes through first and then cuts the slit on its way down.
    private func showTip(_ state: EnemyState, blade: CGFloat, tipY: CGFloat, side: CGFloat) {
        tip.isHidden = state != .blade && state != .slit
        guard !tip.isHidden else { return }
        let out = 30 * blade
        tip.path = .closed([
            pt(-3, tipY + 5), pt(-side * out * 0.7, tipY + 1.5), pt(-side * out, tipY - 6),
            pt(-side * out * 0.6, tipY - 3.5), pt(2, tipY - 2)
        ])
    }
}

/// A checkpoint. It glows once the ninja has passed it.
final class LanternNode: SKNode {
    private let dark = PaperArt.lantern(isLit: false)
    private let lit = PaperArt.lantern(isLit: true)

    init(at spot: LevelLayout.Spot) {
        super.init()
        position = CGPoint(x: spot.x, y: spot.y)
        addChild(dark)
        addChild(lit)
        setLit(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func setLit(_ isLit: Bool) {
        dark.isHidden = isLit
        lit.isHidden = !isLit
    }
}

/// The ink between the ledges, with two slow waves and a light rim.
final class InkNode: SKNode {
    private static let depth: CGFloat = 260

    private let width: CGFloat
    private let area = SKShapeNode.area(Theme.ink)
    private let rim = SKShapeNode.stroke(Theme.inkRim, width: 2)

    init(_ ink: LevelLayout.Ink) {
        width = CGFloat(ink.right - ink.left)
        super.init()
        position = CGPoint(x: ink.left, y: ink.surface)
        rim.zPosition = 0.1
        addChild(area)
        addChild(rim)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func update(clock: CGFloat) {
        var wave = stride(from: 0, to: width, by: 10).map { pt($0, height(at: $0, clock)) }
        wave.append(pt(width, height(at: width, clock)))
        area.path = .closed(wave + [pt(width, -Self.depth), pt(0, -Self.depth)])
        rim.path = .open(wave)
    }

    private func height(at x: CGFloat, _ clock: CGFloat) -> CGFloat {
        let place = x + position.x
        return -sin(place * 0.06 + clock * 2) * 2.5 - sin(place * 0.023 - clock * 1.3) * 2
    }
}
