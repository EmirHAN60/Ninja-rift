import SpriteKit

/// The paper of Endless mode. Every block is cut from a few ready pictures, so a new section costs only a handful of sprites.
final class SectionLayer: SKNode {
    private final class Section {
        let node = SKNode()
        var inks: [InkNode] = []
        /// The part of the screen that slides up when it is cut, and the part that sinks.
        var doorTop: [SKSpriteNode] = []
        var doorFoot: [SKSpriteNode] = []
        var isShut = false
    }

    private static let doorTime = 0.45
    private let lights: RiftLights
    private var sections: [Int: Section] = [:]
    /// The gold edges of the ground.
    private let grips = SKNode()
    /// Behind the last section the paper ends.
    private let end = SKSpriteNode(color: Theme.ink, size: CGSize(width: 1400, height: 3000))
    private let endEdge = SKSpriteNode(color: Theme.torn, size: CGSize(width: 5, height: 3000))
    private var shown = 0

    init(lights: RiftLights) {
        self.lights = lights
        super.init()
        SKTexture.preload([PaperArt.gripTexture]) {}
        grips.zPosition = 1
        addChild(grips)
        for node in [end, endEdge] {
            node.anchorPoint = CGPoint(x: 1, y: 0.5)
            node.zPosition = 3
            addChild(node)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    var spriteCount: Int { sections.values.reduce(grips.children.count) { $0 + $1.node.children.count } }

    func reset() {
        sections.values.forEach { $0.node.removeFromParent() }
        sections = [:]
        shown = 0
    }

    /// Returns whether sections came or went.
    func show(_ player: PlayerController, clock: CGFloat, camera: CGPoint, width: CGFloat) -> Bool {
        for section in player.sections where section.door == nil { open(sections[section.id]) }
        for ink in sections.values.flatMap(\.inks) where ink.position.x > camera.x - 400 && ink.position.x < camera.x + width {
            ink.update(clock: clock)
        }
        guard shown != player.sectionCount, let first = player.sections.first else { return false }
        shown = player.sectionCount
        for (id, section) in sections where id < first.id {
            section.node.removeFromParent()
            sections[id] = nil
        }
        for section in player.sections where sections[section.id] == nil {
            let new = make(section)
            sections[section.id] = new
            addChild(new.node)
        }
        showGrips(player.sections)
        end.position = pt(first.x - 5, first.y)
        endEdge.position = pt(first.x, first.y)
        return true
    }

    private func make(_ section: PlacedSection) -> Section {
        let new = Section(), textures = lights.light(section.theme).parts
        for solid in section.solids { add(solid, textures, to: new.node) }
        for ink in section.ink {
            let node = InkNode(ink)
            node.zPosition = Layer.ink - Layer.solid
            node.update(clock: 0)
            new.node.addChild(node)
            new.inks.append(node)
        }
        guard let door = section.door else { return new }
        new.isShut = true
        let pad = PaperArt.partPad, size = PaperArt.Part.door.size, wide = size.width + pad * 2
        let left = CGFloat(door.left) - pad, foot = CGFloat(door.bottom)
        new.doorTop = [
            piece(.door, textures, CGRect(x: 0, y: 0, width: wide, height: pad + size.height), at: pt(left, foot + size.height * 2 + pad)),
            piece(.door, textures, CGRect(x: 0, y: 0, width: wide, height: pad + size.height - 60), at: pt(left, foot + size.height + pad))
        ]
        new.doorFoot = [piece(.door, textures, CGRect(x: 0, y: pad + size.height - 60, width: wide, height: 60), at: pt(left, foot + 60))]
        for node in new.doorTop + new.doorFoot {
            node.zPosition = 2
            new.node.addChild(node)
        }
        return new
    }

    /// The cut screen: its upper part slides up, the lower one sinks, and both fade.
    private func open(_ section: Section?) {
        guard let section, section.isShut else { return }
        section.isShut = false
        for (nodes, way) in [(section.doorTop, 240), (section.doorFoot, -72)] as [([SKSpriteNode], CGFloat)] {
            let move = SKAction.moveBy(x: 0, y: way, duration: Self.doorTime)
            move.timingMode = .easeIn
            nodes.forEach { $0.run(.sequence([.group([move, .fadeOut(withDuration: Self.doorTime)]), .removeFromParent()])) }
        }
        section.doorTop = []
        section.doorFoot = []
    }

    // MARK: Cutting blocks out of the pictures

    /// The left half comes from the left end of the picture and the right half from its right end, so both ends fit.
    /// The top always fits, and so does the torn foot of a wall.
    private func add(_ solid: LevelLayout.Solid, _ textures: [PaperArt.Part: SKTexture], to node: SKNode) {
        let part = PaperArt.Part(solid), full = part.size, pad = PaperArt.partPad
        let width = CGFloat(solid.right - solid.left), height = CGFloat(solid.top - solid.bottom)
        let left = CGFloat(solid.left) - pad, top = CGFloat(solid.top) + pad, half = (width / 2).rounded()
        // Where the picture is cut, and where that piece begins in the block.
        let columns: [(from: CGFloat, width: CGFloat, at: CGFloat)] = width == full.width
            ? [(0, width + pad * 2, 0)]
            : [(0, half + pad, 0), (full.width - (width - half) + pad - 1, width - half + pad + 1, half + pad - 1)]
        let foot: CGFloat = part == .wall && height < full.height ? 30 : 0
        for (order, column) in columns.enumerated() {
            let body = foot > 0 ? pad + height - foot + 1 : height + pad * 2
            let upper = piece(part, textures, CGRect(x: column.from, y: 0, width: column.width, height: body), at: pt(left + column.at, top))
            upper.zPosition = CGFloat(order) * 0.1
            node.addChild(upper)
            guard foot > 0 else { continue }
            let cut = CGRect(x: column.from, y: full.height + pad - foot, width: column.width, height: foot + pad)
            let lower = piece(part, textures, cut, at: pt(left + column.at, CGFloat(solid.bottom) + foot))
            lower.zPosition = 0.2 + CGFloat(order) * 0.1
            node.addChild(lower)
        }
    }

    /// `cut` counts from the top left corner of the picture.
    private func piece(
        _ part: PaperArt.Part, _ textures: [PaperArt.Part: SKTexture], _ cut: CGRect, at place: CGPoint
    ) -> SKSpriteNode {
        let pad = PaperArt.partPad * 2, full = CGSize(width: part.size.width + pad, height: part.size.height + pad)
        return sprite(textures[part] ?? SKTexture(), full, cut, at: place)
    }

    private func sprite(_ texture: SKTexture, _ full: CGSize, _ cut: CGRect, at place: CGPoint) -> SKSpriteNode {
        let area = CGRect(
            x: cut.minX / full.width, y: 1 - cut.maxY / full.height, width: cut.width / full.width, height: cut.height / full.height
        )
        let node = SKSpriteNode(texture: SKTexture(rect: area, in: texture), size: cut.size)
        node.anchorPoint = CGPoint(x: 0, y: 1)
        node.position = place
        return node
    }

    /// Gold wherever nothing lies against the side of the ground.
    private func showGrips(_ placed: [PlacedSection]) {
        grips.removeAllChildren()
        let ground = placed.flatMap(\.solids).filter { PaperArt.Part($0) == .ground }, full = PaperArt.gripSize
        for solid in ground {
            for isRight in [false, true] {
                let edge = isRight ? solid.right : solid.left
                let near = ground.filter { (isRight ? $0.left : $0.right) == edge }.map(\.top).max() ?? -.infinity
                let long = CGFloat(min(Double(full.height), solid.top - max(solid.bottom, near)))
                guard long > 9 else { continue }
                grips.addChild(sprite(
                    PaperArt.gripTexture, full, CGRect(x: 0, y: 9, width: full.width, height: long - 9),
                    at: pt(CGFloat(edge) - (isRight ? full.width : 0), CGFloat(solid.top) - 9)
                ))
            }
        }
    }
}
