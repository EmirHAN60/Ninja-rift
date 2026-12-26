import SpriteKit

/// Everything that is drawn once in code and then shown as a picture. No image files, no copied art.
/// The drawings have y pointing down, like the browser version.
enum PaperArt {
    static let stripSize = CGSize(width: 1600, height: 520)
    /// Solids are drawn down to here at most.
    static let drawnFrom = -200.0

    // MARK: Backdrop

    // The drawings of a light only make images, so Endless mode can draw the next one beside the main thread.

    static func sky(_ tone: StageTone, size: CGSize) -> UIImage {
        image(size: size, scale: 2, opaque: true) { context in
            fillGradient(context, CGRect(origin: .zero, size: size), tone.skyTop, tone.skyLow, length: size.height * 0.75)
            let sun = tone.sun, middle = pt(size.width * sun.x, sun.y)
            let light = [sun.color.faded(sun.glow).cgColor, sun.color.faded(0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: light, locations: [0, 1]) {
                context.drawRadialGradient(
                    gradient, startCenter: middle, startRadius: sun.size, endCenter: middle, endRadius: sun.size * 3.4, options: []
                )
            }
            fillCircle(context, middle, sun.size, sun.color)
            fibres(context, CGRect(origin: .zero, size: size), seed: 3, strength: 1.5)
        }
    }

    /// Mist between the hills and the level, so the fighters always stand in front of a lighter ground.
    static func mist(_ tone: StageTone, height: CGFloat) -> UIImage {
        image(size: CGSize(width: 4, height: height), scale: 1) { context in
            let colors = [tone.mist.faded(0).cgColor, tone.mist.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.3, 0.72]) else { return }
            context.drawLinearGradient(gradient, start: .zero, end: pt(0, height), options: .drawsAfterEndLocation)
        }
    }

    /// A sheet of ink paper with a torn left edge. It hides the jump of the view at a start and after a fall.
    static func curtain(size: CGSize) -> SKSpriteNode {
        sprite(size: size, scale: 2) { context in
            var random = PaperRandom(seed: 21)
            let low = size.height + 14
            var edge: [CGPoint] = []
            for y in stride(from: 0, through: low, by: 14) { edge.append(pt(8 + (low - y) * 0.06 + random.next() * 9, y)) }
            let right = [pt(size.width, size.height + 14), pt(size.width, 0)]
            fill(context, edge.map { pt($0.x - 7, $0.y) } + right, Theme.torn)
            fill(context, edge + right, Theme.ink)
        }
    }

    /// One layer of torn paper hills. Its left and right ends fit together.
    static func ridge(_ index: Int, _ tone: StageTone) -> UIImage {
        let width = stripSize.width, height = stripSize.height
        let base: CGFloat = [265, 205, 150][index]
        let color = tone.ridges[index]
        var random = PaperRandom(seed: UInt64(40 + index))
        let waves = zip([2, 3, 5, 9], [34, 24, 13, 6]).map { count, size in
            (count: CGFloat(count + index), size: CGFloat(size), shift: random.next() * 2 * .pi)
        }
        func level(_ x: CGFloat) -> CGFloat {
            // Rough hills have sharp tops instead of round ones.
            base + waves.reduce(0) { sum, part in
                let wave = sin(x / width * 2 * .pi * part.count + part.shift)
                return sum + (wave * (1 - tone.rough) + (1 - 2 * abs(wave)) * tone.rough) * part.size
            }
        }
        let steps = Int(width / 8)
        let edge = (0...steps).map { pt(CGFloat($0) * 8, level(CGFloat($0) * 8)) }
        let jags = (0...steps).map { $0 == 0 || $0 == steps ? 0 : random.next() * 4 }
        func outline(torn: Bool) -> [CGPoint] {
            var points = [pt(-2, height + 2)]
            for (point, jag) in zip(edge, jags) {
                points.append(pt(point.x, height - point.y - (torn ? 2 + jag : 0)))
            }
            points.append(pt(width + 2, height + 2))
            return points
        }
        return image(size: stripSize, scale: 1.5) { context in
            context.saveGState()
            context.setShadow(offset: CGSize(width: 0, height: -3), blur: 10, color: Theme.shadow.faded(0.4).cgColor)
            fill(context, outline(torn: true), Theme.torn)
            context.restoreGState()
            Scenery.draw(tone, layer: index, in: context) { x, sink in pt(x, height - level(x) + sink) }
            fill(context, outline(torn: false), color)
            context.saveGState()
            context.addLines(between: outline(torn: false))
            context.clip()
            fibres(context, CGRect(origin: .zero, size: stripSize), seed: UInt64(7 + index), strength: 1)
            context.restoreGState()
        }
    }

