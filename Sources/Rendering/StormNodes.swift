import SpriteKit

/// The ink arc of a dash slash: a brush stroke that runs forwards from the cut, thick in the middle and sharp at both ends.
/// It is drawn as far as the rules let it reach.
final class ArcLayer: SKNode {
    private struct Arc {
        let place: CGPoint
        let way, long, up: CGFloat
        /// A cut from the wall is thicker and has its weight at the tip.
        var isWall = false
        var age: CGFloat = 0
    }

    private static let time: CGFloat = 0.24
    /// A dark edge, the light and a streak of color.
    private let strokes = (0..<3).map { _ in (0..<3).map { _ in SKShapeNode.area(Theme.ink) } }
    private var arcs: [Arc?] = [nil, nil, nil]
    private var nextArc = 0
    var blade = Blade.all[0]

    override init() {
        super.init()
        for stroke in strokes {
            for (order, part) in stroke.enumerated() {
                part.zPosition = CGFloat(order) * 0.1
                part.isHidden = true
                addChild(part)
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        arcs = [nil, nil, nil]
        update(0)
    }

    func start(_ player: PlayerController) {
        add(Arc(
            place: pt(player.x, player.y + 36), way: CGFloat(player.facing), long: CGFloat(player.arcReach),
            up: player.slash % 2 == 0 ? 1 : -1
        ), color: player.slash == 3 ? blade.last : blade.streak)
    }

    /// The long stroke of a cut from the wall.
    func startWallCut(_ player: PlayerController, way: Double) {
        let rules = player.config.wallCut
        add(Arc(
            place: pt(player.x, player.y + 36), way: CGFloat(way),
            long: CGFloat(player.movement == .dash ? player.arcReach + rules.ahead : rules.reach),
            up: player.slash % 2 == 0 ? 1 : -1, isWall: true
        ), color: blade.last)
    }

    private func add(_ arc: Arc, color: UIColor) {
        arcs[nextArc] = arc
        for (part, color) in zip(strokes[nextArc], [blade.edge, blade.light, color]) { part.fillColor = color }
        nextArc = (nextArc + 1) % arcs.count
    }

    func update(_ elapsed: CGFloat) {
        for (index, stroke) in strokes.enumerated() {
            arcs[index]?.age += elapsed
            if let age = arcs[index]?.age, age >= Self.time { arcs[index] = nil }
            stroke.forEach { $0.isHidden = arcs[index] == nil }
            guard let arc = arcs[index] else { continue }
            let share = arc.age / Self.time
            stroke[0].path = Self.shape(arc, share, grow: 2.5, thickness: 1)
            stroke[1].path = Self.shape(arc, share, grow: 0, thickness: 1)
            stroke[2].path = Self.shape(arc, share, grow: 0, thickness: 0.62)
            stroke.forEach { $0.alpha = min(1, 2.2 * (1 - share)) }
        }
    }

    private static func shape(_ arc: Arc, _ share: CGFloat, grow: CGFloat, thickness: CGFloat) -> CGPath {
        let reach = arc.long * (1 - pow(1 - min(1, share * 3.2), 2))
        let from = reach * max(0, share - 0.35) * 1.1
        var upper: [CGPoint] = [], lower: [CGPoint] = []
        for step in 0...18 {
            let part = CGFloat(step) / 18, bow = sin(part * .pi)
            let thick = (arc.isWall ? 19 : 13) * bow * pow(part, arc.isWall ? 1.1 : 0.6) * (1 - share) * thickness + grow * bow
            let x = arc.place.x + arc.way * (from + (reach - from) * part)
            let y = arc.place.y - arc.up * (15 - 34 * part * part)
            upper.append(pt(x, y + thick))
            lower.append(pt(x, y - thick * 0.7))
        }
        return .closed(upper + lower.reversed())
    }
}

/// The ultimate: the blade gathers light, then one huge crescent cuts everything ahead. It lies in the world, around the ninja.
final class StormNode: SKNode {
    private let rules: GameConfig.Ultimate
    private let rays = [SKShapeNode.stroke(Theme.gold, width: 2.5), .stroke(Theme.torn, width: 2.5)]
    private let crescents = (0..<4).map { _ in SKShapeNode.area(Theme.ink) }
    var blade = Blade.all[0] {
        didSet {
            rays[0].strokeColor = blade.last
            rays[1].strokeColor = blade.light
            for (part, color) in zip(crescents, [blade.edge, blade.light, blade.last, blade.streak]) { part.fillColor = color }
        }
    }

    init(rules: GameConfig.Ultimate) {
        self.rules = rules
        super.init()
        for (order, part) in (crescents + rays).enumerated() {
            part.zPosition = CGFloat(order) * 0.1
            addChild(part)
        }
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    /// How dark the world behind the fighters is.
    func darkness(at time: Double) -> CGFloat {
        CGFloat(0.6 * max(0, min(1, time / 0.08, (rules.windup + rules.rest - time) / 0.12)))
    }

    func show(_ player: PlayerController) {
        isHidden = player.ultimate == nil
        guard let time = player.ultimate else { return }
        position = pt(player.x, player.y + 40)
        let isCutting = time >= rules.windup
        rays.forEach { $0.isHidden = isCutting }
        crescents.forEach { $0.isHidden = !isCutting }
        if isCutting {
            showCrescent(CGFloat(time - rules.windup), way: CGFloat(player.ultimateWay))
        } else {
            showRays(CGFloat(time / rules.windup))
        }
    }

    private func showRays(_ share: CGFloat) {
        let paths = [CGMutablePath(), CGMutablePath()], far = 74 * (1 - share) + 12, long = 22 * (1 - share) + 4
        for ray in 0..<7 {
            let turn = CGFloat(ray) * 0.9 + 0.4, way = pt(cos(turn), sin(turn))
            paths[ray % 2].addLines(between: [pt(way.x * far, way.y * far), pt(way.x * (far + long), way.y * (far + long))])
        }
        for (ray, path) in zip(rays, paths) { ray.path = path }
    }

    private func showCrescent(_ time: CGFloat, way: CGFloat) {
        let rest = CGFloat(rules.rest), share = min(1, time / (rest * 0.45)), fade = max(0, min(1, (rest - time) / (rest * 0.5)))
        let back = -way * CGFloat(rules.behind), tip = way * CGFloat(rules.ahead)
        func shape(_ grow: CGFloat, _ thickness: CGFloat) -> CGPath {
            var upper: [CGPoint] = [], lower: [CGPoint] = []
            for step in 0...30 {
                let part = CGFloat(step) / 30, at = part * share
                let thick = (54 * thickness * fade + grow) * max(0, sin(.pi * pow(part, 0.8)))
                let x = back + (tip - back) * at, y = 92 * sin(at * 2.2) - 46
                upper.append(pt(x, y + thick))
                lower.append(pt(x, y - thick * 0.45))
            }
            return .closed(upper + lower.reversed())
        }
        for (part, (grow, thickness)) in zip(crescents, [(7, 1), (0, 1), (0, 0.66), (0, 0.34)] as [(CGFloat, CGFloat)]) {
            part.path = shape(grow, thickness)
            part.alpha = fade
        }
    }
}

/// ×2, ×3 and so on, drifting up beside whoever was just hit. Four numbers at most, one after the other and never on top
/// of each other. They are built from ready pictures, so a long chain costs next to nothing.
final class PopupLayer: SKNode {
    /// Where the numbers may be: inside the safe area and below the display at the top.
    struct Room {
        var left: CGFloat = 0
        var right: CGFloat = 800
        var top: CGFloat = 340
    }

    private final class Number: SKNode {
        private let glyphs = (0..<5).map { _ in (rim: SKSpriteNode(), fill: SKSpriteNode()) }

        override init() {
            super.init()
            for glyph in glyphs {
                glyph.rim.zPosition = 0
                glyph.fill.zPosition = 0.1
                [glyph.rim, glyph.fill].forEach(addChild)
            }
            isHidden = true
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Created in code") }

        func write(_ count: Int, isBig: Bool) {
            let digits = [10] + String(min(count, 9999)).compactMap(\.wholeNumberValue)
            let wide = digits.reduce(0) { $0 + PaperArt.countWidths[$1] }
            var x = -wide / 2
            for (index, glyph) in glyphs.enumerated() {
                [glyph.rim, glyph.fill].forEach { $0.isHidden = index >= digits.count }
                guard index < digits.count else { continue }
                let digit = digits[index], place = pt(x + PaperArt.countWidths[digit] / 2, 0)
                for (node, textures) in [(glyph.rim, PaperArt.countRims), (glyph.fill, isBig ? PaperArt.countBig : PaperArt.countPlain)] {
                    node.texture = textures[digit]
                    node.size = PaperArt.countSize
                    node.position = place
                }
                x += PaperArt.countWidths[digit]
            }
        }
    }

    private struct Popup {
        let place: CGPoint
        let isBig: Bool
        /// Below zero it still waits for the one before it.
        var age: CGFloat
    }

    private static let life: CGFloat = 0.75, most = 4, gap: CGFloat = 0.07, rise: CGFloat = 34
    private let numbers = (0..<PopupLayer.most).map { _ in Number() }
    private var popups: [Popup?] = Array(repeating: nil, count: PopupLayer.most)
    private var newest: Int?
    var room = Room()

    /// How many numbers are in use, for the tests.
    var count: Int { popups.compactMap { $0 }.count }

    override init() {
        super.init()
        for (order, number) in numbers.enumerated() {
            number.zPosition = CGFloat(order) * 0.2
            addChild(number)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func reset() {
        popups = Array(repeating: nil, count: Self.most)
        newest = nil
        numbers.forEach { $0.isHidden = true }
    }

    /// `place` lies in the world, beside the head of the guard.
    func add(_ count: Int, at place: CGPoint) {
        guard count >= 2 else { return }
        let last = newest.flatMap { popups[$0]?.age } ?? Self.gap
        let isBig = count % 10 == 0
        var place = place
        let fresh = popups.compactMap { $0 }.filter { $0.age < 0.45 && abs($0.place.x - place.x) < 52 }
        while fresh.contains(where: { abs($0.place.y - place.y) < 24 }) { place.y += 26 }
        // Without a free number the oldest one makes room.
        let slot = popups.firstIndex { $0 == nil }
            ?? popups.indices.max { (popups[$0]?.age ?? 0) < (popups[$1]?.age ?? 0) } ?? 0
        popups[slot] = Popup(place: place, isBig: isBig, age: min(0, last - Self.gap))
        numbers[slot].write(count, isBig: isBig)
        newest = slot
    }

    /// `camera` is the lower left corner of the view in the world.
    func update(_ elapsed: CGFloat, camera: CGPoint) {
        let isCalm = UIAccessibility.isReduceMotionEnabled
        for (index, number) in numbers.enumerated() {
            popups[index]?.age += elapsed
            if let age = popups[index]?.age, age >= Self.life { popups[index] = nil }
            guard let popup = popups[index], popup.age >= 0 else {
                number.isHidden = true
                continue
            }
            number.isHidden = false
            let share = popup.age / Self.life, drift = Self.rise * (1 - (1 - share) * (1 - share))
            let grow = isCalm ? 1 : 1 + 0.45 * max(0, 1 - popup.age / 0.12)
            number.position = pt(
                max(room.left + 40, min(room.right - 40, popup.place.x - camera.x)), min(room.top, popup.place.y - camera.y + drift)
            )
            number.setScale(grow * (popup.isBig ? 1 : 0.75))
            number.alpha = min(1, (1 - share) / 0.4)
        }
    }
}

/// The ring of the ultimate: one of ten strokes for every cut guard. Full, it turns gold and beats.
final class MeterNode: SKNode {
    private let glow = SKShapeNode.area(Theme.gold)
    private let plain: SKSpriteNode
    private let full: SKSpriteNode
    private let empty = SKShapeNode.stroke(Theme.ink.faded(0.25), width: 5)
    private let filled = SKShapeNode.stroke(Theme.red, width: 5)
    private let radius: CGFloat
    private var charge: Int?

    init(radius: CGFloat) {
        self.radius = radius
        plain = PaperArt.stormButton(radius: radius, isFull: false)
        full = PaperArt.stormButton(radius: radius, isFull: true)
        super.init()
        glow.path = CGPath(ellipseIn: CGRect(x: -radius - 9, y: -radius - 9, width: radius * 2 + 18, height: radius * 2 + 18), transform: nil)
        for (order, node) in [glow, plain, full, empty, filled].enumerated() {
            node.zPosition = CGFloat(order) * 0.1
            addChild(node)
        }
        [empty, filled].forEach { $0.lineCap = .butt }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func show(_ player: PlayerController, clock: CGFloat) {
        let most = player.config.ultimate.kills, isFull = player.charge >= most
        if isFull {
            let beat = UIAccessibility.isReduceMotionEnabled ? 0.5 : 0.5 + 0.5 * sin(clock * 7)
            glow.alpha = 0.3 + 0.25 * beat
            glow.setScale(1 + 0.08 * beat)
        }
        guard charge != player.charge else { return }
        charge = player.charge
        glow.isHidden = !isFull
        full.isHidden = !isFull
        plain.isHidden = isFull
        filled.strokeColor = isFull ? Theme.ink : Theme.red
        filled.path = arcs(0..<player.charge, of: most)
        empty.path = arcs(player.charge..<most, of: most)
    }

    /// Clockwise from the top.
    private func arcs(_ range: Range<Int>, of most: Int) -> CGPath {
        let path = CGMutablePath(), step = 2 * CGFloat.pi / CGFloat(most)
        for index in range {
            let from = .pi / 2 - CGFloat(index) * step - 0.06, to = from - step + 0.12
            path.move(to: pt(cos(from) * (radius - 3), sin(from) * (radius - 3)))
            path.addArc(center: .zero, radius: radius - 3, startAngle: from, endAngle: to, clockwise: true)
        }
        return path
    }
}

/// A line in the middle for a new wave or a full ring. (0, 0) is the middle of its top edge.
final class NoticeNode: SKNode {
    private static let time: CGFloat = 1.6
    private var age: CGFloat = NoticeNode.time

    func show(_ text: String) {
        removeAllChildren()
        let label = SKLabelNode(fontNamed: Theme.boldFont)
        label.text = text
        label.fontSize = 32
        label.fontColor = Theme.ink
        label.position = pt(0, -34)
        label.zPosition = 1
        let paper = PaperArt.card(width: (label.frame.width + 44).rounded(), height: 46)
        paper.position = pt(0, -23)
        [paper, label].forEach(addChild)
        age = 0
        update(0)
    }

    func reset() {
        age = Self.time
        isHidden = true
    }

    func update(_ elapsed: CGFloat) {
        age += elapsed
        isHidden = age >= Self.time
        alpha = max(0, min(1, age / 0.12, (Self.time - age) / 0.4))
    }
}
