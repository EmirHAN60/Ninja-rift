import SpriteKit

/// Runs the rules, moves the view and shows what happened. The rules themselves are in `PlayerController`.
final class LevelScene: SKScene {
    let router: InputRouter
    /// Called once the result can be shown, and when the pause button was pressed.
    var onFinish: (PlayerController) -> Void = { _ in }
    var onPause: () -> Void = {}
    var onSound: (Sound) -> Void = { _ in }
    /// Out of hearts, while `canRevive` says that a second chance can be offered.
    var onDown: () -> Void = {}
    var canRevive: () -> Bool = { false }
    /// Pause: everything keeps still and nothing that was held goes on by itself.
    var isHeld = false {
        didSet {
            router.releaseAll()
            // A pause right after the start does not leave the curtain half open.
            if isHeld { curtainShare = 0 }
            showCurtain()
        }
    }
    var isPlaying: Bool { hasStarted && !isPreview && !player.isDown && !player.isOver && player.movement != .cleared }
    /// The shop: the ninja stands beside the list, large, and shows its slashes.
    let isPreview: Bool
    private var nextSwing = 0.6
    private let player: PlayerController
    #if DEBUG
    let probe = TouchProbe()
    /// For the tests: every place is still a real number.
    var isIntact: Bool { player.x.isFinite && player.y.isFinite && camera2D.x.isFinite && camera2D.y.isFinite }
    #endif
    private let config: GameConfig

    /// Holds everything at 420 units of height, whatever the size of the screen.
    private let stage = SKNode()
    private let world = SKNode()
    private let ninja: NinjaNode
    private let effects: EffectsLayer
    private let target: TargetNode?
    private let enemies: [EnemyNode]
    private let tears: [TearNode]
    private let lanterns: [LanternNode]
    private let inks: [InkNode]
    /// The growing paper of Endless mode.
    private let sections: SectionLayer?
    private let tone: StageTone
    /// Only in Endless mode: its lights, the one that is shown, and the next one while it comes up.
    private let lights: RiftLights?
    private var shownTheme = 0
    private var rising: (node: BackdropNode, theme: Int, share: CGFloat)?
    private static let lightTime: CGFloat = 3
    /// Covers the view at once at a start and after a fall, and slides away: 1 is shut.
    private var curtain: SKSpriteNode?
    private var curtainShare: CGFloat = 0
    /// Everything that is fixed to the screen. It fades in at the start and out at the gate.
    private let display = SKNode()
    private var backdrop: BackdropNode
    private let thumbTrack = PaperArt.thumbTrack()
    private let thumbKnob = PaperArt.thumbKnob()
    private var buttons: [SKSpriteNode] = []
    private var signs: [SKNode] = []
    private var arrows: [SKSpriteNode] = []
    private let flying: [SKSpriteNode]

    private var viewWidth: CGFloat = 800
    private var restingThumb = CGPoint.zero
    private var hasStarted = false
    private var lastTime: TimeInterval?
    private var spareTime = 0.0
    private var clock: CGFloat = 0
    private var previous = CGPoint.zero
    private var camera2D = CGPoint.zero
    private var floorY: CGFloat = 0
    /// How far the view looks to the side the ninja faces.
    private var look: CGFloat = 0
    /// How far it looks up during a climb, or down during a fall.
    private var lead: CGFloat = 0
    /// The middle of the shaft that the ninja climbs, as long as it climbs.
    private var shaft: CGFloat?
    private let comboTag = ComboNode()
    /// Hearts, score and name, only in a stage.
    private let status: StatusNode?
    private let oniBar = OniBarNode()
    private let seal: SKSpriteNode?
    private let waves = (0..<4).map { _ in PaperArt.wave() }
    private let arcs = ArcLayer()
    private let storm: StormNode
    /// Behind the fighters while the ultimate is drawn.
    private let dark = SKSpriteNode(color: Theme.ink, size: .zero)
    private let popups = PopupLayer()
    /// Not in the chain test, which stays as it is.
    private var meter: MeterNode?
    private let notice = NoticeNode()
    /// How long an Endless run is over.
    private var overTime = 0.0
    private var shake = (time: CGFloat(0), size: CGFloat(0))

    #if DEBUG
    private let demo = DemoPilot()
    private lazy var runner = DemoPilot()

    /// For the tests: one frame of a scripted player, and everything that is on the stage.
    func playTestFrame(_ frame: Int) { advance(1.0 / 60, input: runner.runInput(for: player, frame)) }
    var nodeCount: Int {
        func count(_ node: SKNode) -> Int { node.children.reduce(1) { $0 + count($1) } }
        return count(self)
    }
    #endif

