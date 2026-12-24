import Foundation

/// The rules of the run. It knows nothing about drawing, so the tests can play it without a screen.
/// `PlayerController` in Web/index.html follows the same steps in the same order.
final class PlayerController {
    let config: GameConfig
    let level: LevelLayout

    private(set) var x = 0.0
    private(set) var y = 0.0
    private(set) var vx = 0.0
    private(set) var vy = 0.0
    private(set) var facing = 1.0
    private(set) var movement = MovementState.run
    private(set) var action = ActionState.none
    private(set) var attackTime = 0.0
    private(set) var targetCut = false
    private(set) var enemies: [Enemy] = []
    /// The last lantern that was passed, as an index. -1 means none yet.
    private(set) var lantern = -1
    private(set) var falls = 0
    private(set) var wallJumps = 0
    private(set) var time = 0.0
    private(set) var clearedTime = 0.0
    private(set) var events: [PlayerEvent] = []

    private var jumpBuffer = 0.0
    private var attackBuffer = 0.0
    private var groundCoyote = 0.0
    private var wallCoyote = 0.0
    private var wallSide = 0.0
    private var slideTime = 0.0
    private var hangTime = 0.0
    private var stumbleTime = 0.0
    private var contactPause = 0.0
    private var bounceTime = 0.0
    private var peelTime = 0.0
    private var canPeel = false
    private var steering = 0.0

    init(config: GameConfig = .standard, level: LevelLayout = .firstStage) {
        self.config = config
        self.level = level
        restart()
    }

    var cuts: Int { (targetCut ? 1 : 0) + enemies.filter { $0.phase == .cut }.count }
    var isGrounded: Bool { movement == .run || (movement == .cleared && vy == 0) }
    var canRestart: Bool { movement == .cleared && clearedTime >= config.finish.restartDelay }

    func restart() {
        x = level.start.x
        y = level.start.y
        vx = 0
        vy = 0
        facing = 1
        movement = .run
        action = .none
        attackTime = 0
        targetCut = false
        enemies = level.enemies.map { Enemy(x: $0.x, y: $0.y) }
        lantern = -1
        falls = 0
        wallJumps = 0
        time = 0
        clearedTime = 0
        events = []
        jumpBuffer = 0
        attackBuffer = 0
        groundCoyote = 0
        wallCoyote = 0
        wallSide = 0
        slideTime = 0
        hangTime = 0
        stumbleTime = 0
        contactPause = 0
        bounceTime = 0
        peelTime = 0
        canPeel = false
        steering = 0
    }

    /// Moves the run forward by one tick.
    func step(_ input: PlayerInput) {
        let dt = config.tick
        events = []
        time += dt
        if movement == .cleared {
            clearedTime += dt
            vx = Self.approach(vx, 0, config.finish.braking * dt)
            vy = max(vy - config.air.gravity * dt, -config.air.fallLimit)
            updateAttack(dt)
            move(dt)
            return
        }
        jumpBuffer = input.jump ? config.jump.buffer : max(0, jumpBuffer - dt)
        attackBuffer = input.attack ? config.attack.buffer : max(0, attackBuffer - dt)
        groundCoyote = max(0, groundCoyote - dt)
        wallCoyote = max(0, wallCoyote - dt)
        stumbleTime = max(0, stumbleTime - dt)
        contactPause = max(0, contactPause - dt)
        bounceTime += dt
        // A thumb that rests almost in the middle counts as no steering.
        steering = abs(input.steer) < 0.1 ? 0 : max(-1, min(1, input.steer))

        updateAttack(dt)
        if input.slam { startSlam() }
        tryJump()
        steer(dt)
        fall(dt)
        move(dt)
        tryJump()
        updateTargets(dt)

        updateLanterns()
        if touchesInk {
            returnToLantern()
            return
        }
        if x >= level.finish.x, y >= level.finish.y - 1 {
            movement = .cleared
            emit(.cleared)
        }
    }

    // MARK: Ink and lanterns

    private func updateLanterns() {
        let next = lantern + 1
        guard next < level.lanterns.count else { return }
        let spot = level.lanterns[next]
        guard x >= spot.x, y >= spot.y - 1 else { return }
        lantern = next
        emit(.lanternLit, x: spot.x, y: spot.y)
    }

    private var touchesInk: Bool {
        level.ink.contains { x > $0.left && x < $0.right && y < $0.surface - config.ink.depth }
    }

    /// Beaten enemies stay beaten and the clock goes on.
    private func returnToLantern() {
        emit(.fell)
        let spot = lantern >= 0 ? level.lanterns[lantern] : level.start
        falls += 1
        x = spot.x
        y = spot.y
        vx = 0
        vy = 0
        facing = 1
        movement = .run
        action = .none
        jumpBuffer = 0
        attackBuffer = 0
        groundCoyote = 0
        wallCoyote = 0
        wallSide = 0
        slideTime = 0
        stumbleTime = 0
        emit(.returned)
    }

