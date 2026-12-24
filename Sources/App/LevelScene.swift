import SpriteKit

/// Runs the rules, moves the view and shows what happened. The rules themselves are in `PlayerController`.
final class LevelScene: SKScene {
    let router: InputRouter
    /// Called once the result can be shown, and when the pause button was pressed.
    var onFinish: (PlayerController) -> Void = { _ in }
    var onPause: () -> Void = {}
    /// Pause: everything keeps still and nothing that was held goes on by itself.
    var isHeld = false {
        didSet { router.releaseAll() }
    }
    var isPlaying: Bool { hasStarted && player.movement != .cleared }
    private let player: PlayerController
    #if DEBUG
    let probe = TouchProbe()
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
    /// A short veil of ink that hides the jump of the view after a fall.
    private let veil = SKSpriteNode(color: Theme.ink, size: .zero)
    private var sky: SKSpriteNode?
    private var ridges: [[SKSpriteNode]] = []
    private let thumbTrack = PaperArt.thumbTrack()
    private let thumbKnob = PaperArt.thumbKnob()
    private var buttons: [SKSpriteNode] = []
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
    private let comboTag = ComboNode()
    /// Hearts, score and name, only in a stage.
    private let status: StatusNode?
    private let oniBar = OniBarNode()
    private let seal: SKSpriteNode?
    private let waves = (0..<4).map { _ in PaperArt.wave() }
    private var shake = (time: CGFloat(0), size: CGFloat(0))

    #if DEBUG
    private let demo = DemoPilot()
    #endif

    init(config: GameConfig = .standard, level: LevelLayout, size: CGSize) {
        self.config = config
        router = InputRouter(config: config.input)
        player = PlayerController(config: config, level: level)
        ninja = NinjaNode(ghosts: config.dash.trailMost)
        effects = EffectsLayer(level: level)
        target = level.target.map(TargetNode.init)
        enemies = level.enemies.map { $0.role == .oni ? OniNode(at: $0) : EnemyNode(at: $0) }
        seal = level.enemies.contains { $0.role == .oni } ? PaperArt.gateSeal() : nil
        tears = level.enemies.map(TearNode.init)
        lanterns = level.lanterns.map(LanternNode.init)
        inks = level.ink.map(InkNode.init)
        flying = (0..<config.arrow.most).map { _ in PaperArt.flyingArrow() }
        status = level.stage.map { StatusNode(name: L10n.stageName($0.number), hearts: config.hearts.most) }
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = Theme.skyLow
        build(level)
        resetView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("The scene is created in code") }

    // MARK: Building