    init(config: GameConfig = .standard, level: LevelLayout, size: CGSize, isPreview: Bool = false) {
        self.config = config
        self.isPreview = isPreview
        router = InputRouter(config: config.input)
        player = PlayerController(config: config, level: level)
        let tone = StageTone.of(level)
        self.tone = tone
        ninja = NinjaNode(ghosts: config.dash.trailMost, color: tone.ghost)
        effects = EffectsLayer(level: level)
        target = level.target.map(TargetNode.init)
        let spots = level.isEndless
            ? Array(repeating: LevelLayout.EnemySpot(x: 0, y: 0), count: config.rift.slots) : level.enemies
        enemies = spots.map { $0.role == .oni ? OniNode(at: $0) : EnemyNode(at: $0, hunts: level.isEndless) }
        seal = level.enemies.contains { $0.role == .oni } ? PaperArt.gateSeal() : nil
        tears = spots.map(TearNode.init)
        storm = StormNode(rules: config.ultimate)
        lanterns = level.lanterns.map(LanternNode.init)
        inks = level.ink.map(InkNode.init)
        let lights = level.isEndless ? RiftLights(size: LevelScene.skySize(size)) : nil
        self.lights = lights
        if let lights {
            sections = SectionLayer(lights: lights)
            backdrop = LevelScene.backdrop(lights.light(0))
        } else {
            sections = nil
            backdrop = BackdropNode(
                tone, ridges: tone.ridges.indices.map { SKTexture(image: PaperArt.ridge($0, tone)) },
                mist: SKTexture(image: PaperArt.mist(tone, height: CGFloat(config.camera.viewHeight)))
            )
        }
        flying = (0..<config.arrow.most).map { _ in PaperArt.flyingArrow() }
        status = level.hasHearts
            ? StatusNode(name: level.stage.map { L10n.stageName($0.number) }, hearts: config.hearts.most) : nil
        super.init(size: size)
        // Drawn before the run, so no picture is made in the middle of a fight.
        _ = (PaperArt.countRims, PaperArt.countPlain, PaperArt.countBig)
        for role in Set(level.enemies.map(\.role)) { _ = PaperArt.enemyTextures(PaperArt.EnemyDress(role: role)) }
        if level.enemies.contains(where: { $0.role == .shield }) {
            _ = PaperArt.enemyTextures(PaperArt.EnemyDress(role: .shield, isTorn: true))
        }
        notice.show(L10n.ultimateReady) // Hidden again by build().
        scaleMode = .resizeFill
        backgroundColor = tone.skyLow
        build(level)
        resetView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("The scene is created in code") }

    // MARK: Building

    private func build(_ level: LevelLayout) {
        addChild(stage)
        stage.addChild(world)
        defer { if isPreview { signs.forEach { $0.isHidden = true } } }
        stage.addChild(backdrop)
        for (index, solid) in level.solids.enumerated() {
            let bordersInk = level.ink.contains { $0.left <= solid.right && solid.right < $0.right }
            place(PaperArt.solid(solid, tone, bordersInk: bordersInk, seed: UInt64(20 + index)), at: .zero, Layer.solid)
        }
        if let finish = level.finish {
            place(PaperArt.gate(), at: pt(finish.x + 40, finish.y), Layer.gate)
            if let seal { place(seal, at: pt(finish.x + 40, finish.y), Layer.gate + 1) }
        }
        if level.returnAfter != nil {
            place(SignNode(title: L10n.signDash, how: L10n.signAttackHow), at: pt(200, 0), Layer.sign)
        } else if level.stage?.number == 1 {
            place(SignNode(title: L10n.signAttack, how: L10n.signAttackHow), at: pt(390, 0), Layer.sign)
            place(SignNode(title: L10n.signWalls, how: L10n.signWallsHow), at: pt(930, 0), Layer.sign)
            place(SignNode(title: L10n.signSlam, how: L10n.signSlamHow), at: pt(1640, 400), Layer.sign)
            place(SignNode(title: L10n.signInk, how: L10n.signWallsHow), at: pt(2370, 400), Layer.sign)
        } else if level.stage?.number == 2 {
            place(SignNode(title: L10n.signSpear, how: L10n.signSpearHow), at: pt(450, 0), Layer.sign)
            place(SignNode(title: L10n.signArcher, how: L10n.signArcherHow), at: pt(1010, 0), Layer.sign)
            place(SignNode(title: L10n.signShield, how: L10n.signShieldHow), at: pt(5010, 380), Layer.sign)
        } else if level.stage?.number == 5 {
            place(SignNode(title: L10n.signOni, how: L10n.signOniHow), at: pt(230, 0), Layer.sign)
        }
        if let target { place(target, at: target.position, Layer.target) }
        enemies.forEach { place($0, at: $0.position, Layer.target) }
        if !level.isReady { tears.forEach { place($0, at: $0.position, Layer.tear) } }
        lanterns.forEach { place($0, at: $0.position, Layer.lantern) }
        inks.forEach { place($0, at: $0.position, Layer.ink) }
        if let sections { place(sections, at: .zero, Layer.solid) }
        waves.forEach { place($0, at: .zero, Layer.arrow) }
        flying.forEach { place($0, at: .zero, Layer.arrow) }
        place(ninja, at: .zero, Layer.ninja)
        place(effects, at: .zero, 0)
        place(arcs, at: .zero, Layer.inkArc)
        place(storm, at: .zero, Layer.storm)
        dark.anchorPoint = .zero
        dark.zPosition = Layer.dark
        dark.isHidden = true
        stage.addChild(dark)
        popups.zPosition = Layer.popups
        stage.addChild(popups)
        notice.reset()
        notice.zPosition = 0.5
        display.addChild(notice)
        display.zPosition = Layer.buttons
        display.alpha = 0
        stage.addChild(display)
        display.addChild(comboTag)
        if let status { display.addChild(status) }
        display.addChild(oniBar)
        thumbKnob.zPosition = 0.1
        display.addChild(thumbTrack)
        display.addChild(thumbKnob)
    }