    // MARK: Action

    /// The action state runs beside the movement state and never touches it.
    private func updateAttack(_ dt: Double) {
        if action == .attacking {
            attackTime += dt
            if attackTime >= config.attack.duration { action = .none }
        }
        if action == .none, attackBuffer > 0 {
            action = .attacking
            attackTime = 0
            attackBuffer = 0
            emit(.attacked)
        }
    }

    // MARK: Movement

    private func startSlam() {
        guard movement != .run, movement != .groundSlam else { return }
        movement = .groundSlam
        hangTime = config.slam.hang
        wallCoyote = 0
        groundCoyote = 0
        vx *= config.slam.drift
        vy = 0
        emit(.slamStarted)
    }

    /// Uses a buffered jump as soon as the ground or a wall allows it.
    private func tryJump() {
        guard jumpBuffer > 0, movement != .groundSlam else { return }
        if movement == .run || groundCoyote > 0 {
            movement = .jump
            vy = config.jump.velocity
            emit(.jumped)
        } else if movement == .wallSlide || wallCoyote > 0 {
            facing = -wallSide
            vx = facing * config.wall.jumpAway
            vy = config.wall.jumpUp
            movement = .wallBounce
            bounceTime = 0
            wallJumps += 1
            emit(.wallJumped, side: wallSide)
        } else {
            return
        }
        jumpBuffer = 0
        groundCoyote = 0
        wallCoyote = 0
    }

    private func steer(_ dt: Double) {
        guard movement != .groundSlam, movement != .wallSlide else { return }
        var goal: Double
        let rate: Double
        if movement == .wallBounce, bounceTime < config.wall.steerLock {
            // Steering bends a fresh wall jump but never turns it around, so holding a direction cannot break a climb.
            goal = facing * config.wall.jumpAway + steering * config.wall.steering
            rate = config.air.acceleration
        } else {
            goal = steering * config.run.speed
            if movement == .run {
                rate = steering == 0 ? config.run.braking
                    : steering * vx < 0 ? config.run.turning : config.run.acceleration
            } else if steering == 0 {
                // A wall jump keeps its speed until it reaches something.
                rate = movement == .wallBounce ? 0 : config.air.drag
            } else {
                rate = config.air.acceleration
            }
            if steering != 0 { facing = steering > 0 ? 1 : -1 }
        }
        if stumbleTime > 0 { goal *= config.enemy.stumbleSpeed }
        vx = Self.approach(vx, goal, rate * dt)
    }

    private func fall(_ dt: Double) {
        if movement == .groundSlam {
            hangTime -= dt
            vy = hangTime > 0 ? 0 : -config.slam.speed
            return
        }
        vy = max(vy - config.air.gravity * dt, -config.air.fallLimit)
        if movement == .wallSlide {
            vy = max(vy, -config.wall.slideSpeed)
            if vy <= 0 { slideTime += dt }
        }
    }

    private func move(_ dt: Double) {
        let half = config.body.width / 2
        let wasRunning = movement == .run

        x += vx * dt
        for solid in level.solids where overlaps(solid) {
            x = vx > 0 ? solid.left - half : solid.right + half
            vx = 0
        }

        y += vy * dt
        var landed = false
        for solid in level.solids where overlaps(solid) {
            if vy <= 0 {
                y = solid.top
                landed = true
            } else {
                y = solid.bottom - config.body.height
            }
            vy = 0
        }
        if movement == .cleared { return }

        if landed {
            if movement == .groundSlam {
                emit(.slamLanded)
                slamTargets()
            } else if !wasRunning {
                emit(.landed)
            }
            movement = .run
            slideTime = 0
            return
        }
        if wasRunning {
            movement = .jump
            groundCoyote = config.jump.coyote
        }
        if movement != .groundSlam { updateWall(dt) }
    }

    private func updateWall(_ dt: Double) {
        let touching = touchesWall(facing)
        let steersAway = steering * facing < 0
        if movement == .wallSlide {
            // Letting go needs a new push away from the wall. A direction held since before the grip does not count.
            if !steersAway { canPeel = true }
            peelTime = steersAway && canPeel ? peelTime + dt : 0
            if !touching || slideTime >= config.wall.slideWindow || peelTime >= config.wall.release {
                movement = .jump
                wallCoyote = config.wall.coyote
                emit(.wallLeft)
            }
        } else if touching, !(wallSide == facing && slideTime >= config.wall.slideWindow) {
            // A wall that was just let go gives no second grip. Another wall or the ground does.
            if wallSide != facing || movement == .wallBounce { slideTime = 0 }
            movement = .wallSlide
            wallSide = facing
            vx = 0
            canPeel = !steersAway
            peelTime = 0
            emit(.wallTouched, side: facing)
        }
    }