    private func build(_ level: LevelLayout) {
        addChild(stage)
        stage.addChild(world)
        ridges = (0..<3).map { index in
            let texture = PaperArt.ridge(index)
            return (0..<2).map { _ in
                let node = SKSpriteNode(texture: texture, size: PaperArt.stripSize)
                node.anchorPoint = CGPoint(x: 0, y: 0)
                node.zPosition = Layer.ridge + CGFloat(index)
                stage.addChild(node)
                return node
            }
        }
        for (index, solid) in level.solids.enumerated() {
            let bordersInk = level.ink.contains { $0.left <= solid.right && solid.right < $0.right }
            place(PaperArt.solid(solid, bordersInk: bordersInk, seed: UInt64(20 + index)), at: .zero, Layer.solid)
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
        waves.forEach { place($0, at: .zero, Layer.arrow) }
        flying.forEach { place($0, at: .zero, Layer.arrow) }
        place(ninja, at: .zero, Layer.ninja)
        place(effects, at: .zero, 0)
        comboTag.zPosition = Layer.buttons
        stage.addChild(comboTag)
        if let status {
            status.zPosition = Layer.buttons
            stage.addChild(status)
        }
        oniBar.zPosition = Layer.buttons
        stage.addChild(oniBar)
        veil.anchorPoint = .zero
        veil.zPosition = Layer.veil
        veil.alpha = 0
        stage.addChild(veil)
        thumbTrack.zPosition = Layer.buttons
        thumbKnob.zPosition = Layer.buttons + 0.1
        stage.addChild(thumbTrack)
        stage.addChild(thumbKnob)
    }

    private func place(_ node: SKNode, at position: CGPoint, _ layer: CGFloat) {
        node.position = position
        node.zPosition = layer
        world.addChild(node)
    }

    /// Fits the scene to the screen. `insets` keep the buttons away from the notch and the home bar.
    func arrange(size: CGSize, insets: UIEdgeInsets) {
        self.size = size
        let scale = size.height / CGFloat(config.camera.viewHeight)
        stage.setScale(scale)
        viewWidth = size.width / scale

        sky?.removeFromParent()
        let newSky = PaperArt.sky(size: CGSize(width: viewWidth.rounded(.up), height: CGFloat(config.camera.viewHeight)))
        newSky.position = pt(0, CGFloat(config.camera.viewHeight))
        newSky.zPosition = Layer.sky
        stage.addChild(newSky)
        sky = newSky
        veil.size = newSky.size

        let right = Double(viewWidth - insets.right / scale)
        let bottom = config.camera.viewHeight - Double(insets.bottom / scale) / 2
        router.viewWidth = Double(viewWidth)
        router.buttons = [
            InputRouter.Button(press: .jump, x: right - 62, y: bottom - 66, radius: 38, reach: 50),
            InputRouter.Button(press: .attack, x: right - 158, y: bottom - 58, radius: 34, reach: 46),
            InputRouter.Button(press: .restart, x: right - 34, y: 34, radius: 19, reach: 28),
            InputRouter.Button(press: .pause, x: right - 92, y: 34, radius: 19, reach: 28)
        ]
        let left = Double(insets.left / scale)
        router.arrows = config.input.mouseArrows ? [
            InputRouter.Arrow(way: -1, x: left + 58, y: bottom - 56, radius: 36, reach: 44),
            InputRouter.Arrow(way: 1, x: left + 158, y: bottom - 56, radius: 36, reach: 44)
        ] : []
        comboTag.position = pt(CGFloat(left) + 18, CGFloat(config.camera.viewHeight) - 18)
        status?.position = pt(viewWidth / 2, CGFloat(config.camera.viewHeight) - 14)
        oniBar.position = pt(viewWidth / 2, CGFloat(config.camera.viewHeight) - 56)
        restingThumb = pt(CGFloat(left) + 92, CGFloat(config.camera.viewHeight - bottom) + 60)
        buttons.forEach { $0.removeFromParent() }
        buttons = router.buttons.map { button in
            let node = PaperArt.button(button.press, radius: CGFloat(button.radius))
            node.position = pt(CGFloat(button.x), CGFloat(config.camera.viewHeight - button.y))
            node.zPosition = Layer.buttons
            stage.addChild(node)
            return node
        }
        arrows.forEach { $0.removeFromParent() }
        arrows = router.arrows.map { arrow in
            let node = PaperArt.arrow(way: CGFloat(arrow.way), radius: CGFloat(arrow.radius))
            node.position = pt(CGFloat(arrow.x), CGFloat(config.camera.viewHeight - arrow.y))
            node.zPosition = Layer.buttons
            stage.addChild(node)
            return node
        }
        placeCamera()
        hideOrShowControls()
    }

    // MARK: Start and restart

    func startRun() {
        player.restart()
        hasStarted = true
        if isHeld { isHeld = false }
        router.clearPresses()
        spareTime = 0
        resetView()
        hideOrShowControls()
    }

    /// Back to the still level behind the main menu.
    func stopRun() {
        startRun()
        hasStarted = false
        hideOrShowControls()
    }

    private func resetView() {
        previous = pt(player.x, player.y)
        target?.reset()
        enemies.forEach { $0.reset() }
        tears.forEach { $0.reset() }
        lanterns.forEach { $0.setLit(false) }
        veil.alpha = 0
        effects.reset()
        ninja.reset(at: previous)
        shake = (0, 0)
        placeCamera()
    }

    private func hideOrShowControls() {
        (buttons + arrows).forEach { $0.isHidden = !isPlaying }
        // The mouse arrows take the place of the thumb track.
        [thumbTrack, thumbKnob].forEach { $0.isHidden = !isPlaying || !arrows.isEmpty }
        status?.isHidden = !hasStarted
    }

    // MARK: Every frame

    override func update(_ currentTime: TimeInterval) {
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
            return
        }
        #endif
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
                let wasCleared = player.movement == .cleared
                previous = pt(player.x, player.y)
                player.visible = VisibleArea(
                    left: Double(camera2D.x), right: Double(camera2D.x + viewWidth),
                    bottom: Double(camera2D.y), top: Double(camera2D.y) + config.camera.viewHeight
                )
                let wasDashing = player.movement == .dash
                let now = given ?? router.take()
                player.step(now)
                #if DEBUG
                probe.note(player, steer: now.steer, fingers: router.fingers)
                #endif
                ninja.leaveTrail(player, from: previous, wasDashing: wasDashing)
                given = given.map { PlayerInput(steer: $0.steer) }
                player.events.forEach(react)
                if (player.movement == .cleared) != wasCleared { hideOrShowControls() }
                if player.canRestart, !couldRestart { onFinish(player) }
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
        veil.alpha = max(0, veil.alpha - step / 0.4)
        showControls()
        for (index, node) in flying.enumerated() {
            node.isHidden = index >= player.arrows.count
            guard !node.isHidden else { continue }
            let arrow = player.arrows[index]
            node.position = pt(CGFloat(arrow.x), CGFloat(arrow.y))
            node.xScale = CGFloat(arrow.way)
        }
        comboTag.show(player)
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
        case .targetCut:
            target?.cut()
            effects.blot(at: pt(x, y + 34), count: 14, speed: 200, color: Theme.straw)
        case .bladeShown, .slitOpened:
            effects.blot(at: pt(x, y + 104), count: 5, speed: 80, color: Theme.torn)
        case .paperCurled:
            effects.blot(at: pt(x, y + 60), count: 14, speed: 150, color: Theme.torn)
        case .shieldTorn:
            effects.blot(at: pt(x - CGFloat(player.facing) * 20, y + 44), count: 18, speed: 220, color: Theme.torn)
            startShake(config.camera.wallShake)
        case .clanged:
            effects.blot(at: pt(x + (player.x < event.x ? -34 : 34), y + 50), count: 9, speed: 210, color: Theme.blade)
        case .oniHit:
            effects.blot(at: pt(x, y + 50), count: 16, speed: 230, color: Theme.ink)
        case .oniRoared:
            effects.blot(at: pt(x, y + 60), count: 30, speed: 300, color: Theme.gold)
            startShake(config.camera.slamShake)
        case .oniLanded:
            effects.blot(at: pt(x, y + 4), count: 22, speed: 260, color: Theme.torn)
            startShake(config.camera.slamShake)
        case .arrowCut:
            effects.blot(at: pt(x, y), count: 7, speed: 150, color: Theme.straw)
        case .enemyCut:
            effects.blot(at: pt(x, y + 32), count: 24, speed: 260, color: Theme.ink)
        case .lanternLit:
            if player.lantern >= 0 { lanterns[player.lantern].setLit(true) }
            effects.blot(at: pt(x, y + 62), count: 12, speed: 120, color: Theme.gold)
        case .returned:
            previous = pt(x, y)
            ninja.reset(at: previous)
            placeCamera()
            veil.alpha = 1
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
        case .wallTouched, .wallLeft, .slamStarted, .attacked, .enemyStepped, .enemyReady, .fell,
             .dashEnded, .enemyWarned, .enemyStruck, .oniOpened:
            break
        }
    }

    private func startShake(_ size: Double) {
        shake = (CGFloat(config.camera.shakeTime), CGFloat(size))
    }

    // MARK: Camera

    private func placeCamera() {
        floorY = CGFloat(player.y)
        look = CGFloat(config.camera.ahead)
        lead = 0
        camera2D = cameraGoal()
        applyCamera(jolt: 0)
    }

    /// The view stays on the last floor during a jump, so ledges stay in sight, and climbs along with wall jumps and dashes.
    private func cameraGoal() -> CGPoint {
        let y = CGFloat(player.y)
        if player.isGrounded || [.wallSlide, .wallBounce, .dash].contains(player.movement) { floorY = y }
        floorY = min(max(floorY, y - CGFloat(config.camera.headroom)), y + CGFloat(config.camera.footroom))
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
            CGFloat(player.x) - viewWidth / 2 + look,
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
        world.position = pt(-camera2D.x, -camera2D.y + jolt)
        let width = PaperArt.stripSize.width
        for (index, pair) in ridges.enumerated() {
            let speed = [0.1, 0.22, 0.42][index] as CGFloat
            var x = -(camera2D.x * speed).truncatingRemainder(dividingBy: width)
            if x > 0 { x -= width }
            let y = -60 - (camera2D.y + CGFloat(config.camera.lift)) * speed * 0.2
            for (offset, node) in pair.enumerated() { node.position = pt(x + CGFloat(offset) * width, y + jolt) }
        }
    }
}