    private func place(_ node: SKNode, at position: CGPoint, _ layer: CGFloat) {
        node.position = position
        node.zPosition = layer
        if layer == Layer.sign { signs.append(node) }
        world.addChild(node)
    }

    /// Fits the scene to the screen. `insets` keep the buttons away from the notch and the home bar.
    func arrange(size: CGSize, insets: UIEdgeInsets) {
        self.size = size
        let scale = size.height / CGFloat(config.camera.viewHeight)
        stage.setScale(scale)
        viewWidth = size.width / scale

        if let lights {
            lights.fit(Self.skySize(size))
            showLight()
        } else {
            backdrop.fit(SKTexture(image: PaperArt.sky(tone, size: Self.skySize(size))), width: viewWidth)
        }

        curtain?.removeFromParent()
        let newCurtain = PaperArt.curtain(size: CGSize(width: viewWidth.rounded(.up) + 60, height: CGFloat(config.camera.viewHeight)))
        newCurtain.zPosition = Layer.veil
        stage.addChild(newCurtain)
        curtain = newCurtain
        showCurtain()

        let right = Double(viewWidth - insets.right / scale)
        let bottom = config.camera.viewHeight - Double(insets.bottom / scale) / 2
        let top = Double(insets.top / scale)
        router.viewWidth = Double(viewWidth)
        router.buttons = [
            InputRouter.Button(press: .jump, x: right - 62, y: bottom - 66, radius: 38, reach: 50),
            InputRouter.Button(press: .attack, x: right - 158, y: bottom - 58, radius: 34, reach: 46),
            InputRouter.Button(press: .restart, x: right - 34, y: top + 34, radius: 19, reach: 28),
            InputRouter.Button(press: .pause, x: right - 92, y: top + 34, radius: 19, reach: 28)
        ]
        let ring = InputRouter.Button(press: .ultimate, x: right - 116, y: bottom - 140, radius: 29, reach: 38)
        if hasMeter { router.buttons.append(ring) }
        let left = Double(insets.left / scale)
        router.arrows = config.input.mouseArrows ? [
            InputRouter.Arrow(way: -1, x: left + 58, y: bottom - 56, radius: 36, reach: 44),
            InputRouter.Arrow(way: 1, x: left + 158, y: bottom - 56, radius: 36, reach: 44)
        ] : []
        let high = CGFloat(config.camera.viewHeight - top)
        comboTag.position = pt(CGFloat(left) + 18, high - 18)
        status?.position = pt(viewWidth / 2, high - 14)
        oniBar.position = pt(viewWidth / 2, high - 56)
        notice.position = pt(viewWidth / 2, high - 92)
        dark.size = CGSize(width: viewWidth, height: CGFloat(config.camera.viewHeight))
        popups.room = PopupLayer.Room(
            left: CGFloat(left), right: CGFloat(right), top: high - (player.level.isEndless ? 108 : 78)
        )
        restingThumb = pt(CGFloat(left) + 92, CGFloat(config.camera.viewHeight - bottom) + 60)
        buttons.forEach { $0.removeFromParent() }
        meter?.removeFromParent()
        if hasMeter {
            let node = MeterNode(radius: CGFloat(ring.radius))
            node.position = pt(CGFloat(ring.x), CGFloat(config.camera.viewHeight - ring.y))
            display.addChild(node)
            meter = node
        }
        buttons = router.buttons.filter { $0.press != .ultimate }.map { button in
            let node = PaperArt.button(button.press, radius: CGFloat(button.radius))
            node.position = pt(CGFloat(button.x), CGFloat(config.camera.viewHeight - button.y))
            display.addChild(node)
            return node
        }
        arrows.forEach { $0.removeFromParent() }
        arrows = router.arrows.map { arrow in
            let node = PaperArt.arrow(way: CGFloat(arrow.way), radius: CGFloat(arrow.radius))
            node.position = pt(CGFloat(arrow.x), CGFloat(config.camera.viewHeight - arrow.y))
            display.addChild(node)
            return node
        }
        // The mouse arrows take the place of the thumb track.
        [thumbTrack, thumbKnob].forEach { $0.isHidden = !arrows.isEmpty }
        placeCamera()
    }

    /// The view in the units of the stage.
    private static func skySize(_ size: CGSize) -> CGSize {
        let height = CGFloat(GameConfig.standard.camera.viewHeight)
        return CGSize(width: max(1, size.width * height / max(1, size.height)).rounded(.up), height: height)
    }

    // MARK: Light

    private static func backdrop(_ light: RiftLight) -> BackdropNode {
        BackdropNode(light.tone, ridges: light.ridges, mist: light.mist)
    }

    /// The light the ninja runs in, at once.
    private func showLight() {
        guard let lights else { return }
        rising?.node.removeFromParent()
        rising = nil
        backdrop.removeFromParent()
        let light = lights.light(player.theme)
        backdrop = Self.backdrop(light)
        backdrop.fit(light.sky, width: viewWidth)
        stage.addChild(backdrop)
        shownTheme = player.theme
        ninja.setGhost(light.tone.ghost)
    }

