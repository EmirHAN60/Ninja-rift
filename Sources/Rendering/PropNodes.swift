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

/// The masked enemy. A cut makes its two halves slide apart.
final class EnemyNode: SKNode {
    private let halves = PaperArt.enemyHalves()
    private let shade = PaperArt.groundShadow()
    private var cutAge: CGFloat = 0

    init(at spot: LevelLayout.Spot) {
        super.init()
        position = CGPoint(x: spot.x, y: spot.y)
        shade.zPosition = -0.5
        addChild(shade)
        halves.forEach(addChild)
        reset()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        cutAge = 0
        isHidden = true
    }

    func update(_ state: EnemyState, elapsed: CGFloat) {
        isHidden = !(state == .standing || (state == .cut && cutAge < 0.7))
        guard !isHidden else { return }
        shade.isHidden = state == .cut
        if state == .cut { cutAge += elapsed }
        for (half, way) in zip(halves, [1, -1] as [CGFloat]) {
            half.position = pt(-way * cutAge * 46, way * cutAge * 34)
            half.alpha = max(0, 1 - cutAge / 0.7)
        }
    }
}

/// The warning: the paper tears open where the enemy is about to appear, then closes behind it.
final class TearNode: SKNode {
    private let glow = SKShapeNode.area(Theme.red)
    private let layers = [(9, Theme.red), (6, Theme.torn), (0, Theme.ink)].map { extra, color in
        (extra: CGFloat(extra), node: SKShapeNode.area(color))
    }
    private let eyes = SKShapeNode.area(Theme.red)
    private let warning: CGFloat
    private var age: CGFloat = 0

    init(at spot: LevelLayout.Spot, warning: Double) {
        self.warning = CGFloat(warning)
        super.init()
        position = CGPoint(x: spot.x, y: spot.y + 50)
        addChild(glow)
        for (order, layer) in layers.enumerated() {
            layer.node.zPosition = CGFloat(order + 1)
            addChild(layer.node)
        }
        let path = CGMutablePath()
        for dx in [-5, 5] as [CGFloat] { path.addEllipse(in: CGRect(x: dx - 3, y: -6, width: 6, height: 4)) }
        eyes.path = path
        eyes.zPosition = 4
        addChild(eyes)
        reset()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        age = 0
        isHidden = true
    }

    func update(_ state: EnemyState, elapsed: CGFloat) {
        guard state != .hidden else { return }
        age += elapsed
        let grow = min(1, age / 0.3)
        let open = min(1, max(0, (age - 0.25) / (warning - 0.25)))
        let close = max(0, 1 - max(0, age - warning - 0.15) / 0.5)
        isHidden = close == 0
        guard !isHidden else { return }
        let height = 104 * grow, half = (5 + 19 * open) * close
        for layer in layers { layer.node.path = .closed(lens(half: half + layer.extra, height: height + layer.extra * 2)) }
        glow.path = CGPath(ellipseIn: CGRect(x: -52, y: -74 * grow, width: 104, height: 148 * grow), transform: nil)
        glow.alpha = (0.16 + 0.16 * (0.5 + 0.5 * sin(age * 14))) * close
        eyes.isHidden = open <= 0.35 || state != .warning
    }

    private func lens(half: CGFloat, height: CGFloat) -> [CGPoint] {
        var random = PaperRandom(seed: 9)
        var left: [CGPoint] = [], right: [CGPoint] = []
        for step in 0...14 {
            let share = CGFloat(step) / 14, bulge = sin(share * .pi)
            let jag = (step % 2 == 0 ? -1 : 1) * 2.6 * bulge + (random.next() - 0.5) * 2
            let bend = sin(share * 5) * 5, y = (0.5 - share) * height
            left.append(pt(-half * bulge - jag + bend, y))
            right.append(pt(half * bulge + jag + bend, y))
        }
        return left + right.reversed()
    }
}

/// Black ink with red spikes. Falling in starts the run again.
final class InkPoolNode: SKNode {
    private let pool: LevelLayout.Solid
    private let body = SKShapeNode.area(Theme.ink)
    private let edge = SKShapeNode.stroke(Theme.red, width: 3.5)
    private let spikes = SKShapeNode.area(Theme.red)

    init(_ pool: LevelLayout.Solid) {
        self.pool = pool
        super.init()
        edge.zPosition = 1
        spikes.zPosition = 2
        [body, edge, spikes].forEach(addChild)
        update(clock: 0)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func update(clock: CGFloat) {
        let left = CGFloat(pool.left), right = CGFloat(pool.right), bottom = CGFloat(PaperArt.drawnFrom)
        func level(_ x: CGFloat) -> CGFloat { CGFloat(pool.top) - 6 + sin(x * 0.12 + clock * 3) * 3 }
        let surface = stride(from: left, through: right, by: 6).map { pt($0, level($0)) }
        body.path = .closed(surface + [pt(right, bottom), pt(left, bottom)])
        edge.path = .open(surface)
        let path = CGMutablePath()
        for x in stride(from: left + 15, to: right, by: 30) {
            path.addLines(between: [pt(x - 7, level(x) - 1), pt(x, level(x) + 16), pt(x + 7, level(x) - 1)])
            path.closeSubpath()
        }
        spikes.path = path
    }
}
