import SpriteKit

/// Ink blots, the line of a cut, the bending wall, and the ink ring and folds of a ground slam. Short effects that never cover a ledge.
final class EffectsLayer: SKNode {
    private struct Blot {
        let node: SKSpriteNode
        var velocity: CGVector
        var age: CGFloat = 0
        let life: CGFloat
        /// Pieces of a slash float, turn and fall slowly.
        var fall: CGFloat = 620
        var spin: CGFloat = 0
    }

    private static let flexTime: CGFloat = 0.24
    private static let foldTime: CGFloat = 0.5

    /// The blocks of Endless mode change on the way.
    var level: LevelLayout
    private var blots: [Blot] = []
    private var spare: [SKSpriteNode] = []

    private let flexArea = SKShapeNode.area(Theme.grip)
    private let flexEdge = SKShapeNode.stroke(Theme.torn, width: 2.5)
    private var flex: (x: CGFloat, y: CGFloat, side: CGFloat, solid: LevelLayout.Solid, age: CGFloat)?

    private let foldLight = SKShapeNode.stroke(Theme.torn, width: 3.5)
    private let foldDark = SKShapeNode.stroke(Theme.ink, width: 1.2)
    private let ringOuter = SKShapeNode.stroke(Theme.ink, width: 5)
    private let ringInner = SKShapeNode.stroke(Theme.ink, width: 1.5)
    private let foldFan = SKShapeNode.stroke(Theme.torn, width: 1.8)
    private var fold: (x: CGFloat, y: CGFloat, solid: LevelLayout.Solid, age: CGFloat)?

    private static let cutTime: CGFloat = 0.14
    /// Lines of light through what was cut: a red rim and a bright core.
    private let cutLines = (0..<4).map { _ in (rim: SKShapeNode.area(Theme.red), core: SKShapeNode.area(Theme.blade)) }
    private var cuts: [(place: CGPoint, way: CGFloat, age: CGFloat)?] = Array(repeating: nil, count: 4)
    private var nextCut = 0
    /// Colors the lines of light and what flies off a slash.
    var blade = Blade.all[0] {
        didSet { cutLines.forEach { $0.rim.fillColor = blade.streak } }
    }

    init(level: LevelLayout) {
        self.level = level
        super.init()
        for (order, node) in [flexArea, flexEdge, foldFan, ringInner, ringOuter, foldDark, foldLight].enumerated() {
            node.zPosition = Layer.fold + CGFloat(order) * 0.1
            addChild(node)
        }
        for line in cutLines {
            line.rim.zPosition = Layer.blots - 1
            line.core.zPosition = Layer.blots - 0.9
            addChild(line.rim)
            addChild(line.core)
        }
        reset()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        flex = nil
        fold = nil
        cuts = cuts.map { _ in nil }
        showFlex()
        showFold()
        showCuts()
    }

    // MARK: Start effects

    func blot(at place: CGPoint, count: Int, speed: CGFloat, color: UIColor, spread: CGFloat = 2 * .pi, aim: CGFloat = 0) {
        for _ in 0..<count where blots.count < 160 {
            let node = spare.popLast() ?? SKSpriteNode(texture: PaperArt.dot)
            let way = aim + CGFloat.random(in: -0.5...0.5) * spread
            let pace = speed * CGFloat.random(in: 0.35...1.15)
            let side = CGFloat.random(in: 1.4...4.8) * 2
            node.texture = PaperArt.dot
            node.zRotation = 0
            node.size = CGSize(width: side, height: side)
            node.color = color
            node.colorBlendFactor = 1
            node.alpha = 1
            node.position = place
            node.zPosition = Layer.blots
            addChild(node)
            blots.append(Blot(
                node: node, velocity: CGVector(dx: cos(way) * pace, dy: sin(way) * pace), life: .random(in: 0.35...0.75)
            ))
        }
    }

    /// Petals, sparks or glints of the blade. The plain one has none.
    func sparks(at place: CGPoint, count: Int, speed: CGFloat) {
        let texture: SKTexture, size: CGFloat
        switch blade.spark {
        case .none: return
        case .petal:
            texture = PaperArt.petal
            size = 2
        case .bolt:
            texture = PaperArt.bolt
            size = 3.2
        case .glint:
            texture = PaperArt.glint
            size = 3.2
        }
        let first = blots.count
        for color in [blade.streak, blade.light, blade.last] { blot(at: place, count: count / 3, speed: speed, color: color) }
        for index in first..<blots.count {
            blots[index].node.texture = texture
            blots[index].node.size.width *= size
            blots[index].node.size.height *= size
            blots[index].node.zRotation = .random(in: 0...(2 * .pi))
            blots[index].fall = blade.spark == .bolt ? 0 : 130
            blots[index].spin = -4
        }
    }

    /// A thin line of light through what was hit, for a tenth of a second.
    func cutLine(at place: CGPoint, way: CGFloat) {
        cuts[nextCut] = (place, way, 0)
        nextCut = (nextCut + 1) % cuts.count
    }

    /// The paper of the wall gives way for a moment.
    func bendWall(x: CGFloat, y: CGFloat, side: CGFloat) {
        guard let solid = level.solids.first(where: { abs(CGFloat(side > 0 ? $0.left : $0.right) - x) < 2 }) else { return }
        flex = (x, y, side, solid, 0)
    }