    /// Endless mode: a new light comes up slowly over the old one, and the one after it is drawn ahead.
    private func updateLight(_ elapsed: CGFloat) {
        guard let lights else { return }
        if rising == nil, player.theme != shownTheme {
            let light = lights.light(player.theme), node = Self.backdrop(light)
            node.fit(light.sky, width: viewWidth)
            node.order(isAbove: true)
            node.alpha = 0
            stage.addChild(node)
            rising = (node, player.theme, 0)
        }
        if var next = rising {
            next.share += elapsed / Self.lightTime
            next.node.alpha = min(1, next.share)
            rising = next
            if next.share >= 1 {
                backdrop.removeFromParent()
                backdrop = next.node
                backdrop.order(isAbove: false)
                shownTheme = next.theme
                rising = nil
                ninja.setGhost(StageTone.rift[StageTone.riftIndex(shownTheme)].ghost)
            }
        }
        lights.prepare(player.theme + 1)
        var used = [shownTheme, player.theme, player.theme + 1]
        used += player.sections.map(\.theme)
        for enemy in player.enemies where enemy.phase != .hidden && enemy.phase != .cut { used.append(enemy.theme) }
        if player.isOver {
            // The next run begins in the first light.
            lights.prepare(0)
            used.append(0)
        }
        lights.keep(used)
    }

    private var hasMeter: Bool { !player.level.isReady && !isPreview }

    /// Puts clothes and a blade on. It changes only the picture.
    /// In the shop: the next slash comes without a wait.
    func swingNow() { nextSwing = 0 }

    func wear(_ outfit: Outfit, _ blade: Blade) {
        ninja.wear(outfit, blade)
        arcs.blade = blade
        storm.blade = blade
        effects.blade = blade
    }

    /// The answer to `onDown`: the ninja stands up in place, or goes back to the lantern.
    func answerRevive(_ isGranted: Bool) {
        guard player.isDown else { return }
        player.revive(isGranted: isGranted)
        isHeld = false
        if isGranted { effects.sparks(at: pt(CGFloat(player.x), CGFloat(player.y) + 30), count: 15, speed: 200) }
    }

    // MARK: Start and restart

    func startRun() {
        // Another way every time.
        player.seed = Int.random(in: 1...2_147_483_646)
        #if DEBUG
        if demo.isActive { player.seed = 1 }
        #endif
        player.restart()
        overTime = 0
        #if DEBUG
        probe.clear()
        #endif
        hasStarted = true
        if isHeld { isHeld = false }
        router.clearPresses()
        spareTime = 0
        resetView()
        curtainShare = isPreview ? 0 : 1
        showCurtain()
        display.alpha = 0
    }

    /// Back to the still level behind the main menu.
    func stopRun() {
        startRun()
        hasStarted = false
    }

    private func resetView() {
        previous = pt(player.x, player.y)
        target?.reset()
        enemies.forEach { $0.reset() }
        tears.forEach { $0.reset() }
        lanterns.forEach { $0.setLit(false) }
        sections?.reset()
        if shownTheme != player.theme || rising != nil { showLight() }
        showSections()
        effects.reset()
        arcs.reset()
        popups.reset()
        notice.reset()
        ninja.reset(at: previous)
        shake = (0, 0)
        placeCamera()
    }

    /// With reduced motion the curtain only fades.
    private func showCurtain() {
        guard let curtain else { return }
        curtain.isHidden = curtainShare == 0
        let isCalm = UIAccessibility.isReduceMotionEnabled
        let open = isCalm ? 0 : 1 - curtainShare * curtainShare
        curtain.alpha = isCalm ? curtainShare : 1
        curtain.position = pt((viewWidth + 60) * open - 50, CGFloat(config.camera.viewHeight))
    }

    // MARK: Every frame

    override func update(_ currentTime: TimeInterval) {
        #if DEBUG
        // From the second frame on, the first one has been drawn.
        if lastTime != nil { TouchProbe.noteFirstFrame() }
        #endif
        let elapsed = min(0.05, max(0, currentTime - (lastTime ?? currentTime)))
        lastTime = currentTime
        guard !isHeld else { return }
        if hasStarted, router.takeRestart() { startRun() }
        if router.takePause(), isPlaying {
            onPause()
            return
        }
        #if DEBUG
        if demo.isActive {
            demo.play(player, advance: { advance(1.0 / 60, input: $0) })
            if demo.endsInPause { onPause() }
            return
        }
        #endif
        if isPreview {
            nextSwing -= elapsed
            advance(elapsed, input: PlayerInput(attack: nextSwing <= 0))
            return
        }
        advance(elapsed, input: nil)
    }

