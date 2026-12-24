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
    private(set) var enemy = EnemyState.hidden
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
    private var enemyTime = 0.0
    private var enemyTouched = false

    init(config: GameConfig = .standard, level: LevelLayout = .test) {
        self.config = config
        self.level = level
        restart()
    }

    var cuts: Int { (targetCut ? 1 : 0) + (enemy == .cut ? 1 : 0) }
    var isGrounded: Bool { movement == .run || (movement == .cleared && vy == 0) }
    var canRestart: Bool { movement == .cleared && clearedTime >= config.finish.restartDelay }

    func restart() {
        x = level.start.x
        y = level.start.y
        vx = config.run.speed
        vy = 0
        facing = 1
        movement = .run
        action = .none
        attackTime = 0
        targetCut = false
        enemy = .hidden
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
        enemyTime = 0
        enemyTouched = false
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

        updateAttack(dt)
        if input.slam { startSlam() }
        tryJump()
        steer(max(-1, min(1, input.steer)), dt)
        fall(dt)
        move(dt)
        tryJump()
        updateTargets(dt)

        if isInsideInk {
            let event = PlayerEvent(kind: .inked, x: x, y: y)
            restart()
            events.append(event)
        } else if x >= level.finish {
            movement = .cleared
            emit(.cleared)
        }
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
            wallJumps += 1
            emit(.wallJumped, side: wallSide)
        } else {
            return
        }
        jumpBuffer = 0
        groundCoyote = 0
        wallCoyote = 0
    }

    private func steer(_ steer: Double, _ dt: Double) {
        guard movement != .groundSlam else { return }
        var goal: Double
        let rate: Double
        if movement == .wallBounce {
            goal = facing * config.wall.jumpAway + steer * config.wall.steering
            rate = config.air.acceleration
        } else {
            // On the way forward, steering means slower or faster.
            let along = steer * facing
            let room = along >= 0 ? config.run.fastest - config.run.speed : config.run.speed - config.run.slowest
            goal = facing * (config.run.speed + along * room)
            rate = movement == .run ? config.run.acceleration : config.air.acceleration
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
            facing = 1
            slideTime = 0
            return
        }
        if wasRunning {
            movement = .jump
            groundCoyote = config.jump.coyote
        }
        if movement != .groundSlam { updateWall() }
    }

    private func updateWall() {
        let touching = touchesWall(facing)
        if movement == .wallSlide {
            if !touching || slideTime >= config.wall.slideWindow {
                movement = .jump
                wallCoyote = config.wall.coyote
                emit(.wallLeft)
            }
        } else if touching, !(wallSide == facing && slideTime >= config.wall.slideWindow) {
            // A wall that was just let go gives no second grip. Another wall or the ground does.
            if wallSide != facing || movement == .wallBounce { slideTime = 0 }
            movement = .wallSlide
            wallSide = facing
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

    private var isInsideInk: Bool {
        x > level.ink.left && x < level.ink.right && y < level.ink.top
    }

    // MARK: Targets

    private func updateTargets(_ dt: Double) {
        if enemy == .hidden, x >= level.enemyTrigger {
            enemy = .warning
            enemyTime = 0
            emit(.tearStarted, at: level.enemy)
        } else if enemy == .warning {
            enemyTime += dt
            if enemyTime >= config.enemy.warning {
                enemy = .standing
                emit(.enemyEntered, at: level.enemy)
            }
        }
        let isStriking = action == .attacking
            && attackTime >= config.attack.hitFrom && attackTime <= config.attack.hitUntil
        if isStriking {
            if !targetCut, bladeReaches(level.target) { cutTarget() }
            if enemy == .standing, bladeReaches(level.enemy) { cutEnemy() }
        }
        if enemy == .standing, !enemyTouched,
           abs(x - level.enemy.x) < (config.body.width + config.enemy.width) / 2,
           y < level.enemy.y + config.enemy.height, y + config.body.height > level.enemy.y {
            enemyTouched = true
            stumbleTime = config.enemy.stumble
            emit(.stumbled)
        }
    }

    private func bladeReaches(_ spot: LevelLayout.Spot) -> Bool {
        let half = config.enemy.width / 2
        let back = x - facing * config.body.width / 2
        let tip = x + facing * config.attack.reach
        return max(back, tip) > spot.x - half && min(back, tip) < spot.x + half
            && y - config.attack.below < spot.y + config.enemy.height
            && y + config.body.height + config.attack.above > spot.y
    }

    private func slamTargets() {
        func isInReach(_ spot: LevelLayout.Spot) -> Bool {
            abs(spot.x - x) <= config.slam.reach && abs(spot.y - y) < 1
        }
        if !targetCut, isInReach(level.target) { cutTarget() }
        if enemy == .standing, isInReach(level.enemy) { cutEnemy() }
    }

    private func cutTarget() {
        targetCut = true
        emit(.targetCut, at: level.target)
    }

    private func cutEnemy() {
        enemy = .cut
        emit(.enemyCut, at: level.enemy)
    }

    // MARK: Helpers

    private func emit(_ kind: PlayerEvent.Kind, side: Double = 0) {
        events.append(PlayerEvent(kind: kind, x: x, y: y, side: side))
    }

    private func emit(_ kind: PlayerEvent.Kind, at spot: LevelLayout.Spot) {
        events.append(PlayerEvent(kind: kind, x: spot.x, y: spot.y))
    }

    private static func approach(_ value: Double, _ goal: Double, _ step: Double) -> Double {
        value < goal ? min(value + step, goal) : max(value - step, goal)
    }
}