    static func torii(_ context: CGContext, foot: CGPoint, width w: CGFloat, height h: CGFloat, _ color: UIColor) {
        let x = foot.x, y = foot.y
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: x - w * 0.36, y: y - h, width: w * 0.09, height: h))
        context.fill(CGRect(x: x + w * 0.27, y: y - h, width: w * 0.09, height: h))
        context.fill(CGRect(x: x - w * 0.44, y: y - h * 0.76, width: w * 0.88, height: h * 0.08))
        context.move(to: pt(x - w * 0.6, y - h * 1.1))
        context.addQuadCurve(to: pt(x + w * 0.6, y - h * 1.1), control: pt(x, y - h * 0.98))
        context.addLine(to: pt(x + w * 0.54, y - h * 0.93))
        context.addQuadCurve(to: pt(x - w * 0.54, y - h * 0.93), control: pt(x, y - h * 0.86))
        context.fillPath()
    }

    // MARK: Level

    /// Cut-paper blocks, placed in the level. Wide ones come in slices that fit into a texture.
    static func solid(_ solid: LevelLayout.Solid, _ tone: StageTone, bordersInk: Bool, seed: UInt64) -> SKNode {
        let node = SKNode()
        let slice = 800.0
        var left = solid.left
        while left < solid.right {
            let right = min(left + slice, solid.right)
            node.addChild(solidSlice(solid, tone, from: left, to: right, bordersInk: bordersInk, seed: seed + UInt64(node.children.count) * 13))
            left = right
        }
        return node
    }

    private static func solidSlice(
        _ solid: LevelLayout.Solid, _ tone: StageTone, from: Double, to: Double, bordersInk: Bool, seed: UInt64
    ) -> SKSpriteNode {
        let picture = sliceImage(solid, tone, from: from, to: to, bordersInk: bordersInk, seed: seed)
        let node = SKSpriteNode(texture: SKTexture(image: picture), size: picture.size)
        node.anchorPoint = CGPoint(x: 0, y: 1)
        node.position = CGPoint(x: from - (from == solid.left ? Double(partPad) : 0), y: solid.top + Double(partPad))
        return node
    }

    private static func sliceImage(
        _ solid: LevelLayout.Solid, _ tone: StageTone, from: Double, to: Double, bordersInk: Bool, seed: UInt64,
        drawnFrom: Double = PaperArt.drawnFrom, hangs: Bool = false
    ) -> UIImage {
        let isFirst = from == solid.left, isLast = to == solid.right
        let pad = partPad
        let width = CGFloat(to - from), height = CGFloat(solid.top - max(solid.bottom, drawnFrom))
        let isFloating = solid.right - solid.left < 60 || solid.top - solid.bottom < 60 || hangs
        // Slices meet without a gap, so only the outer ends get room for the shadow and the slanted top.
        let padLeft = isFirst ? pad : 0, padRight = isLast ? pad : 0
        let size = CGSize(width: width + padLeft + padRight, height: height + pad * 2)
        return image(size: size, scale: 2) { context in
            context.translateBy(x: padLeft, y: pad)
            let front = CGRect(x: 0, y: 0, width: width, height: height)
            context.saveGState()
            context.setShadow(offset: CGSize(width: 4, height: 3), blur: 9, color: Theme.shadow.faded(0.45).cgColor)
            context.setFillColor(tone.face.cgColor)
            context.fill(front)
            context.restoreGState()
            fillGradient(context, front, tone.face, tone.faceDeep, length: min(height, 420))
            context.saveGState()
            context.clip(to: front)
            waves(context, front, offset: CGFloat((from - solid.left).truncatingRemainder(dividingBy: 30)))
            fibres(context, front, seed: seed, strength: 0.8)
            context.restoreGState()
            // Sides that can be gripped carry a gold edge with notches.
            if isFirst, solid.left > 0 { grip(context, x: 0, height: height) }
            if isLast, isFloating || bordersInk { grip(context, x: width - 6, height: height) }
            topFace(context, tone.top, width: width, isFirst: isFirst, isLast: isLast, seed: seed + 5)
            if isFloating {
                var random = PaperRandom(seed: seed + 9)
                var points = [pt(0, height - 1)]
                for x in stride(from: 0, through: width, by: 5) { points.append(pt(x, height + 2 + random.next() * 5)) }
                points.append(pt(width, height - 1))
                fill(context, points, Theme.torn)
            }
        }
    }

    /// The pictures from which every block of Endless mode is cut, so that nothing is drawn during the run.
    enum Part: CaseIterable {
        case ground, ceiling, wall, shelf, door

        var size: CGSize {
            switch self {
            case .ground: CGSize(width: 1080, height: 520)
            case .ceiling: CGSize(width: 420, height: 360)
            case .wall, .door: CGSize(width: 30, height: 510)
            case .shelf: CGSize(width: 300, height: 13)
            }
        }

        init(_ solid: LevelLayout.Solid) {
            let height = solid.top - solid.bottom
            self = solid.right - solid.left <= 60 ? .wall : height < 60 ? .shelf : height == 360 ? .ceiling : .ground
        }
    }

    /// The room around a block for its shadow and its slanted top.
    static let partPad: CGFloat = 16

    static func part(_ part: Part, _ tone: StageTone) -> UIImage {
        let size = part.size
        if part == .door { return door(size) }
        // The ground has no gold edge of its own: `SectionLayer` adds it where nothing lies against the side.
        let left = part == .ground ? 0.0 : 1.0
        let solid = LevelLayout.Solid(left: left, bottom: -Double(size.height), right: left + Double(size.width), top: 0)
        return sliceImage(
            solid, tone, from: solid.left, to: solid.right, bordersInk: false, seed: 20 + UInt64(size.height),
            drawnFrom: solid.bottom, hangs: part == .ceiling
        )
    }

    static let gripSize = CGSize(width: 6, height: 520)
    static let gripTexture = texture(size: gripSize, scale: 2) { grip($0, x: 0, height: gripSize.height) }

    /// The screen of a guard post: light paper in a dark frame, with red seals.
    private static func door(_ size: CGSize) -> UIImage {
        image(size: CGSize(width: size.width + partPad * 2, height: size.height + partPad * 2), scale: 2) { context in
            context.translateBy(x: partPad, y: partPad)
            context.saveGState()
            context.setShadow(offset: CGSize(width: 4, height: 0), blur: 9, color: Theme.shadow.faded(0.45).cgColor)
            context.setFillColor(Theme.ink.cgColor)
            context.fill(CGRect(origin: .zero, size: size))
            context.restoreGState()
            let paper = CGRect(x: 4, y: 0, width: size.width - 8, height: size.height)
            context.setFillColor(Theme.torn.cgColor)
            context.fill(paper)
            fibres(context, paper, seed: 9, strength: 1.4)
            context.setFillColor(Theme.ink.cgColor)
            for y in stride(from: 26, to: size.height, by: 52) { context.fill(CGRect(x: 4, y: y, width: size.width - 8, height: 3)) }
            context.setFillColor(Theme.red.cgColor)
            for y in [size.height - 52, size.height - 260] {
                context.fillEllipse(in: CGRect(x: size.width / 2 - 9, y: y - 9, width: 18, height: 18))
            }
        }
    }

    private static func waves(_ context: CGContext, _ box: CGRect, offset: CGFloat) {
        context.setStrokeColor(Theme.top.faded(0.09).cgColor)
        context.setLineWidth(1.5)
        for (row, y) in stride(from: 34, to: box.height + 30, by: 15).enumerated() {
            for x in stride(from: CGFloat(row % 2) * 15 - offset, to: box.width + 30, by: 30) {
                for radius in [15, 9.5, 4] as [CGFloat] {
                    context.move(to: pt(x - radius, y))
                    context.addArc(center: pt(x, y), radius: radius, startAngle: .pi, endAngle: 0, clockwise: false)
                }
            }
        }
        context.strokePath()
    }

    private static func grip(_ context: CGContext, x: CGFloat, height: CGFloat) {
        context.setFillColor(Theme.grip.cgColor)
        context.fill(CGRect(x: x, y: 0, width: 6, height: height))
        context.setFillColor(Theme.ink.faded(0.45).cgColor)
        for y in stride(from: 26, to: height, by: 22) { context.fill(CGRect(x: x, y: y, width: 6, height: 2)) }
    }

    /// Light paper with depth, and a dark line where the front begins.
    private static func topFace(
        _ context: CGContext, _ color: UIColor, width: CGFloat, isFirst: Bool, isLast: Bool, seed: UInt64
    ) {
        var random = PaperRandom(seed: seed)
        var points = [pt(isFirst ? -3 : 0, 8), pt(isFirst ? 3 : 0, -7), pt(isLast ? width - 3 : width, -7), pt(isLast ? width + 3 : width, 8)]
        for x in stride(from: width - 14, to: 0, by: -14) { points.append(pt(x, 8 + random.next() * 2.5)) }
        fill(context, points, color)
        line(context, [pt(isFirst ? -3 : 0, 9.5), pt(isLast ? width + 3 : width, 9.5)], Theme.ink, width: 1.6)
    }

    static func gate() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 250, height: 210), scale: 2) { context in
            torii(context, foot: pt(129, 204), width: 190, height: 170, Theme.shadow.faded(0.3))
            torii(context, foot: pt(125, 200), width: 190, height: 170, Theme.red)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 10.0 / 210)
        return node
    }

    /// A torn sheet for signs and cards. (0, 0) of the node is its center.
    static func card(width: CGFloat, height: CGFloat) -> SKSpriteNode {
        let pad: CGFloat = 8
        let node = sprite(size: CGSize(width: width + pad * 2, height: height + pad * 2), scale: 2) { context in
            context.translateBy(x: pad, y: pad)
            var random = PaperRandom(seed: UInt64(width * 7 + height))
            var edge: [CGPoint] = []
            for x in stride(from: 0, through: width, by: 9) { edge.append(pt(x, -random.next() * 2.5)) }
            for y in stride(from: 0, through: height, by: 9) { edge.append(pt(width + random.next() * 2.5, y)) }
            for x in stride(from: width, through: 0, by: -9) { edge.append(pt(x, height + random.next() * 2.5)) }
            for y in stride(from: height, through: 0, by: -9) { edge.append(pt(-random.next() * 2.5, y)) }
            fill(context, edge.map { pt($0.x + 3, $0.y + 4) }, Theme.shadow.faded(0.3))
            fill(context, edge, Theme.torn)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    // MARK: Figures

    static func targetPost() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 40, height: 40), scale: 3) { context in
            line(context, [pt(20, 36), pt(20, 8)], Theme.wood, width: 6)
            line(context, [pt(9, 35), pt(31, 35)], Theme.wood, width: 5)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.1)
        return node
    }

    static func targetHead() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 40, height: 40), scale: 3) { context in
            context.setFillColor(Theme.straw.cgColor)
            context.fillEllipse(in: CGRect(x: 7, y: 2, width: 26, height: 36))
            line(context, [pt(8, 14), pt(32, 14)], Theme.strawBand, width: 2)
            line(context, [pt(8, 27), pt(32, 27)], Theme.strawBand, width: 2)
            fillCircle(context, pt(20, 20), 8, Theme.torn)
            fillCircle(context, pt(20, 20), 4, Theme.red)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    private static let enemySize = CGSize(width: 230, height: 140)
    private static var enemyTextures: [EnemyDress: [SKTexture]] = [:]

    /// What tells one picture of an enemy from another.
    struct EnemyDress: Hashable {
        let role: EnemyRole
        /// The shield is only a rest.
        var isTorn = false
        /// 1 is steel, and from 2 on it is dark and gilded with a crest.
        var plates = 0
        /// Endless mode: the color of the cloth in this light, instead of the one of the role.
        var accent: UIColor?
    }

    /// The two halves of an enemy, still without a picture. (0, 0) of each node is at the feet, and it looks left.
    static func enemyHalves() -> [SKSpriteNode] {
        (0..<2).map { _ in
            let node = SKSpriteNode(color: .white, size: enemySize)
            node.anchorPoint = CGPoint(x: 0.5, y: 8.0 / enemySize.height)
            return node
        }
    }

    /// The pictures of both halves along the line of the cut. Every dress is drawn once.
    static func enemyTextures(_ dress: EnemyDress) -> [SKTexture] {
        enemyTextures[dress] ?? keepEnemy(dress, enemy(dress))
    }

    @discardableResult
    static func keepEnemy(_ dress: EnemyDress, _ images: [UIImage]) -> [SKTexture] {
        let textures = images.map { SKTexture(image: $0) }
        enemyTextures[dress] = textures
        return textures
    }

    /// The light has gone, and its guards with it.
    static func forgetEnemies(in accent: UIColor) {
        enemyTextures = enemyTextures.filter { $0.key.accent != accent }
    }

    static func enemy(_ dress: EnemyDress) -> [UIImage] {
        let isOni = dress.role == .oni
        let plain = image(size: enemySize, scale: 3) { context in
            context.translateBy(x: enemySize.width / 2, y: enemySize.height - 8)
            if isOni {
                context.scaleBy(x: 1.12, y: 1.12)
                oni(context)
            } else {
                paperGuard(context, dress)
            }
        }
        let rim = plain.withTintColor(Theme.torn, renderingMode: .alwaysOriginal), wide: CGFloat = isOni ? 2.6 : 2
        // A light paper rim, so the enemies stand out in every light.
        let rimmed = image(size: enemySize, scale: 3) { _ in
            for step in 0..<16 {
                let turn = CGFloat(step) / 8 * .pi
                rim.draw(at: pt(cos(turn) * wide, sin(turn) * wide))
            }
            plain.draw(at: .zero)
        }
        return [true, false].map { isUpper in
            image(size: enemySize, scale: 3) { context in
                context.translateBy(x: enemySize.width / 2, y: enemySize.height - 8)
                let far: CGFloat = isUpper ? -160 : 160
                context.addLines(between: [pt(-120, -17), pt(120, -73), pt(120, far), pt(-120, far)])
                context.clip()
                rimmed.draw(at: pt(-enemySize.width / 2, 8 - enemySize.height))
            }
        }
    }

    /// A diamond over the head of a guard who takes more than one hit.
    static func hitMark(_ color: UIColor) -> SKTexture {
        texture(size: CGSize(width: 20, height: 24), scale: 3) { context in
            for (size, color) in [(10.5, Theme.ink), (7.5, color)] as [(CGFloat, UIColor)] {
                fill(context, [pt(10, 12 - size), pt(10 + size * 0.8, 12), pt(10, 12 + size), pt(10 - size * 0.8, 12)], color)
            }
        }
    }

    /// Broad where the ninja is slim: spread shoulder plates, horns, a mane, and an ornate mask.
    private static func oni(_ context: CGContext) {
        fill(context, [
            pt(-14, -58), pt(-20, -72), pt(-13, -86), pt(0, -92), pt(14, -87), pt(22, -72), pt(30, -50), pt(20, -54), pt(16, -46)
        ], Theme.mane)
        // Layered clothing
        fill(context, [
            pt(-28, 0), pt(-18, -34), pt(18, -34), pt(28, 0), pt(15, -5), pt(6, 0), pt(-5, -5), pt(-15, 0)
        ], Theme.robe)
        fill(context, [pt(-19, -30), pt(-23, -57), pt(23, -57), pt(19, -30)], Theme.robe)
        fill(context, [pt(-13, -36), pt(13, -36), pt(17, -13), pt(0, -8), pt(-17, -13)], Theme.armor)
        line(context, [pt(-14, -29), pt(14, -29)], Theme.gold, width: 1.8)
        line(context, [pt(-15, -21), pt(15, -21)], Theme.gold, width: 1.8)
        line(context, [pt(-19, -38), pt(19, -38)], Theme.gold, width: 4)
        // The sword is held ready in front.
        fill(context, [
            pt(-25, -28), pt(-36, -52), pt(-48, -72), pt(-66, -88), pt(-53, -68), pt(-42, -49), pt(-30, -26)
        ], Theme.ink)
        fill(context, [
            pt(-27, -31), pt(-37, -52), pt(-49, -71), pt(-62, -84), pt(-52, -68), pt(-41, -50), pt(-30, -30)
        ], Theme.blade)
        line(context, [pt(-29, -46), pt(-31, -31), pt(-21, -26)], Theme.robe, width: 8)
        line(context, [pt(-33, -29), pt(-23, -33)], Theme.gold, width: 3)
        // Shoulder plates
        for way in [-1, 1] as [CGFloat] {
            fill(context, [pt(way * 12, -62), pt(way * 42, -58), pt(way * 37, -38), pt(way * 17, -44)], Theme.armor)
            line(context, [pt(way * 42, -58), pt(way * 37, -38), pt(way * 17, -44)], Theme.gold, width: 2)
            line(context, [pt(way * 15, -53), pt(way * 38, -48)], Theme.gold, width: 1.4)
        }
        // Mask and horns
        fill(context, [
            pt(-15, -62), pt(-17, -77), pt(-10, -86), pt(7, -86), pt(12, -75), pt(9, -60), pt(-3, -54)
        ], Theme.red)
        fill(context, [pt(-11, -83), pt(-19, -98), pt(-15, -110), pt(-10, -97), pt(-4, -85)], Theme.gold)
        fill(context, [pt(2, -85), pt(8, -97), pt(17, -110), pt(16, -96), pt(9, -82)], Theme.gold)
        fill(context, [pt(-16, -78), pt(-5, -73), pt(-5, -70), pt(-15, -74)], Theme.ink)
        fill(context, [pt(10, -78), pt(1, -73), pt(1, -70), pt(10, -74)], Theme.ink)
        line(context, [pt(-12, -72), pt(-7, -70.5)], Theme.torn, width: 2.6)
        line(context, [pt(3, -70.5), pt(7, -72)], Theme.torn, width: 2.6)
        fill(context, [pt(-12, -65), pt(7, -65), pt(4, -59), pt(-3, -57), pt(-9, -59)], Theme.ink)
        for fang in [-10, 3] as [CGFloat] {
            fill(context, [pt(fang, -66), pt(fang + 3.5, -66), pt(fang + 1.5, -58)], Theme.torn)
        }
    }

    /// All guards share the robe and the half mask. The hat and the weapon tell the role.
    private static func paperGuard(_ context: CGContext, _ dress: EnemyDress) {
        let role = dress.role, armor = dress.accent ?? Theme.guardArmor(role)
        fill(context, [pt(-23, 0), pt(-16, -34), pt(16, -34), pt(23, 0), pt(11, -5), pt(0, 0), pt(-11, -5)], Theme.robe)
        fill(context, [pt(-17, -30), pt(-20, -56), pt(20, -56), pt(17, -30)], Theme.robe)
        fill(context, [pt(-14, -34), pt(14, -34), pt(12, -14), pt(-12, -14)], armor)
        line(context, [pt(-17, -37), pt(17, -37)], Theme.torn, width: 4)
        if role == .sword || role == .shield { sword(context) }
        for way in [-1, 1] as [CGFloat] {
            fill(context, [pt(way * 10, -61), pt(way * 35, -55), pt(way * 30, -40), pt(way * 15, -45)], armor)
            line(context, [pt(way * 35, -55), pt(way * 30, -40), pt(way * 15, -45)], Theme.torn, width: 1.8)
        }
        if dress.plates > 0 { plates(context, isVeteran: dress.plates > 1) }
        fill(context, [pt(-12, -62), pt(-13, -76), pt(10, -76), pt(9, -60), pt(-2, -55)], Theme.ink)
        fill(context, [pt(-13, -68), pt(5, -68), pt(2, -58), pt(-3, -55), pt(-9, -58)], Theme.red)
        line(context, [pt(-11, -72), pt(-6, -71)], Theme.torn, width: 2.6)
        line(context, [pt(0, -71), pt(4, -72)], Theme.torn, width: 2.6)
        switch role {
        case .sword:
            wideHat(context)
            crest(context, y: -88, plates: dress.plates)
        case .shield:
            wideHat(context)
            crest(context, y: -88, plates: dress.plates)
            shield(context, isTorn: dress.isTorn)
        case .spear:
            fill(context, [pt(-22, -72), pt(-1, -108), pt(20, -72), pt(0, -77)], Theme.straw)
            line(context, [pt(-22, -72), pt(0, -77), pt(20, -72)], Theme.ink, width: 2)
            line(context, [pt(34, -38), pt(-82, -46)], Theme.torn, width: 7)
            line(context, [pt(34, -38), pt(-82, -46)], Theme.wood, width: 4)
            fill(context, [pt(-80, -54), pt(-106, -48), pt(-80, -39)], Theme.ink)
            fill(context, [pt(-82, -51), pt(-101, -47.6), pt(-82, -42)], Theme.blade)
            line(context, [pt(-20, -52), pt(-27, -43), pt(-33, -42)], Theme.robe, width: 7)
            crest(context, y: -88, plates: dress.plates)
        case .archer:
            // A hood with a red band, and the bow in front.
            fill(context, [pt(-15, -72), pt(-12, -86), pt(0, -91), pt(11, -85), pt(15, -66), pt(10, -74), pt(-8, -76)], Theme.robe)
            line(context, [pt(-13, -78), pt(12, -77), pt(24, -70), pt(31, -73)], Theme.red, width: 3.5)
            let bow = [pt(-22, -76), pt(-35, -64), pt(-41, -46), pt(-35, -28), pt(-22, -16)]
            line(context, bow, Theme.torn, width: 7)
            line(context, bow, Theme.ink, width: 4)
            line(context, [pt(-22, -76), pt(-20, -46), pt(-22, -16)], Theme.ink, width: 1.4)
            line(context, [pt(-10, -52), pt(-26, -47), pt(-40, -46)], Theme.robe, width: 6.5)
            crest(context, y: -86, plates: dress.plates)
        case .oni:
            break
        }
    }

    /// Steel over the chest and the shoulders. A veteran wears dark plates with gold edges.
    private static func plates(_ context: CGContext, isVeteran: Bool) {
        let metal = isVeteran ? Theme.darkSteel : Theme.steel, edge = isVeteran ? Theme.gold : Theme.ink
        let chest = [pt(-19, -57), pt(19, -57), pt(16, -36), pt(0, -31), pt(-16, -36)]
        fill(context, chest, metal)
        line(context, chest + [chest[0]], edge, width: 2)
        line(context, [pt(-15, -47), pt(15, -47)], edge, width: 1.6)
        for way in [-1, 1] as [CGFloat] {
            let plate = [pt(way * 9, -65), pt(way * 39, -58), pt(way * 35, -38), pt(way * 15, -46)]
            fill(context, plate, metal)
            line(context, plate + [plate[0]], edge, width: 2)
            line(context, [pt(way * 14, -56), pt(way * 36, -49)], edge, width: 1.6)
        }
    }

    /// A band of steel around the hat, and golden horns for a veteran.
    private static func crest(_ context: CGContext, y: CGFloat, plates: Int) {
        guard plates > 0 else { return }
        let band = [pt(-15, y + 9), pt(-11, y + 1), pt(9, y + 1), pt(13, y + 9)]
        fill(context, band, plates > 1 ? Theme.darkSteel : Theme.steel)
        line(context, band + [band[0]], plates > 1 ? Theme.gold : Theme.ink, width: 1.6)
        guard plates > 1 else { return }
        fill(context, [
            pt(-3, y + 4), pt(-17, y - 8), pt(-20, y - 24), pt(-10, y - 8), pt(-1, y - 3), pt(8, y - 8), pt(18, y - 24),
            pt(15, y - 8), pt(1, y + 4)
        ], Theme.gold)
    }

    private static func sword(_ context: CGContext) {
        fill(context, [
            pt(-25, -28), pt(-36, -52), pt(-48, -72), pt(-66, -88), pt(-53, -68), pt(-42, -49), pt(-30, -26)
        ], Theme.ink)
        fill(context, [
            pt(-27, -31), pt(-37, -52), pt(-49, -71), pt(-62, -84), pt(-52, -68), pt(-41, -50), pt(-30, -30)
        ], Theme.blade)
        line(context, [pt(-26, -46), pt(-30, -31), pt(-21, -26)], Theme.robe, width: 7)
        line(context, [pt(-33, -29), pt(-23, -33)], Theme.torn, width: 3)
    }

    private static func wideHat(_ context: CGContext) {
        fill(context, [pt(-31, -73), pt(-4, -93), pt(2, -93), pt(28, -73), pt(12, -77), pt(-14, -77)], Theme.straw)
        line(context, [pt(-31, -73), pt(-14, -77), pt(12, -77), pt(28, -73)], Theme.ink, width: 2)
        line(context, [pt(-1, -92), pt(-10, -78)], Theme.strawBand, width: 1.2)
        line(context, [pt(0, -92), pt(9, -78)], Theme.strawBand, width: 1.2)
    }

    /// Whole, or only a torn rest at the bottom.
    private static func shield(_ context: CGContext, isTorn: Bool) {
        let outline = isTorn
            ? [pt(-50, -30), pt(-42, -24), pt(-36, -34), pt(-28, -22), pt(-19, -28), pt(-18, -14), pt(-34, -6), pt(-50, -12)]
            : [pt(-50, -66), pt(-36, -72), pt(-20, -68), pt(-18, -14), pt(-34, -6), pt(-50, -12)]
        fill(context, outline, Theme.torn)
        line(context, outline + [outline[0]], Theme.ink, width: 3)
        guard !isTorn else { return }
        context.setFillColor(Theme.red.cgColor)
        context.fillEllipse(in: CGRect(x: -43, y: -52, width: 18, height: 26))
    }

    /// An arrow flying to the right, light at the edges so it stands out on every ground.
    static func flyingArrow() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 48, height: 18), scale: 3) { context in
            context.translateBy(x: 24, y: 9)
            line(context, [pt(-16, 0), pt(12, 0)], Theme.torn, width: 6)
            line(context, [pt(-16, 0), pt(12, 0)], Theme.ink, width: 3)
            fill(context, [pt(9, 6), pt(19, 0), pt(9, -6)], Theme.red)
            line(context, [pt(-18, 4), pt(-13, 0), pt(-18, -4)], Theme.red, width: 2.5)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    /// Two crossed ropes and a paper seal, in front of a gate that is still shut. (0, 0) of the node is at the floor.
    static func gateSeal() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 150, height: 120), scale: 3) { context in
            context.translateBy(x: 75, y: 120)
            for (color, width) in [(Theme.torn, 8), (Theme.gold, 5)] as [(UIColor, CGFloat)] {
                for way in [-1, 1] as [CGFloat] { line(context, [pt(way * -66, -104), pt(way * 66, -14)], color, width: width) }
            }
            fill(context, [pt(-17, -86), pt(17, -86), pt(15, -30), pt(-15, -30)], Theme.torn)
            fillCircle(context, pt(0, -58), 9, Theme.red)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        return node
    }

    /// An ink wave that runs to the right. (0, 0) of the node is at the floor.
    static func wave() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 70, height: 46), scale: 3) { context in
            context.translateBy(x: 40, y: 42)
            let outline = [pt(-34, 0), pt(-14, -12), pt(-2, -30), pt(13, -36), pt(22, -28), pt(12, -26), pt(12, -14), pt(24, 0)]
            line(context, outline + [outline[0]], Theme.torn, width: 5)
            fill(context, outline, Theme.ink)
        }
        node.anchorPoint = CGPoint(x: 40.0 / 70, y: 4.0 / 46)
        return node
    }

    static func heart() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 24, height: 22), scale: 3) { context in
            context.translateBy(x: 12, y: 12)
            context.move(to: pt(0, 8))
            context.addCurve(to: pt(0, -5), control1: pt(-16, -3), control2: pt(-7, -13))
            context.addCurve(to: pt(0, 8), control1: pt(7, -13), control2: pt(16, -3))
            context.setFillColor(Theme.red.cgColor)
            context.fillPath()
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    /// A paper lantern on a post, dark or lit. (0, 0) of the node is at the foot.
    static func lantern(isLit: Bool) -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 76, height: 104), scale: 3) { context in
            context.translateBy(x: 38, y: 98)
            if isLit { fillCircle(context, pt(0, -62), 34, Theme.lanternLight.faded(0.3)) }
            line(context, [pt(0, 0), pt(0, -44)], Theme.ink, width: 5)
            line(context, [pt(-9, -1), pt(9, -1)], Theme.ink, width: 4)
            fill(context, [pt(-12, -46), pt(12, -46), pt(15, -76), pt(-15, -76)], Theme.ink)
            fill(context, [pt(-9.5, -49), pt(9.5, -49), pt(12, -74), pt(-12, -74)], isLit ? Theme.lanternLight : Theme.lanternDark)
            line(context, [pt(0, -48), pt(0, -75)], Theme.ink, width: 1.5)
            line(context, [pt(-11, -61), pt(11, -61)], Theme.ink, width: 1.5)
            fill(context, [pt(-21, -74), pt(21, -74), pt(8, -86), pt(-8, -86)], isLit ? Theme.red : Theme.ink)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 6.0 / 104)
        return node
    }

    /// The red mark above an enemy that is about to strike. (0, 0) of the node is its center.
    static func warning() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 32, height: 38), scale: 3) { context in
            fill(context, [pt(3, 3), pt(29, 3), pt(27, 35), pt(5, 35)], Theme.torn)
            line(context, [pt(16, 9), pt(16, 21)], Theme.red, width: 5)
            fillCircle(context, pt(16, 29), 2.8, Theme.red)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    static func groundShadow() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 40, height: 10), scale: 3) { context in
            context.setFillColor(Theme.ink.faded(0.25).cgColor)
            context.fillEllipse(in: CGRect(x: 0, y: 1, width: 40, height: 8))
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.6)
        return node
    }

    /// White pieces that fly off a slash, to be tinted.
    static let petal = texture(size: CGSize(width: 20, height: 20), scale: 2) { context in
        context.setFillColor(UIColor.white.cgColor)
        context.fillEllipse(in: CGRect(x: 1, y: 5, width: 18, height: 10))
    }
    static let bolt = star(rays: 2)
    static let glint = star(rays: 4)

    private static func star(rays: Int) -> SKTexture {
        texture(size: CGSize(width: 32, height: 32), scale: 2) { context in
            context.addLines(between: (0..<rays * 2).map { step in
                let far: CGFloat = step % 2 == 0 ? 15 : 3, turn = CGFloat(step) * .pi / CGFloat(rays)
                return pt(16 + cos(turn) * far, 16 + sin(turn) * far)
            })
            context.closePath()
            context.setFillColor(UIColor.white.cgColor)
            context.fillPath()
        }
    }

    /// A white dot, to be tinted.
    static let dot = texture(size: CGSize(width: 16, height: 16), scale: 2) { fillCircle($0, pt(8, 8), 7.5, .white) }

    static func button(_ press: InputRouter.Press, radius: CGFloat) -> SKSpriteNode {
        disc(radius: radius, strength: 0.82) { context in
            switch press {
            case .jump:
                line(context, [pt(-13, 3), pt(0, -13), pt(13, 3)], Theme.ink, width: 6)
                line(context, [pt(0, -10), pt(0, 16)], Theme.ink, width: 6)
            case .attack:
                line(context, [pt(-13, 13), pt(14, -14)], Theme.red, width: 5)
                line(context, [pt(-13, 2), pt(-2, 13)], Theme.ink, width: 5)
            case .restart:
                context.setStrokeColor(Theme.ink.cgColor)
                context.setLineWidth(3)
                context.addArc(center: .zero, radius: 8, startAngle: -0.6, endAngle: 4.2, clockwise: false)
                context.strokePath()
                fill(context, [pt(2, -7), pt(12, -8), pt(8, 2)], Theme.ink)
            case .pause:
                for x in [-5, 5] as [CGFloat] { line(context, [pt(x, -7), pt(x, 7)], Theme.ink, width: 4.5) }
            case .slam, .ultimate:
                break
            }
        }
    }

    /// The ring of the ultimate: three strokes of a storm, on gold once it is ready.
    static func stormButton(radius: CGFloat, isFull: Bool) -> SKSpriteNode {
        disc(radius: radius, strength: isFull ? 1 : 0.72, color: isFull ? Theme.gold : Theme.torn) { context in
            for shift in [-7, 0, 7] as [CGFloat] {
                let stroke = [pt(-9 + shift * 0.4, 9 + shift * 0.4), pt(9 + shift * 0.4, -9 + shift * 0.8)]
                line(context, stroke, Theme.ink.faded(isFull ? 1 : 0.45), width: 3.5)
            }
        }
    }

    // MARK: The numbers of a combo

    static let countSize = CGSize(width: 40, height: 52)
    private static let countGlyphs = "0123456789×".map(String.init)
    private static let countFont = UIFont(name: Theme.boldFont, size: 36) ?? .boldSystemFont(ofSize: 36)
    /// 0 to 9, and the cross at 10.
    static let countWidths = countGlyphs.map { NSString(string: $0).size(withAttributes: [.font: countFont]).width + 1 }
    static let countRims = countGlyphs.map { countTexture($0, Theme.torn, rim: 8) }
    static let countPlain = countGlyphs.map { countTexture($0, Theme.red, rim: 0) }
    static let countBig = countGlyphs.map { countTexture($0, UIColor(hex: 0xA8650C), rim: 0) }

    private static func countTexture(_ glyph: String, _ color: UIColor, rim: CGFloat) -> SKTexture {
        texture(size: countSize, scale: 3) { context in
            let text = NSString(string: glyph)
            var looks: [NSAttributedString.Key: Any] = [.font: countFont, .foregroundColor: color]
            let size = text.size(withAttributes: looks)
            if rim > 0 {
                // In percent of the size of the font.
                looks[.strokeWidth] = rim / countFont.pointSize * 100
                looks[.strokeColor] = color
            }
            context.setLineJoin(.round)
            text.draw(at: pt((countSize.width - size.width) / 2, (countSize.height - size.height) / 2), withAttributes: looks)
        }
    }

    static func arrow(way: CGFloat, radius: CGFloat) -> SKSpriteNode {
        disc(radius: radius, strength: 0.8) { context in
            line(context, [pt(-way * 5, -13), pt(way * 9, 0), pt(-way * 5, 13)], Theme.ink, width: 6)
        }
    }

    /// The track under the steering thumb.
    static func thumbTrack() -> SKSpriteNode {
        let node = sprite(size: CGSize(width: 120, height: 34), scale: 3) { context in
            context.translateBy(x: 60, y: 17)
            line(context, [pt(-40, 0), pt(40, 0)], Theme.torn.faded(0.55), width: 30)
            for way in [-1, 1] as [CGFloat] {
                line(context, [pt(way * 40, -6), pt(way * 47, 0), pt(way * 40, 6)], Theme.ink, width: 3.5)
            }
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    static func thumbKnob() -> SKSpriteNode { disc(radius: 19, strength: 0.9) { _ in } }

    private static func disc(radius: CGFloat, strength: CGFloat, color: UIColor = Theme.torn, draw: (CGContext) -> Void) -> SKSpriteNode {
        let side = radius * 2 + 4
        let node = sprite(size: CGSize(width: side, height: side), scale: 3) { context in
            context.translateBy(x: side / 2, y: side / 2)
            fillCircle(context, .zero, radius, color.faded(strength))
            context.setStrokeColor(Theme.ink.cgColor)
            context.setLineWidth(2)
            context.strokeEllipse(in: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
            draw(context)
        }
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        return node
    }

    // MARK: Drawing helpers

    /// A picture whose top left corner is the position of the node.
    private static func sprite(
        size: CGSize, scale: CGFloat, opaque: Bool = false, draw: (CGContext) -> Void
    ) -> SKSpriteNode {
        let node = SKSpriteNode(texture: texture(size: size, scale: scale, opaque: opaque, draw: draw), size: size)
        node.anchorPoint = CGPoint(x: 0, y: 1)
        return node
    }

    private static func texture(
        size: CGSize, scale: CGFloat, opaque: Bool = false, draw: (CGContext) -> Void
    ) -> SKTexture {
        SKTexture(image: image(size: size, scale: scale, opaque: opaque, draw: draw))
    }

    private static func image(size: CGSize, scale: CGFloat, opaque: Bool = false, draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        // All colors are plain ones, so no picture needs the double memory of wide color.
        format.preferredRange = .standard
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
    }

    private static func fibres(_ context: CGContext, _ box: CGRect, seed: UInt64, strength: CGFloat) {
        var random = PaperRandom(seed: seed)
        for _ in 0..<Int(box.width * box.height / 420) {
            let start = pt(box.minX + random.next() * box.width, box.minY + random.next() * box.height)
            let turn = random.next() * 2 * .pi, long = 3 + random.next() * 11
            let isLight = random.next() < 0.55
            context.setStrokeColor((isLight ? Theme.torn.faded(0.13 * strength) : Theme.shadow.faded(0.09 * strength)).cgColor)
            context.setLineWidth(0.5 + random.next() * 0.6)
            context.move(to: start)
            context.addQuadCurve(
                to: pt(start.x + cos(turn + 0.6) * long * 1.5, start.y + sin(turn + 0.6) * long * 1.5),
                control: pt(start.x + cos(turn) * long, start.y + sin(turn) * long)
            )
            context.strokePath()
        }
    }

    static func fill(_ context: CGContext, _ points: [CGPoint], _ color: UIColor) {
        context.setFillColor(color.cgColor)
        context.addLines(between: points)
        context.fillPath()
    }

    static func fillCircle(_ context: CGContext, _ center: CGPoint, _ radius: CGFloat, _ color: UIColor) {
        context.setFillColor(color.cgColor)
        context.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    static func line(_ context: CGContext, _ points: [CGPoint], _ color: UIColor, width: CGFloat) {
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addLines(between: points)
        context.strokePath()
    }

    private static func fillGradient(_ context: CGContext, _ box: CGRect, _ from: UIColor, _ to: UIColor, length: CGFloat) {
        let colors = [from.cgColor, to.cgColor] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
        context.saveGState()
        context.clip(to: box)
        context.drawLinearGradient(gradient, start: box.origin, end: pt(box.minX, box.minY + length), options: .drawsAfterEndLocation)
        context.restoreGState()
    }
}

/// Repeatable randomness, so the paper looks the same in every run.
struct PaperRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// From 0 up to 1.
    mutating func next() -> CGFloat {
        state = (state * 1_664_525 + 1_013_904_223) % 4_294_967_296
        return CGFloat(state) / 4_294_967_296
    }
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