    private func advance(_ elapsed: Double, input: PlayerInput?) {
        clock += CGFloat(elapsed)
        if hasStarted {
            spareTime += elapsed
            var given = input
            while spareTime >= config.tick {
                spareTime -= config.tick
                let couldRestart = player.canRestart
                previous = pt(player.x, player.y)
                player.visible = VisibleArea(
                    left: Double(camera2D.x), right: Double(camera2D.x + viewWidth),
                    bottom: Double(camera2D.y), top: Double(camera2D.y) + config.camera.viewHeight
                )
                let wasDashing = player.movement == .dash
                let now = given ?? router.take()
                // Scripted runs for screenshots never ask.
                #if DEBUG
                let isScripted = given != nil && !demo.wantsRevive
                #else
                let isScripted = given != nil
                #endif
                player.offersRevive = !isScripted && player.level.hasHearts && canRevive()
                player.step(now)
                #if DEBUG
                probe.note(player, steer: now.steer, fingers: router.fingers)
                #endif
                ninja.leaveTrail(player, from: previous, wasDashing: wasDashing)
                given = given.map { PlayerInput(steer: $0.steer) }
                player.events.forEach(react)
                if player.canRestart, !couldRestart { onFinish(player) }
                if player.isDown {
                    onDown()
                    break
                }
            }
            if player.isOver, overTime < 0.7 {
                overTime += elapsed
                if overTime >= 0.7 { onFinish(player) }
            }
        }
        let share = hasStarted ? CGFloat(spareTime / config.tick) : 1
        let shown = pt(
            previous.x + (CGFloat(player.x) - previous.x) * share,
            previous.y + (CGFloat(player.y) - previous.y) * share
        )
        let step = CGFloat(elapsed)
        ninja.show(player, at: shown, elapsed: step, clock: clock)
        target?.update(step)
        for (index, enemy) in player.enemies.enumerated() {
            enemies[index].update(enemy, times: config.entrance, elapsed: step)
            tears[index].update(enemy, times: config.entrance, elapsed: step)
        }
        for ink in inks where abs(ink.position.x - camera2D.x - viewWidth / 2) < viewWidth + 900 { ink.update(clock: clock) }
        showSections()
        updateLight(step)
        curtainShare = max(0, curtainShare - step / 0.4)
        showCurtain()
        display.alpha = max(0, min(1, display.alpha + (isPlaying ? step : -step) / 0.25))
        showControls()
        for (index, node) in flying.enumerated() {
            node.isHidden = index >= player.arrows.count
            guard !node.isHidden else { continue }
            let arrow = player.arrows[index]
            node.position = pt(CGFloat(arrow.x), CGFloat(arrow.y))
            node.xScale = CGFloat(arrow.way)
        }
        comboTag.show(player)
        meter?.show(player, clock: clock)
        notice.update(step)
        arcs.update(step)
        storm.show(player)
        dark.isHidden = player.ultimate == nil
        dark.alpha = player.ultimate.map { storm.darkness(at: $0) } ?? 0
        for (index, node) in waves.enumerated() {
            node.isHidden = index >= player.waves.count
            guard !node.isHidden else { continue }
            let wave = player.waves[index]
            node.position = pt(CGFloat(wave.x), CGFloat(wave.y))
            node.xScale = CGFloat(wave.way)
        }
        seal?.isHidden = player.isGateOpen
        status?.show(player)
        oniBar.show(player)
        effects.update(step)
        moveCamera(step)
        popups.update(step, camera: camera2D)
    }

    private func showSections() {
        guard let sections, sections.show(player, clock: clock, camera: camera2D, width: viewWidth) else { return }
        effects.level = player.level
    }

    private func showControls() {
        let height = CGFloat(config.camera.viewHeight)
        let thumb = router.thumb
        let middle = thumb.map { pt(CGFloat($0.x), height - CGFloat($0.y)) } ?? restingThumb
        thumbTrack.position = middle
        thumbKnob.position = pt(middle.x + CGFloat(thumb?.steer ?? 0) * 40, middle.y)
        for (node, arrow) in zip(arrows, router.arrows) { node.alpha = router.pointedWay == arrow.way ? 1 : 0.7 }
    }