    private func overlaps(_ solid: LevelLayout.Solid) -> Bool {
        let half = config.body.width / 2
        return x + half > solid.left && x - half < solid.right && y + config.body.height > solid.bottom && y < solid.top
    }

    private func touchesWall(_ side: Double) -> Bool {
        let edge = x + side * (config.body.width / 2 + 1)
        return level.solids.contains { solid in
            edge > solid.left && edge < solid.right
                && min(y + config.body.height, solid.top) - max(y, solid.bottom) >= config.wall.minimumOverlap
        }
    }

    // MARK: Enemy entrance

    /// Far enough away that the whole entrance and the reaction time fit in at the current speed.
    var triggerDistance: Double {
        let entrance = config.entrance
        return max(abs(vx), entrance.slowest) * (entrance.duration + entrance.reaction) + entrance.clearance
    }

    /// The enemy's place must lie in front of the ninja, not too close, not too far, and on the same floor.
    private func isInRange(_ enemy: Enemy) -> Bool {
        let ahead = (enemy.x - x) * facing
        return ahead >= config.entrance.clearance && ahead <= triggerDistance
            && y >= enemy.y - 1 && y <= enemy.y + config.entrance.above
    }

    private func updateEntrance(_ index: Int, _ dt: Double) {
        let entrance = config.entrance
        enemies[index].time += dt
        let enemy = enemies[index]
        switch enemy.phase {
        case .hidden:
            if isInRange(enemy) { enter(index, .blade, .bladeShown) }
        case .blade:
            if enemy.time >= entrance.blade { enter(index, .slit, .slitOpened) }
        case .slit:
            if enemy.time >= entrance.slit { enter(index, .curl, .paperCurled) }
        case .curl:
            // The enemy waits in the open tear while its place is behind the ninja, too close, or far away.
            if enemy.time >= entrance.curl, isInRange(enemy) {
                enemies[index].facing = -facing
                enter(index, .step, .enemyStepped)
            }
        case .step:
            if enemy.time >= entrance.step { enter(index, .standing, .enemyReady) }
        case .standing, .cut:
            break
        }
    }

    private func enter(_ index: Int, _ phase: EnemyState, _ event: PlayerEvent.Kind) {
        enemies[index].phase = phase
        enemies[index].time = 0
        emit(event, x: enemies[index].x, y: enemies[index].y)
    }

    // MARK: Targets

    private func updateTargets(_ dt: Double) {
        let isStriking = action == .attacking
            && attackTime >= config.attack.hitFrom && attackTime <= config.attack.hitUntil
        let target = config.target, size = config.enemy
        if isStriking, !targetCut, bladeReaches(x: level.target.x, y: level.target.y, target.width, target.height) {
            cutTarget()
        }
        for index in enemies.indices {
            updateEntrance(index, dt)
            let enemy = enemies[index]
            // Only a complete entrance makes an enemy dangerous.
            guard enemy.phase == .standing else { continue }
            if isStriking, bladeReaches(x: enemy.x, y: enemy.y, size.width, size.height) {
                cutEnemy(index)
            } else if contactPause == 0,
                      abs(x - enemy.x) < (config.body.width + size.width) / 2,
                      y < enemy.y + size.height, y + config.body.height > enemy.y {
                contactPause = size.contactPause
                stumbleTime = size.stumble
                emit(.stumbled)
            }
        }
    }

    private func bladeReaches(x spotX: Double, y spotY: Double, _ width: Double, _ height: Double) -> Bool {
        let half = width / 2
        let back = x - facing * config.body.width / 2
        let tip = x + facing * config.attack.reach
        return max(back, tip) > spotX - half && min(back, tip) < spotX + half
            && y - config.attack.below < spotY + height
            && y + config.body.height + config.attack.above > spotY
    }

    private func slamTargets() {
        func isInReach(_ spotX: Double, _ spotY: Double) -> Bool {
            abs(spotX - x) <= config.slam.reach && abs(spotY - y) < 1
        }
        if !targetCut, isInReach(level.target.x, level.target.y) { cutTarget() }
        for index in enemies.indices where enemies[index].phase == .standing {
            if isInReach(enemies[index].x, enemies[index].y) { cutEnemy(index) }
        }
    }

    private func cutTarget() {
        targetCut = true
        emit(.targetCut, x: level.target.x, y: level.target.y)
    }

    private func cutEnemy(_ index: Int) {
        enter(index, .cut, .enemyCut)
    }

    // MARK: Helpers

    private func emit(_ kind: PlayerEvent.Kind, side: Double = 0) {
        events.append(PlayerEvent(kind: kind, x: x, y: y, side: side))
    }

    private func emit(_ kind: PlayerEvent.Kind, x: Double, y: Double) {
        events.append(PlayerEvent(kind: kind, x: x, y: y))
    }

    private static func approach(_ value: Double, _ goal: Double, _ step: Double) -> Double {
        value < goal ? min(value + step, goal) : max(value - step, goal)
    }
}