    /// An ink ring spreads over the floor, two folds run outwards and short creases fan out below.
    func foldFloor(at place: CGPoint) {
        guard let solid = level.solids.first(where: {
            CGFloat($0.top) == place.y && place.x > $0.left - 13 && place.x < $0.right + 13
        }) else { return }
        fold = (place.x, place.y, solid, 0)
    }

    // MARK: Every frame

    func update(_ elapsed: CGFloat) {
        for index in blots.indices {
            blots[index].age += elapsed
            blots[index].velocity.dy -= blots[index].fall * elapsed
            blots[index].node.zRotation += blots[index].spin * elapsed
            let blot = blots[index]
            blot.node.position.x += blot.velocity.dx * elapsed
            blot.node.position.y += blot.velocity.dy * elapsed
            blot.node.alpha = max(0, 1 - blot.age / blot.life)
        }
        blots.removeAll { blot in
            guard blot.age >= blot.life else { return false }
            blot.node.removeFromParent()
            spare.append(blot.node)
            return true
        }
        flex?.age += elapsed
        if let age = flex?.age, age > Self.flexTime { flex = nil }
        fold?.age += elapsed
        if let age = fold?.age, age > Self.foldTime { fold = nil }
        for index in cuts.indices {
            cuts[index]?.age += elapsed
            if let age = cuts[index]?.age, age >= Self.cutTime { cuts[index] = nil }
        }
        showCuts()
        showFlex()
        showFold()
    }

    private func showCuts() {
        for (line, cut) in zip(cutLines, cuts) {
            line.rim.isHidden = cut == nil
            line.core.isHidden = cut == nil
            guard let cut else { continue }
            let share = cut.age / Self.cutTime, long = 78 * (1 - pow(1 - min(1, share * 3), 2)), thick = 5 * (1 - share)
            /// A long thin diamond along the slope of the cut.
            func diamond(_ grow: CGFloat) -> CGPath {
                let corners: [(CGFloat, CGFloat)] = [(-long - grow, 0), (0, thick + grow * 0.5), (long + grow, 0), (0, -thick - grow * 0.5)]
                return .closed(corners.map { far, wide in
                    pt(cut.place.x + cut.way * (far * 0.905 - wide * 0.47), cut.place.y + far * 0.425 + wide)
                })
            }
            line.rim.path = diamond(5)
            line.core.path = diamond(0)
            line.rim.alpha = min(1, 2 * (1 - share))
            line.core.alpha = line.rim.alpha
        }
    }

    private func showFlex() {
        flexArea.isHidden = flex == nil
        flexEdge.isHidden = flex == nil
        guard let flex else { return }
        let bend = sin(flex.age / Self.flexTime * .pi) * 11
        let low = max(CGFloat(flex.solid.bottom), flex.y - 52), high = min(CGFloat(flex.solid.top) - 10, flex.y + 52)
        let curve = (0...12).map { step in
            let share = CGFloat(step) / 12
            return pt(flex.x - flex.side * bend * sin(share * .pi), low + (high - low) * share)
        }
        flexArea.path = .closed(curve + [pt(flex.x + flex.side * 5, high), pt(flex.x + flex.side * 5, low)])
        flexEdge.path = .open(curve)
    }

    private func showFold() {
        let nodes = [foldLight, foldDark, foldFan, ringOuter, ringInner]
        nodes.forEach { $0.isHidden = fold == nil }
        guard let fold else { return }
        let progress = fold.age / Self.foldTime
        let left = CGFloat(fold.solid.left), right = CGFloat(fold.solid.right)
        // The ring lies flat on the paper and never reaches past a ledge.
        let spread = 18 + 92 * (1 - pow(1 - progress, 3))
        let ring = max(0, min(spread, fold.x - left, right - fold.x))
        ringOuter.path = Self.flatRing(at: pt(fold.x, fold.y - 1), radius: ring, flatness: 0.13)
        ringOuter.lineWidth = 5 * (1 - progress) + 1
        ringInner.path = Self.flatRing(at: pt(fold.x, fold.y - 1), radius: ring * 0.7, flatness: 0.115)
        let light = CGMutablePath(), dark = CGMutablePath(), fan = CGMutablePath()
        for side in [-1, 1] as [CGFloat] {
            let points = stride(from: -20, through: 20, by: 4).compactMap { (offset: CGFloat) -> CGPoint? in
                let x = fold.x + side * (26 + progress * 110) + offset
                guard x > left, x < right else { return nil }
                return pt(x, fold.y + 1 + 9 * (1 - progress) * cos(offset / 20 * .pi / 2))
            }
            guard points.count > 1 else { continue }
            light.addLines(between: points)
            dark.addLines(between: points.map { pt($0.x, $0.y - 3) })
        }
        let long = 24 + 34 * min(1, progress * 4)
        for step in -3...3 {
            let angle = CGFloat(step) * 0.42, x = fold.x + sin(angle) * long
            guard x > left, x < right else { continue }
            fan.addLines(between: [pt(fold.x + sin(angle) * 14, fold.y - 8 - cos(angle) * 4), pt(x, fold.y - 8 - cos(angle) * long)])
        }
        foldLight.path = light
        foldDark.path = dark
        foldFan.path = fan
        nodes.forEach { $0.alpha = 1 - progress }
    }

    private static func flatRing(at center: CGPoint, radius: CGFloat, flatness: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(
            x: center.x - radius, y: center.y - radius * flatness, width: radius * 2, height: radius * 2 * flatness
        ), transform: nil)
    }
}