    private func react(_ event: PlayerEvent) {
        #if DEBUG
        demo.note(event)
        #endif
        if isPreview { swung(event) } else { hear(event) }
        if event.combo > 0 {
            popups.add(event.combo, at: pt(CGFloat(event.x + player.facing * 24), CGFloat(event.y + (player.oni == nil ? 100 : 128))))
        }
        let isDashHit = [.enemyCut, .shieldTorn, .armorHit, .armorBroken, .oniHit, .clanged].contains(event.kind) && player.movement == .dash
        if isDashHit, player.ultimate == nil, player.level.moves, !player.isWallCut { arcs.start(player) }
        let x = CGFloat(event.x), y = CGFloat(event.y), side = CGFloat(event.side), up = CGFloat.pi / 2
        switch event.kind {
        case .jumped:
            effects.blot(at: pt(x, y + 2), count: 5, speed: 70, color: Theme.torn, spread: 2.4, aim: up)
        case .landed:
            effects.blot(at: pt(x, y + 2), count: 6, speed: 70, color: Theme.torn, spread: 2.6, aim: up)
        case .wallJumped:
            let wall = x + side * CGFloat(config.body.width / 2)
            effects.bendWall(x: wall, y: y + 22, side: side)
            effects.blot(at: pt(wall, y + 16), count: 14, speed: 190, color: Theme.ink, spread: 2.2, aim: side > 0 ? 2.6 : 0.5)
            startShake(config.camera.wallShake)
        case .slamLanded:
            effects.foldFloor(at: pt(x, y))
            effects.blot(at: pt(x - 8, y + 3), count: 9, speed: 230, color: Theme.ink, spread: 0.7, aim: 2.75)
            effects.blot(at: pt(x + 8, y + 3), count: 9, speed: 230, color: Theme.ink, spread: 0.7, aim: 0.4)
            startShake(config.camera.slamShake)
        case .attacked:
            effects.sparks(at: pt(x + CGFloat(player.facing) * 30, y + 34), count: 6, speed: 150)
        case .targetCut:
            target?.cut()
            effects.sparks(at: pt(x, y + 40), count: 15, speed: 210)
            effects.cutLine(at: pt(x, y + 38), way: CGFloat(player.facing))
            effects.blot(at: pt(x, y + 34), count: 14, speed: 200, color: Theme.straw)
        case .bladeShown where player.level.isEndless:
            openTear(event)
            effects.blot(at: pt(x, y + 104), count: 5, speed: 80, color: Theme.torn)
        case .bladeShown, .slitOpened:
            effects.blot(at: pt(x, y + 104), count: 5, speed: 80, color: Theme.torn)
        case .paperCurled:
            effects.blot(at: pt(x, y + 60), count: 14, speed: 150, color: Theme.torn)
        case .shieldTorn:
            effects.blot(at: pt(x - CGFloat(player.facing) * 20, y + 44), count: 18, speed: 220, color: Theme.torn)
            startShake(config.camera.wallShake)
        case .armorHit:
            effects.sparks(at: pt(x, y + 48), count: 10, speed: 260)
            effects.cutLine(at: pt(x, y + 46), way: CGFloat(player.facing))
            effects.blot(at: pt(x - CGFloat(player.facing) * 16, y + 48), count: 9, speed: 240, color: Theme.blade)
            startShake(config.camera.wallShake)
        case .armorBroken:
            effects.sparks(at: pt(x, y + 48), count: 14, speed: 300)
            effects.cutLine(at: pt(x, y + 46), way: CGFloat(player.facing))
            effects.blot(at: pt(x, y + 48), count: 20, speed: 290, color: Theme.steel)
            startShake(config.camera.wallShake * 1.4)
        case .enemyRushed:
            effects.blot(at: pt(x, y + 6), count: 12, speed: 170, color: Theme.torn, spread: 1.2, aim: up)
        case .enemyLanded:
            effects.blot(at: pt(x, y + 4), count: 12, speed: 170, color: Theme.torn, spread: 1.4, aim: up)
        case .clanged:
            effects.blot(at: pt(x + (player.x < event.x ? -34 : 34), y + 50), count: 9, speed: 210, color: Theme.blade)
        case .oniHit:
            effects.sparks(at: pt(x, y + 40), count: 15, speed: 210)
            effects.cutLine(at: pt(x, y + 56), way: CGFloat(player.facing))
            effects.blot(at: pt(x, y + 50), count: 16, speed: 230, color: Theme.ink)
        case .oniRoared:
            effects.blot(at: pt(x, y + 60), count: 30, speed: 300, color: Theme.gold)
            startShake(config.camera.slamShake)
        case .oniLanded:
            effects.blot(at: pt(x, y + 4), count: 22, speed: 260, color: Theme.torn)
            startShake(config.camera.slamShake)
        case .arrowCut:
            effects.cutLine(at: pt(x, y), way: CGFloat(player.facing))
            effects.blot(at: pt(x, y), count: 7, speed: 150, color: Theme.straw)
        case .enemyCut:
            effects.sparks(at: pt(x, y + 40), count: 15, speed: 210)
            effects.cutLine(at: pt(x, y + 45), way: CGFloat(player.facing))
            effects.blot(at: pt(x, y + 32), count: 24, speed: 260, color: Theme.ink)
        case .lanternLit:
            if player.lantern >= 0 { lanterns[player.lantern].setLit(true) }
            effects.blot(at: pt(x, y + 62), count: 12, speed: 120, color: Theme.gold)
        case .returned:
            previous = pt(x, y)
            ninja.reset(at: previous)
            placeCamera()
            curtainShare = 1
            showCurtain()
            effects.blot(at: pt(x, y + 20), count: 14, speed: 150, color: Theme.ink)
        case .dashed:
            effects.blot(at: pt(x, y + 20), count: 7, speed: 130, color: Theme.ink, spread: 1.4, aim: player.facing > 0 ? .pi : 0)
        case .dashStopped:
            effects.blot(at: pt(x + CGFloat(player.facing) * 13, y + 26), count: 8, speed: 120, color: Theme.torn)
            startShake(config.camera.wallShake)
        case .wasHit:
            effects.blot(at: pt(x, y + 30), count: 14, speed: 200, color: Theme.red)
            startShake(config.camera.wallShake * 2)
        case .roundStarted:
            enemies.forEach { $0.reset() }
            tears.forEach { $0.reset() }
            target?.reset()
        case .stumbled:
            effects.blot(at: pt(x, y + 30), count: 10, speed: 170, color: Theme.red)
            startShake(config.camera.wallShake * 2)
        case .cleared:
            for index in 0..<5 {
                effects.blot(
                    at: pt(x + 20 + CGFloat(index) * 14, y + 130), count: 6, speed: 150,
                    color: index % 2 == 0 ? Theme.torn : Theme.red, spread: 3, aim: up
                )
            }
        case .staggered:
            effects.blot(at: pt(x, y + 60), count: 8, speed: 170, color: Theme.blade)
        case .ultimateStarted:
            shake = (0, 0)
        case .ultimateCut:
            shake = (CGFloat(config.camera.shakeTime) * 2.5, CGFloat(config.camera.slamShake))
            for index in 0..<5 {
                let place = pt(x + CGFloat(player.ultimateWay) * CGFloat(index) * 85, y + 30)
                effects.blot(at: place, count: 6, speed: 280, color: index % 2 == 0 ? effects.blade.streak : Theme.ink)
            }
        case .ultimateReady:
            effects.blot(at: pt(x, y + 40), count: 16, speed: 170, color: Theme.gold)
            if hasMeter { notice.show(L10n.ultimateReady) }
        case .wallCut:
            // A longer and sharper stroke, with its ink thrown forwards.
            arcs.startWallCut(player, way: event.side)
            effects.blot(
                at: pt(x + side * 40, y + 36), count: 12, speed: 330, color: effects.blade.streak, spread: 0.5, aim: side > 0 ? 0 : .pi
            )
        case .postOpened:
            notice.show(L10n.depth(player.wave))
            effects.blot(at: pt(x, y + 60), count: 22, speed: 240, color: Theme.torn)
        case .riftEnded:
            effects.blot(at: pt(x, y + 30), count: 34, speed: 260, color: Theme.ink)
        case .wallTouched, .wallLeft, .slamStarted, .enemyStepped, .enemyReady, .fell, .dashEnded, .enemyWarned, .enemyStruck,
             .oniOpened, .ultimateRefused, .ultimateEnded, .enemyCrouched, .themeChanged:
            break
        }
    }

