import SpriteKit

/// The sky, three layers of hills and the mist of one light.
final class BackdropNode: SKNode {
    private static let height = CGFloat(GameConfig.standard.camera.viewHeight)

    private let sky = SKSpriteNode()
    private let hills: [[SKSpriteNode]]
    private let mist: SKSpriteNode

    init(_ tone: StageTone, ridges: [SKTexture], mist texture: SKTexture) {
        hills = ridges.map { ridge in
            (0..<2).map { _ in
                let node = SKSpriteNode(texture: ridge, size: PaperArt.stripSize)
                node.anchorPoint = .zero
                return node
            }
        }
        mist = SKSpriteNode(texture: texture, size: CGSize(width: 4, height: BackdropNode.height))
        super.init()
        mist.alpha = tone.mistStrength
        for node in [sky, mist] {
            node.anchorPoint = CGPoint(x: 0, y: 1)
            addChild(node)
        }
        hills.joined().forEach(addChild)
        order(isAbove: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    /// A new light lies over the old one until it has come up.
    func order(isAbove: Bool) {
        sky.zPosition = Layer.sky + (isAbove ? 0.5 : 0)
        mist.zPosition = Layer.mist + (isAbove ? 0.9 : 0)
        for (index, pair) in hills.enumerated() {
            pair.forEach { $0.zPosition = isAbove ? Layer.mist + 0.1 + CGFloat(index) * 0.1 : Layer.ridge + CGFloat(index) }
        }
    }

    func fit(_ texture: SKTexture, width: CGFloat) {
        sky.texture = texture
        sky.size = CGSize(width: width.rounded(.up), height: Self.height)
        sky.position = pt(0, Self.height)
        mist.size.width = width
        // A little higher than the view, so a shake never shows its edge.
        mist.yScale = 1.02
        mist.position = pt(0, Self.height + 4)
    }

    /// The farther a layer is, the slower it moves.
    func move(to camera: CGPoint, jolt: CGFloat) {
        let width = PaperArt.stripSize.width, lift = CGFloat(GameConfig.standard.camera.lift)
        for (pair, speed) in zip(hills, [0.1, 0.22, 0.42] as [CGFloat]) {
            var x = -(camera.x * speed).truncatingRemainder(dividingBy: width)
            if x > 0 { x -= width }
            let y = -60 - max(-50, (camera.y + lift) * speed * 0.2)
            for (offset, node) in pair.enumerated() { node.position = pt(x + CGFloat(offset) * width, y + jolt) }
        }
    }
}

/// The pictures of one light of Endless mode.
final class RiftLight {
    let tone: StageTone
    let sky: SKTexture
    let ridges: [SKTexture]
    let mist: SKTexture
    let parts: [PaperArt.Part: SKTexture]

    /// Everything as images. Drawing them takes longer than a frame, but it may happen on any thread.
    fileprivate struct Drawing {
        let sky, mist: UIImage
        let ridges: [UIImage]
        let parts: [PaperArt.Part: UIImage]
        let guards: [PaperArt.EnemyDress: [UIImage]]

        init(_ tone: StageTone, size: CGSize) {
            sky = PaperArt.sky(tone, size: size)
            mist = PaperArt.mist(tone, height: size.height)
            ridges = tone.ridges.indices.map { PaperArt.ridge($0, tone) }
            parts = Dictionary(uniqueKeysWithValues: PaperArt.Part.allCases.map { ($0, PaperArt.part($0, tone)) })
            guards = Dictionary(uniqueKeysWithValues: Self.dresses(tone.accent).map { ($0, PaperArt.enemy($0)) })
        }

        /// Everyone who can step out in this light. A shield and three hits leave room for one plate.
        private static func dresses(_ accent: UIColor?) -> [PaperArt.EnemyDress] {
            let roles: [(role: EnemyRole, plates: Int)] = [(.sword, 2), (.spear, 2), (.archer, 2), (.shield, 1)]
            return roles.flatMap { part in
                (0...part.plates).map { PaperArt.EnemyDress(role: part.role, plates: $0, accent: accent) }
            } + [PaperArt.EnemyDress(role: .shield, isTorn: true, accent: accent)]
        }
    }

    fileprivate init(_ tone: StageTone, _ drawing: Drawing) {
        self.tone = tone
        sky = SKTexture(image: drawing.sky)
        ridges = drawing.ridges.map { SKTexture(image: $0) }
        mist = SKTexture(image: drawing.mist)
        parts = drawing.parts.mapValues { SKTexture(image: $0) }
        let guards = drawing.guards.flatMap { PaperArt.keepEnemy($0.key, $0.value) }
        SKTexture.preload([sky, mist] + ridges + Array(parts.values) + guards) {}
    }
}

/// The lights of Endless mode. Only those in use are kept, and the next one is drawn ahead beside the main thread.
final class RiftLights {
    /// Filled on the queue, and read only after the item has finished.
    private final class Result {
        var drawing: RiftLight.Drawing?
    }

    private let queue = DispatchQueue(label: "rift.lights", qos: .utility)
    private var size: CGSize
    private var ready: [Int: RiftLight] = [:]
    private var works: [Int: (item: DispatchWorkItem, result: Result)] = [:]

    init(size: CGSize) { self.size = size }

    /// A sky for another size of the view.
    func fit(_ size: CGSize) {
        guard self.size != size else { return }
        self.size = size
        ready = [:]
        works = [:]
    }

    /// Waits only when the light was not drawn ahead.
    func light(_ theme: Int) -> RiftLight {
        let index = StageTone.riftIndex(theme)
        if let light = ready[index] { return light }
        prepare(theme)
        works[index]?.item.wait()
        return finish(index) ?? RiftLight(StageTone.rift[index], RiftLight.Drawing(StageTone.rift[index], size: size))
    }

    func prepare(_ theme: Int) {
        let index = StageTone.riftIndex(theme)
        guard ready[index] == nil, works[index] == nil else { return }
        let result = Result(), size = size, tone = StageTone.rift[index]
        let item = DispatchWorkItem { result.drawing = RiftLight.Drawing(tone, size: size) }
        works[index] = (item, result)
        queue.async(execute: item)
    }

    /// Takes over what is drawn, and forgets every light that is not among `themes`.
    func keep(_ themes: [Int]) {
        for (index, work) in works where work.item.wait(timeout: .now()) == .success { finish(index) }
        let used = Set(themes.map(StageTone.riftIndex))
        for (index, light) in ready where !used.contains(index) {
            ready[index] = nil
            if let accent = light.tone.accent { PaperArt.forgetEnemies(in: accent) }
        }
    }

    @discardableResult
    private func finish(_ index: Int) -> RiftLight? {
        guard let drawing = works.removeValue(forKey: index)?.result.drawing else { return nil }
        let light = RiftLight(StageTone.rift[index], drawing)
        ready[index] = light
        return light
    }
}