    /// Endless mode uses its guards again, so a new tear opens where the new one stands.
    private func openTear(_ event: PlayerEvent) {
        let new = player.enemies.firstIndex { $0.phase == .blade && $0.home == event.x && $0.y == event.y }
        guard let new else { return }
        enemies[new].become(player.enemies[new])
        tears[new].open(at: pt(event.x, event.y))
    }

    /// In the shop: a short rest after the fourth slash, which also shows the afterimages.
    private func swung(_ event: PlayerEvent) {
        guard event.kind == .attacked else { return }
        nextSwing = player.slash == 3 ? 0.9 : 0.42
        if player.slash == 3 { ninja.showSampleTrail(at: pt(CGFloat(player.x), CGFloat(player.y))) }
    }

    /// Which sound belongs to an event. Guards far outside the view stay silent.
    private func hear(_ event: PlayerEvent) {
        let slashes = [Sound.slash1, .slash2, .slash3, .slash4], notes = Sound.notes
        let sound: Sound
        switch event.kind {
        case .attacked: sound = player.movement == .dash ? .dash : slashes[min(player.slash, 3)]
        case .enemyCut, .oniHit:
            onSound(notes[max(1, min(notes.count, player.combo)) - 1])
            sound = .cut
        case .enemyStruck: sound = player.oni.map { $0.phase == .standing && $0.attack == .wave } ?? false ? .wave : .strike
        case .jumped: sound = .jump
        case .wallJumped: sound = .wallJump
        case .landed, .dashStopped, .enemyLanded: sound = .land
        case .slamStarted: sound = .dive
        case .slamLanded, .oniLanded: sound = .slam
        case .targetCut: sound = .straw
        case .shieldTorn: sound = .shield
        case .armorHit: sound = .plate
        case .armorBroken: sound = .plateBreak
        case .enemyRushed: sound = .rush
        case .arrowCut: sound = .arrow
        case .clanged: sound = .clang
        case .wasHit, .stumbled: sound = .hurt
        case .enemyWarned:
            let isCharge = player.enemies.contains { $0.move == .windup && $0.isRushing && $0.x == event.x && $0.y == event.y }
            sound = isCharge ? .growl : .warn
        case .enemyCrouched: sound = .warn
        case .bladeShown, .paperCurled: sound = .tear
        case .staggered: sound = .clang
        case .ultimateReady:
            guard hasMeter else { return }
            sound = .stormReady
        case .ultimateStarted: sound = .stormDraw
        case .ultimateCut: sound = .storm
        case .wallCut: sound = .wallCut
        case .postOpened:
            onSound(.tear)
            sound = .drum
        case .lanternLit: sound = .lantern
        case .fell, .riftEnded: sound = .fall
        case .cleared: sound = .gate
        case .oniRoared: sound = .roar
        case .oniOpened: sound = .oniOpen
        case .wallTouched, .wallLeft, .slitOpened, .enemyStepped, .enemyReady, .dashed, .dashEnded, .roundStarted, .returned,
             .ultimateRefused, .ultimateEnded, .themeChanged: return
        }
        let x = CGFloat(event.x) - camera2D.x
        if x > -120, x < viewWidth + 120 { onSound(sound) }
    }

    private func startShake(_ size: Double) {
        shake = (CGFloat(config.camera.shakeTime), CGFloat(size))
    }

    // MARK: Camera

    private func placeCamera() {
        floorY = CGFloat(player.y)
        shaft = nil
        look = CGFloat(config.camera.ahead)
        lead = 0
        camera2D = cameraGoal()
        applyCamera(jolt: 0)
    }

    /// Both walls stay in view during a climb, and the view does not sway from side to side.
    private func findShaft() {
        guard player.movement == .wallSlide || player.movement == .wallBounce else {
            if player.isGrounded || player.movement == .dash { shaft = nil }
            return
        }
        let beside = player.level.solids.filter { $0.bottom < player.y + 60 && $0.top > player.y - 20 }
        let left = beside.map(\.right).filter { $0 <= player.x }.max(), right = beside.map(\.left).filter { $0 >= player.x }.min()
        if let left, let right, right - left < config.camera.shaft { shaft = CGFloat(left + right) / 2 }
    }

    /// The view stays on the last floor during a jump, so ledges stay in sight, and climbs along with wall jumps and dashes.
    private func cameraGoal() -> CGPoint {
        let y = CGFloat(player.y)
        // The list of the shop covers the right side.
        if isPreview { return pt(CGFloat(player.x) - viewWidth * 0.2, y - CGFloat(config.camera.lift)) }
        findShaft()
        if shaft != nil {
            // During a climb the view only goes up, so sliding down a little between two jumps does not rock it.
            floorY = min(max(floorY, y), y + CGFloat(config.camera.climbroom))
        } else {
            if player.isGrounded || [.wallSlide, .wallBounce, .dash].contains(player.movement) { floorY = y }
            floorY = min(max(floorY, y - CGFloat(config.camera.headroom)), y + CGFloat(config.camera.footroom))
        }
        if let center = player.level.viewCenter {
            return pt(CGFloat(center) - viewWidth / 2, CGFloat(player.level.start.y - config.camera.lift))
        }
        if let range = player.level.viewRange {
            // The arena stays in view: in its middle on a wide screen, otherwise never past its walls.
            let left = CGFloat(range.lowerBound), right = CGFloat(range.upperBound)
            let x = right - left <= viewWidth
                ? (left + right - viewWidth) / 2
                : max(left, min(right - viewWidth, CGFloat(player.x) - viewWidth / 2 + look))
            return pt(x, CGFloat(player.level.start.y - config.camera.lift))
        }
        return pt(
            (shaft ?? CGFloat(player.x) + look) - viewWidth / 2,
            floorY - CGFloat(config.camera.lift) + lead
        )
    }

    /// Up during a climb and down during a long fall, so the next platform comes into view early.
    private func leadGoal() -> CGFloat {
        switch player.movement {
        case .wallSlide, .wallBounce: CGFloat(config.camera.climbLead)
        case .dash: 0
        default: player.vy < -300 && CGFloat(player.y) < floorY ? -CGFloat(config.camera.fallLead) : 0
        }
    }

    private func moveCamera(_ elapsed: CGFloat) {
        // The view turns with the ninja, but slowly, and holds still during a climb.
        if hasStarted, player.movement == .run || player.movement == .jump {
            let goal = CGFloat(player.facing * config.camera.ahead)
            look += (goal - look) * (1 - exp(-elapsed * CGFloat(config.camera.followLook)))
        }
        lead += (leadGoal() - lead) * (1 - exp(-elapsed * CGFloat(config.camera.leadFollow)))
        let goal = cameraGoal()
        camera2D.x += (goal.x - camera2D.x) * (1 - exp(-elapsed * CGFloat(config.camera.followX)))
        camera2D.y += (goal.y - camera2D.y) * (1 - exp(-elapsed * CGFloat(config.camera.followY)))
        // There is always room below the feet and above the head.
        let feet = CGFloat(player.y), rules = config.camera
        camera2D.y = min(camera2D.y, feet - CGFloat(rules.roomBelow))
        camera2D.y = max(camera2D.y, feet + CGFloat(config.body.height + rules.roomAbove - rules.viewHeight))
        shake.time = max(0, shake.time - elapsed)
        let isCalm = shake.time == 0 || UIAccessibility.isReduceMotionEnabled
        applyCamera(jolt: isCalm ? 0 : sin(shake.time * 90) * shake.size * shake.time / CGFloat(config.camera.shakeTime))
    }

    private func applyCamera(jolt: CGFloat) {
        if isPreview {
            let zoom: CGFloat = 1.9, height = CGFloat(config.camera.viewHeight), scale = size.height / height
            let ninjaX = CGFloat(player.x) - camera2D.x, ninjaY = CGFloat(player.y) + 34 - camera2D.y
            stage.setScale(scale * zoom)
            stage.position = pt((viewWidth * 0.17 - ninjaX * zoom) * scale, (height * 0.44 - ninjaY * zoom) * scale)
        }
        world.position = pt(-camera2D.x, -camera2D.y + jolt)
        backdrop.move(to: camera2D, jolt: jolt)
        rising?.node.move(to: camera2D, jolt: jolt)
    }
}
