import Foundation

/// The rules of the run. It knows nothing about drawing, so the tests can play it without a screen.
/// `PlayerController` in Web/index.html follows the same steps in the same order.
final class PlayerController {
    let config: GameConfig
    /// Endless mode adds to it and drops from it on the way.
    private(set) var level: LevelLayout
    /// Set by the scene before every step. Without a screen everything counts as visible.
    var visible = VisibleArea()

    private(set) var x = 0.0
    private(set) var y = 0.0
    private(set) var vx = 0.0
    private(set) var vy = 0.0
    private(set) var facing = 1.0
    private(set) var movement = MovementState.run
    private(set) var action = ActionState.none
    private(set) var attackTime = 0.0
    /// The current slash of the chain, from 0.
    private(set) var slash = 0
    private(set) var combo = 0
    private(set) var comboTime = 0.0
    private(set) var rounds = 0
    private(set) var targetCut = false
    /// The second part of a dash: straight through the enemy it was aimed at.
    private(set) var isPassing = false
    private(set) var enemies: [Enemy] = []
    /// The last lantern that was passed, as an index. -1 means none yet.
    private(set) var lantern = -1
    private(set) var falls = 0
    private(set) var wallJumps = 0
    private(set) var time = 0.0
    private(set) var clearedTime = 0.0
    private(set) var events: [PlayerEvent] = []
    private(set) var arrows: [Arrow] = []
    /// The Oni's ink waves.
    private(set) var waves: [Wave] = []
    /// Counts only in a stage. Without a heart the run goes back to the last lantern.
    private(set) var hearts = 0
    /// How often a strike or an arrow has hit the ninja.
    private(set) var hurts = 0
    /// The points from cuts, before the bonuses at the gate.
    private(set) var points = 0
    /// Set from outside while a second chance can be offered. Without it nothing here ever happens.
    var offersRevive = false
    /// Out of hearts, and waiting for `revive`.
    private(set) var isDown = false
    private var hasRevived = false
    /// Every cut guard, also one that Endless mode has brought back.
    private(set) var kills = 0
    /// How full the meter of the ultimate is.
    private(set) var charge = 0
    /// Seconds since the ultimate began, or nil.
    private(set) var ultimate: Double?
    private(set) var ultimateWay = 1.0
    private var hasUltimateCut = false
    /// Endless mode: how many guard posts were opened, plus one.
    private(set) var wave = 0
    private(set) var isOver = false
    private(set) var sections: [PlacedSection] = []
    /// How many sections there have been in this run.
    private(set) var sectionCount = 0
    /// How far to the right the ninja has come.
    private(set) var distance = 0.0
    /// The light the ninja has reached, counted up without end.
    private(set) var theme = 0
    /// Seconds in which a slash still counts as one from the wall.
    private var wallTime = 0.0
    /// The current slash came from a wall. It cuts everyone in reach once.
    private(set) var isWallCut = false
    private var isWallCutDone = false
    private var wallWay = 1.0
    /// The same seed gives the same run. It counts from the next `restart` and has to lie between 1 and 2147483646.
    var seed = 1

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
    private var steerFacing = 1.0
    private var chainTime = 0.0
    private var hasNextSlash = false
    private var dashTime = 0.0
    private var dashVelocity = (x: 0.0, y: 0.0)
    /// The one enemy that the current dash may cut, as an index.
    private var dashEnemy: Int?
    private var dashExit = 0.0
    private var dashFrom = 0.0
    private var dashGoal = 0.0
    /// On the way up beside the edge of the enemy's floor.
    private var isRising = false
    /// The direction that belongs to the last attack press.
    private var attackWay = 1.0
    /// When the current slash hit something, or nil.
    private var hitTime: Double?
    private var isTargetCounted = false
    private var attackGap = 0.0
    private var returnTime = 0.0
    /// The number of the current slash since the start. One slash hits an enemy once.
    private var swings = 0
    /// The points at the start of the Oni's current part. A new try begins with them.
    private var pointsBefore = 0

    init(config: GameConfig = .standard, level: LevelLayout = .firstStage) {
        self.config = config
        self.level = level
        restart()
    }

    /// Every enemy counts once per run, also after a new round has brought it back.
    var cuts: Int { (isTargetCounted ? 1 : 0) + enemies.filter(\.isCounted).count }
    var skipped: Int { enemies.count + (level.target == nil ? 0 : 1) - cuts }
    var isGrounded: Bool { movement == .run || (movement == .cleared && vy == 0) }
    var canRestart: Bool { movement == .cleared && clearedTime >= config.finish.restartDelay }

    var oni: Enemy? { enemies.first { $0.role == .oni } }
    var isGateOpen: Bool { oni.map { $0.phase == .cut } ?? true }

    // MARK: Score

    /// Endless mode: metres to the right, and the score with them.
    var metres: Int { Int(distance / config.rift.metre) }
    var runScore: Int { points + metres * config.rift.perMetre }

    /// The bonuses count once the gate is reached.
    var timeBonus: Int {
        guard let stage = level.stage else { return 0 }
        return max(0, Int(((stage.par - (time - clearedTime)) * config.score.second).rounded()))
    }
    var unhurtBonus: Int { hurts == 0 ? config.score.unhurt : 0 }
    var fallCost: Int { falls * config.score.fall }
    var score: Int { max(0, points + timeBonus + unhurtBonus - fallCost) }
    /// One star for reaching the gate, the others for the score.
    var stars: Int { 1 + (level.stage?.stars.filter { score >= $0 }.count ?? 0) }

    /// Each hit of a combo is worth a little more than the one before.
    private func addPoints(_ amount: Int) {
        let rules = config.score
        points += Int((Double(amount) * min(rules.most, 1 + rules.step * Double(max(0, combo - 1)))).rounded())
    }

    // MARK: Start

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
        enemies = level.enemies.map { makeEnemy(x: $0.x, y: $0.y, $0.role, level.isReady ? .standing : .hidden) }
        // Endless mode uses the same few guards over and over.
        if level.isEndless {
            var free = makeEnemy(x: 0, y: 0, .sword, .cut)
            free.time = 99
            enemies = Array(repeating: free, count: config.rift.slots)
        }
        kills = 0
        charge = 0
        ultimate = nil
        ultimateWay = 1
        hasUltimateCut = false
        wave = level.isEndless ? 1 : 0
        sections = []
        sectionCount = 0
        distance = 0
        theme = 0
        wallTime = 0
        isWallCut = false
        isWallCutDone = false
        wallWay = 1
        isOver = false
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
        steerFacing = 1
        slash = 0
        combo = 0
        comboTime = 0
        rounds = 0
        chainTime = 0
        hasNextSlash = false
        dashTime = 0
        dashVelocity = (0, 0)
        dashEnemy = nil
        dashExit = 0
        dashFrom = 0
        dashGoal = 0
        isRising = false
        isPassing = false
        attackWay = 1
        hitTime = nil
        isTargetCounted = false
        attackGap = 0
        returnTime = 0
        arrows = []
        hearts = config.hearts.most
        hurts = 0
        points = 0
        swings = 0
        waves = []
        pointsBefore = 0
        offersRevive = false
        isDown = false
        hasRevived = false
        if level.isEndless { extend() }
    }

    private func makeEnemy(x: Double, y: Double, _ role: EnemyRole, _ phase: EnemyState) -> Enemy {
        Enemy(x: x, y: y, role: role, hits: config.roles[role].hits, phase: phase, home: x)
    }

    /// Moves the run forward by one tick.
    func step(_ input: PlayerInput) {
        let dt = config.tick
        events = []
        if isDown || isOver { return }
        time += dt
        if let ultimate {
            updateUltimate(ultimate + dt, input)
            return
        }
        if movement == .cleared {
            clearedTime += dt
            vx = Self.approach(vx, 0, config.finish.braking * dt)
            vy = max(vy - config.air.gravity * dt, -config.air.fallLimit)
            updateAttack(dt)
            move(dt)
            return
        }
        // A jump pressed during a dash waits until the dash ends.
        if input.jump {
            jumpBuffer = config.jump.buffer
        } else if movement != .dash {
            jumpBuffer = max(0, jumpBuffer - dt)
        }
        attackBuffer = input.attack ? config.attack.buffer : max(0, attackBuffer - dt)
        comboTime = max(0, comboTime - dt)
        if comboTime == 0 { combo = 0 }
        groundCoyote = max(0, groundCoyote - dt)
        wallCoyote = max(0, wallCoyote - dt)
        stumbleTime = max(0, stumbleTime - dt)
        contactPause = max(0, contactPause - dt)
        bounceTime += dt
        // A thumb that rests almost in the middle counts as no steering.
        steering = abs(input.steer) < 0.1 ? 0 : max(-1, min(1, input.steer))
        if movement == .wallSlide || movement == .wallBounce {
            wallTime = config.wallCut.window
        } else {
            wallTime = movement == .run ? 0 : max(0, wallTime - dt)
        }
        steerFacing = steering == 0 ? facing : steering > 0 ? 1 : -1
        if input.ultimate, startUltimate() { return }
        // The direction belongs to the press, also when the slash has to wait.
        if input.attack { attackWay = steerFacing }
        // Once the enemy is hit, a jump or a turn ends the pass at once.
        if isPassing, dashEnemy.map({ enemies[$0].struckBy == swings }) ?? true {
            if steering * facing < 0 {
                endDash(hitWall: false)
                vx = 0
            } else if jumpBuffer > 0, isOnFloor {
                endDash(hitWall: false)
            }
        }

        updateAttack(dt)
        if input.slam { startSlam() }
        tryJump()
        steer(dt)
        fall(dt)
        move(dt)
        tryJump()
        updateTargets(dt)

        updateLanterns()
        if level.isEndless, touchesInk { fallInRun() }
        if hearts <= 0, offersRevive, !hasRevived, !touchesInk {
            isDown = true
            return
        }
        if level.isEndless, hearts <= 0 {
            isOver = true
            emit(.riftEnded)
            return
        }
        if touchesInk || hearts <= 0 {
            returnToLantern()
            return
        }
        if let finish = level.finish, isGateOpen, x >= finish.x, y >= finish.y - 1 {
            movement = .cleared
            emit(.cleared)
        }
    }

    /// Once per run the ninja stands up where it fell, with all hearts. Without it, the next step leads back to the lantern.
    func revive(isGranted: Bool) {
        guard isDown else { return }
        isDown = false
        hasRevived = true
        guard isGranted else { return }
        hearts = config.hearts.most
        contactPause = config.hearts.grace
        stumbleTime = 0
        arrows = []
        waves = []
    }

    // MARK: The ultimate

    /// Whom it would cut: everyone on the screen within its reach, mostly ahead.
    private func ultimateTargets(_ way: Double) -> [Int] {
        let rules = config.ultimate
        return enemies.indices.filter { index in
            let enemy = enemies[index], ahead = (enemy.x - x) * way
            guard enemy.phase == .standing, enemy.move != .air, enemy.move != .roar else { return false }
            return ahead <= rules.ahead && ahead >= -rules.behind && abs(enemy.y - y) <= rules.height
                && enemy.x >= visible.left && enemy.x <= visible.right
        }
    }

    /// Nothing about the movement changes: the world stands still, and then everything goes on as it was.
    private func startUltimate() -> Bool {
        guard charge >= config.ultimate.kills else { return false }
        // With nobody in reach it stays ready instead of being wasted.
        guard !ultimateTargets(steerFacing).isEmpty else {
            emit(.ultimateRefused)
            return false
        }
        charge = 0
        ultimate = 0
        hasUltimateCut = false
        if movement == .run || movement == .jump { facing = steerFacing }
        ultimateWay = steerFacing
        emit(.ultimateStarted)
        return true
    }

    private func updateUltimate(_ now: Double, _ input: PlayerInput) {
        let rules = config.ultimate
        // Presses wait until the world moves again.
        if input.jump { jumpBuffer = config.jump.buffer }
        if input.attack {
            attackBuffer = config.attack.buffer
            attackWay = abs(input.steer) < 0.1 ? facing : input.steer > 0 ? 1 : -1
        }
        ultimate = now
        if !hasUltimateCut, now >= rules.windup {
            hasUltimateCut = true
            arrows = arrows.filter { ($0.x - x) * ultimateWay > rules.ahead || ($0.x - x) * ultimateWay < -rules.behind }
            waves = []
            emit(.ultimateCut)
            for index in ultimateTargets(ultimateWay) {
                guard enemies[index].role == .oni else {
                    cutEnemy(index, isUltimate: true)
                    continue
                }
                // It breaks the Oni's guard: one hit, and a whole opening.
                if enemies[index].move != .open {
                    enemies[index].taken = 0
                    setMove(index, .open)
                    emit(.oniOpened, x: enemies[index].x, y: enemies[index].y)
                }
                strikeOni(index, isUltimate: true)
            }
        }
        // A dash whose guard was cut on the way ends here.
        if movement == .dash, !isPassing, let index = dashEnemy, enemies[index].phase == .cut { endDash(hitWall: false) }
        guard now >= rules.windup + rules.rest else { return }
        ultimate = nil
        contactPause = max(contactPause, rules.grace)
        stumbleTime = 0
        emit(.ultimateEnded)
    }

    private func addCharge() {
        guard charge < config.ultimate.kills else { return }
        charge = min(config.ultimate.kills, charge + (isWallCutting ? config.wallCut.charge : 1))
        if charge == config.ultimate.kills { emit(.ultimateReady) }
    }

    // MARK: The wall cut

    /// Counts while the slash is on its way, so a slam after it is worth what it always was.
    private var isWallCutting: Bool { isWallCut && action == .slashing }

    /// One long stroke of ink. It hits everyone in reach once, but not through paper.
    private func cleave(_ way: Double, reach: Double, height: Double) {
        let body = config.body
        let below = max(height, config.attack.below), above = max(height, config.attack.above)
        isWallCutDone = true
        emit(.wallCut, side: way)
        func isInReach(_ spotX: Double, _ spotY: Double, _ tall: Double) -> Bool {
            let ahead = (spotX - x) * way
            return ahead > 0 && ahead < reach && y - below < spotY + tall && y + body.height + above > spotY
                && !isBlocked(from: (x, y + body.height / 2), to: (spotX, spotY + tall / 2))
        }
        let cut = arrows.filter { isInReach($0.x, $0.y, 0) }
        arrows = arrows.filter { !isInReach($0.x, $0.y, 0) }
        for arrow in cut {
            addPoints(config.arrow.score)
            emit(.arrowCut, x: arrow.x, y: arrow.y)
        }
        for index in enemies.indices {
            let enemy = enemies[index]
            guard enemy.phase == .standing, enemy.move != .air, enemy.struckBy != swings,
                  isInReach(enemy.x, enemy.y, size(of: enemy).height) else { continue }
            if enemy.role == .oni { strikeOni(index) } else { strikeEnemy(index) }
        }
    }

    // MARK: The ink arc

    /// How far ahead of the ninja the arc reaches.
    var arcReach: Double {
        max((dashExit - x) * facing, 0) + config.attack.slashes[slash].reach + config.arc.ahead
    }

    /// Runs on from the guard that was just hit. Only where guards walk: the chain test stays as it is.
    private func sweepArc(from hit: Int) {
        guard level.moves, movement == .dash else { return }
        if isWallCut {
            cleave(facing, reach: arcReach + config.wallCut.ahead, height: 0)
            return
        }
        let tip = arcReach
        func isInReach(_ spotX: Double, _ spotY: Double, _ height: Double) -> Bool {
            let ahead = (spotX - x) * facing
            return ahead > 0 && ahead < tip && y - config.attack.below < spotY + height
                && y + config.body.height + config.attack.above > spotY
        }
        let cut = arrows.filter { isInReach($0.x, $0.y, 0) }
        arrows = arrows.filter { !isInReach($0.x, $0.y, 0) }
        for arrow in cut {
            addPoints(config.arrow.score)
            emit(.arrowCut, x: arrow.x, y: arrow.y)
        }
        for index in enemies.indices where index != hit && enemies[index].role != .oni {
            let enemy = enemies[index]
            guard enemy.phase == .standing, enemy.move == .windup, isInReach(enemy.x, enemy.y, config.enemy.height) else { continue }
            setMove(index, .rest)
            enemies[index].isRushing = false
            enemies[index].pause = config.arc.stagger
            emit(.staggered, x: enemy.x, y: enemy.y)
        }
    }

    // MARK: Walking guards

    /// Patrols around its place, and comes closer once it sees the ninja. Never while it warns, strikes or rests,
    /// and never while a dash is on its way to it.
    private func updateWalk(_ index: Int, _ dt: Double) {
        enemies[index].walk = 0
        let rules = config.walk, enemy = enemies[index], own = rules[enemy.role]
        guard level.moves, enemy.move == .rest, enemy.moveTime >= enemy.pause,
              !(movement == .dash && dashEnemy == index) else { return }
        let far = abs(x - enemy.x), toward: Double = x > enemy.x ? 1 : x < enemy.x ? -1 : 0
        let hunt = config.hunt, isHunting = level.isEndless
        let sees = far < (isHunting ? hunt.sight : rules.sight) && abs(y - enemy.y) < (isHunting ? hunt.height : rules.height)
        let faster = isHunting ? min(config.rift.fastest, 1 + config.rift.faster * Double(wave - 1)) : 1
        let keep = isHunting && enemy.role == .archer ? hunt.shootFrom : own.keep
        var way = 0.0, speed = own.speed * faster
        if sees {
            if far > keep, isHunting || enemy.role != .archer {
                way = toward
                // From afar it runs. The last steps are slow, so nobody is suddenly on top of the ninja.
                if isHunting, far > keep + hunt.slow { speed = hunt[enemy.role] * faster }
            } else if own.backs, far < own.keep - 20 {
                way = -toward
            }
        } else {
            enemies[index].wait = max(0, enemy.wait - dt)
            guard enemies[index].wait == 0 else { return }
            guard (enemy.x - enemy.home) * enemy.way < rules.patrol else {
                turnBack(index)
                return
            }
            way = enemy.way
            speed *= rules.patrolSpeed
        }
        if isHunting, sees, tryLeap(index, way) { return }
        guard way != 0 else { return }
        let next = enemy.x + way * speed * dt
        guard canStand(index, at: next, way, leash: level.isEndless ? .infinity : own.leash) else {
            if !sees { turnBack(index) }
            return
        }
        enemies[index].x = next
        enemies[index].walk = way * speed
        if !sees { enemies[index].facing = way }
    }

    private func turnBack(_ index: Int) {
        enemies[index].way = -enemies[index].way
        enemies[index].wait = config.walk.wait
    }

    /// On its own floor, clear of the edges, of paper and of the other guards.
    private func canStand(_ index: Int, at spotX: Double, _ way: Double, leash: Double) -> Bool {
        let enemy = enemies[index], tall = config.enemy.height
        guard (spotX - enemy.home) * way <= leash, hasFloor(at: spotX, enemy.y), spotX >= enemy.left, spotX <= enemy.right else { return false }
        return !enemies.indices.contains { other in
            guard other != index, enemies[other].phase != .cut, enemies[other].phase != .hidden else { return false }
            return places(of: enemies[other]).contains { place in
                abs(place.y - enemy.y) < tall && (place.x - spotX) * way > 0 && abs(place.x - spotX) < config.walk.spacing
            }
        }
    }

    /// Where a guard stands and, during a leap, where it will land.
    private func places(of enemy: Enemy) -> [(x: Double, y: Double)] {
        guard enemy.isLeaping else { return [(enemy.x, enemy.y)] }
        let goal = (x: enemy.leapTo, y: enemy.leapToFloor)
        return enemy.move == .crouch ? [(enemy.x, enemy.y), goal] : [goal]
    }

    /// Room for a guard: floor under both feet and no paper in the way. In Endless mode the floors of two sections may
    /// meet between the feet.
    private func hasFloor(at spotX: Double, _ floor: Double) -> Bool {
        let left = spotX - config.walk.margin, right = spotX + config.walk.margin
        func isUnder(_ from: Double, _ to: Double) -> Bool {
            level.solids.contains { abs(floor - $0.top) < 0.001 && from >= $0.left && to <= $0.right }
        }
        guard isUnder(left, right) || (level.isEndless && isUnder(left, left) && isUnder(right, right)) else { return false }
        return !hasPaper(at: spotX, floor)
    }

    private func hasPaper(at spotX: Double, _ floor: Double) -> Bool {
        let left = spotX - config.walk.margin, right = spotX + config.walk.margin, head = floor + config.enemy.height
        return level.solids.contains { right > $0.left && left < $0.right && head > $0.bottom && floor < $0.top }
    }

    // MARK: Hunting guards, only in Endless mode

    /// Crouches for a jump to the ninja's floor when there is no way on foot. One guard at a time, and never onto the ninja.
    private func tryLeap(_ index: Int, _ way: Double) -> Bool {
        let rules = config.hunt.leap, enemy = enemies[index], spacing = config.walk.spacing
        guard wave >= rules.from, enemy.ready <= 0, !enemy.isPost, enemy.role == .sword || enemy.role == .spear, movement == .run else { return false }
        let isSameFloor = abs(y - enemy.y) < 1, rise = y - enemy.y
        guard rise <= rules.up, rise >= -rules.down else { return false }
        if isSameFloor, way == 0 || canStand(index, at: enemy.x + way * 12, way, leash: .infinity) { return false }
        let isBusy = enemies.indices.contains { other in
            let next = enemies[other]
            guard next.phase == .standing else { return false }
            return next.isLeaping || (isSameFloor && other != index && abs(next.x - enemy.x) < spacing + 14)
        }
        guard !isBusy else { return false }
        let side: Double = enemy.x < x ? -1 : 1
        for at in [side, -side] {
            let goal = x + at * rules.near
            guard abs(goal - enemy.x) <= rules.farthest, hasFloor(at: goal, y), isArcFree(enemy, goal, y) else { continue }
            let isTaken = enemies.indices.contains { other in
                let next = enemies[other]
                return other != index && (next.phase == .step || next.phase == .standing)
                    && abs(next.y - y) < config.enemy.height && abs(next.x - goal) < spacing
            }
            guard !isTaken else { continue }
            enemies[index].leapFrom = enemy.x
            enemies[index].leapFromFloor = enemy.y
            enemies[index].leapTo = goal
            enemies[index].leapToFloor = y
            if goal != enemy.x { enemies[index].facing = goal > enemy.x ? 1 : -1 }
            setMove(index, .crouch)
            emit(.enemyCrouched, x: enemy.x, y: enemy.y)
            return true
        }
        return false
    }

    /// The place on the way of a leap, for a share of it from 0 to 1.
    private func leapSpot(_ enemy: Enemy, _ share: Double) -> (x: Double, y: Double) {
        let lift = 4 * share * (1 - share) * config.hunt.leap.rise
        return (
            enemy.leapFrom + (enemy.leapTo - enemy.leapFrom) * share,
            enemy.leapFromFloor + (enemy.leapToFloor - enemy.leapFromFloor) * share + lift
        )
    }

    private func isArcFree(_ enemy: Enemy, _ goal: Double, _ floor: Double) -> Bool {
        var path = enemy
        (path.leapFrom, path.leapFromFloor, path.leapTo, path.leapToFloor) = (enemy.x, enemy.y, goal, floor)
        return !(1..<30).contains { part in
            let spot = leapSpot(path, Double(part) / 30)
            return hasPaper(at: spot.x, spot.y)
        }
    }

    private func updateLeap(_ index: Int, _ dt: Double) {
        let rules = config.hunt.leap
        enemies[index].moveTime += dt
        let enemy = enemies[index]
        guard enemy.move == .air else {
            if enemy.moveTime >= rules.windup { setMove(index, .air) }
            return
        }
        let share = min(1, enemy.moveTime / rules.air)
        guard share >= 1 else {
            (enemies[index].x, enemies[index].y) = leapSpot(enemy, share)
            return
        }
        (enemies[index].x, enemies[index].y) = (enemy.leapTo, enemy.leapToFloor)
        enemies[index].home = enemy.leapTo
        enemies[index].pause = rules.rest
        enemies[index].ready = rules.again
        setMove(index, .rest)
        // Whoever stands there by now is not run over.
        if abs(x - enemy.leapTo) < config.walk.spacing { contactPause = max(contactPause, rules.rest) }
        emit(.enemyLanded, x: enemy.leapTo, y: enemy.leapToFloor)
    }

    /// A charge needs a free floor, a clear view and a guard on the screen.
    private func canRush(_ index: Int) -> Bool {
        let rules = config.hunt.rush, enemy = enemies[index], far = abs(x - enemy.x)
        let half = config.enemy.width / 2, middle = enemy.y + config.enemy.height / 2
        guard level.isEndless, let from = rules.from(enemy.role), wave >= from, enemy.ready <= 0,
              far >= rules.nearest, far <= rules.farthest, abs(y - enemy.y) < 1,
              enemy.x - half >= visible.left, enemy.x + half <= visible.right else { return false }
        return !isBlocked(from: (enemy.x, middle), to: (x, middle))
            && canStand(index, at: enemy.x + enemy.facing * 60, enemy.facing, leash: .infinity)
    }

    private func updateRush(_ index: Int, _ dt: Double) {
        let rules = config.hunt.rush, enemy = enemies[index], next = enemy.x + enemy.facing * rules.speed * dt
        var isOver = enemy.moveTime >= rules.time || !canStand(index, at: next, enemy.facing, leash: .infinity)
        if !isOver { enemies[index].x = next }
        let ahead = (x - enemies[index].x) * enemy.facing
        if contactPause == 0, movement != .dash, isAtHeight(of: enemy), ahead > -config.body.width / 2, ahead < rules.reach {
            hurt(enemy.facing)
            isOver = true
        }
        guard isOver else { return }
        enemies[index].pause = rules.rest
        enemies[index].ready = rules.again
        enemies[index].isRushing = false
        attackGap = config.enemy.attackGap
        setMove(index, .rest)
    }

    // MARK: Endless mode

    /// The next number from 0 to 1. The same seed gives the same run.
    private func nextRandom() -> Double {
        seed = seed * 48271 % 2_147_483_647
        return Double(seed) / 2_147_483_647
    }

    /// How many guards are left at the post where the ninja is, or 0.
    var postGuards: Int {
        guard let post = sections.first(where: { $0.door != nil && $0.x < x + 60 && x < $0.end }) else { return 0 }
        return enemies.filter { $0.section == post.id && $0.phase != .cut }.count
    }

    /// The rules of one guard. In Endless mode they get harder from post to post.
    private func rules(of enemy: Enemy) -> GameConfig.Enemy {
        var rules = config.rules(for: enemy.role)
        guard level.isEndless else { return rules }
        let rift = config.rift
        rules.rest *= max(rift.restLeast, 1 - rift.restLess * Double(wave - 1))
        rules.windup *= max(rift.windLeast, 1 - rift.windLess * Double(max(0, wave - rift.hasty)))
        rules.attackers = wave >= rift.fourth ? 4 : wave >= rift.third ? 3 : wave >= rift.second ? 2 : 1
        return rules
    }

    private func updateRift() {
        guard level.isEndless else { return }
        distance = max(distance, x - level.start.x)
        extend()
        let reached = (sections.last { $0.x <= x } ?? sections[0]).theme
        if reached > theme {
            theme = reached
            emit(.themeChanged)
        }
        for index in sections.indices {
            let id = sections[index].id
            guard let door = sections[index].door,
                  !enemies.contains(where: { $0.section == id && $0.phase != .cut }) else { continue }
            sections[index].door = nil
            wave += 1
            points += config.rift.bonus * wave
            hearts = min(config.hearts.most, hearts + 1)
            join()
            emit(.postOpened, x: door.left + 15, y: door.bottom)
        }
    }

    /// Adds sections ahead and drops the ones far behind.
    private func extend() {
        let rules = config.rift, before = sectionCount
        while sections.last.map({ $0.end < x + rules.ahead }) ?? true { addSection() }
        guard sectionCount != before else { return }
        while sections.count > 2, sections[0].end < x - rules.behind {
            let id = sections.removeFirst().id
            for index in enemies.indices where enemies[index].phase != .cut {
                let isLeft = enemies[index].section == id && enemies[index].phase != .standing
                guard isLeft || enemies[index].x < x - rules.behind else { continue }
                enemies[index].phase = .cut
                enemies[index].time = 99
            }
        }
        join()
    }

    private func addSection() {
        let rules = config.rift, id = sectionCount, last = sections.last
        let left = last?.end ?? 0, floor = last.map { $0.y + $0.rise } ?? 0
        let isPost = id % rules.post == rules.post - 1
        // The first one is always the open field, and nothing comes twice in a row.
        let choice = RiftSection.all.filter {
            ($0.door != nil) == isPost && $0.name != last?.name && floor + $0.rise >= rules.low && floor + $0.rise <= rules.high
        }
        let plan = id == 0 ? RiftSection.all[0] : choice[Int(nextRandom() * Double(choice.count))]
        func moved(_ solid: LevelLayout.Solid) -> LevelLayout.Solid {
            LevelLayout.Solid(left: solid.left + left, bottom: solid.bottom + floor, right: solid.right + left, top: solid.top + floor)
        }
        let light = theme(at: left)
        let isAfterPost = sections.contains { $0.door != nil }
        sections.append(PlacedSection(
            id: id, name: plan.name, theme: light, x: left, y: floor, width: plan.width, rise: plan.rise, solids: plan.solids.map(moved),
            ink: plan.ink.map { LevelLayout.Ink(left: $0.lowerBound + left, right: $0.upperBound + left, surface: floor - 75) },
            door: plan.door.map(moved)
        ))
        sectionCount += 1
        let depth = wave + (isAfterPost ? 1 : 0)
        let share = Double(plan.spots.count) * (rules.crowd + rules.crowdMore * Double(depth - 1))
        var archers = 0
        for spot in plan.spots.prefix(Int((share + 0.5).rounded(.down))) {
            guard let slot = enemies.firstIndex(where: { $0.phase == .cut && $0.time >= rules.clear }) else { return }
            let role = pickRole(depth, mayShoot: archers < rules.archers)
            if role == .archer { archers += 1 }
            enemies[slot] = makeEnemy(x: left + spot.x, y: floor + spot.y, role, .hidden)
            enemies[slot].section = id
            enemies[slot].theme = light
            enemies[slot].hits = min(config.armor.hitsMost, enemies[slot].hits + pickPlates(at: left))
            enemies[slot].isPost = isPost
            // The guards of a post stay there, because its screen waits for them.
            if isPost {
                enemies[slot].left = left + 30
                enemies[slot].right = left + plan.width - 60
            }
        }
    }

    /// Which light a section has: one step for every so many metres or cut guards, never back.
    private func theme(at left: Double) -> Int {
        let rules = config.themes, share = max(left / config.rift.metre / rules.metres, Double(kills) / rules.kills)
        return max(sections.last?.theme ?? 0, Int(share.rounded(.down)))
    }

    private func pickPlates(at left: Double) -> Int {
        let rules = config.armor, growth = max(left / config.rift.metre / rules.metres, Double(kills) / rules.kills), pick = nextRandom()
        let veterans = max(0, min(rules.veteranMost, (growth - rules.veteranFrom) * rules.veteranSlope))
        let single = max(0, min(rules.most, (growth - rules.from) * rules.slope))
        return pick < veterans ? 2 : pick < veterans + single ? 1 : 0
    }

    private func pickRole(_ depth: Int, mayShoot: Bool) -> EnemyRole {
        let shares = config.rift.roles.filter { depth >= $0.from && ($0.role != .archer || mayShoot) }
        var pick = nextRandom() * shares.reduce(0) { $0 + $1.share }
        var role = EnemyRole.sword
        for share in shares {
            role = share.role
            pick -= share.share
            if pick < 0 { break }
        }
        return role
    }

    /// The blocks of all sections, shut screens and the end of the paper behind.
    private func join() {
        let first = sections[0]
        var solids = [LevelLayout.Solid(left: first.x - 60, bottom: first.y - 1500, right: first.x, top: first.y + 1500)]
        for section in sections {
            solids += section.solids
            if let door = section.door { solids.append(door) }
        }
        level.solids = solids
        level.ink = sections.flatMap(\.ink)
    }

    /// A fall costs a heart and leads back to where the section begins.
    private func fallInRun() {
        let section = sections.last { $0.x <= x } ?? sections[0], left = hearts - 1
        returnToLantern(LevelLayout.Spot(x: section.x + 60, y: section.y))
        hearts = left
        contactPause = config.hearts.grace
        // Guards that wait there let the ninja get up first.
        for index in enemies.indices {
            let enemy = enemies[index]
            guard enemy.phase == .standing, enemy.move != .air, abs(enemy.x - x) <= config.hunt.rush.farthest else { continue }
            setMove(index, .rest)
            enemies[index].isRushing = false
            enemies[index].pause = config.hearts.grace
        }
    }

    // MARK: Ink and lanterns

    private func updateLanterns() {
        let next = lantern + 1
        guard next < level.lanterns.count else { return }
        let spot = level.lanterns[next]
        guard x >= spot.x, y >= spot.y - 1 else { return }
        lantern = next
        hearts = config.hearts.most
        emit(.lanternLit, x: spot.x, y: spot.y)
    }

    private var touchesInk: Bool {
        level.ink.contains { x > $0.left && x < $0.right && y < $0.surface - config.ink.depth }
    }

    /// Beaten enemies stay beaten and the clock goes on.
    private func returnToLantern(_ place: LevelLayout.Spot? = nil) {
        emit(.fell)
        let spot = place ?? (lantern >= 0 ? level.lanterns[lantern] : level.start)
        falls += 1
        arrows = []
        waves = []
        resetOni()
        hearts = config.hearts.most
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
        dashTime = 0
        isPassing = false
        dashEnemy = nil
        chainTime = 0
        combo = 0
        comboTime = 0
        hasNextSlash = false
        if level.stage != nil { contactPause = config.hearts.grace }
        emit(.returned)
    }

    // MARK: Action

    /// The action state runs beside the movement state. Only a dash links the two.
    private func updateAttack(_ dt: Double) {
        let slashes = config.attack.slashes, now = slashes[slash]
        chainTime = max(0, chainTime - dt)
        if action != .none {
            // On the way to an enemy the blade is held back, so the cut lands on arrival.
            attackTime = movement == .dash && !isPassing ? min(attackTime + dt, now.hitFrom) : attackTime + dt
            if action == .slashing, attackBuffer > 0 {
                hasNextSlash = true
                attackBuffer = 0
            }
            let mayFollow = hasNextSlash && hitTime.map { attackTime >= $0 + config.attack.afterHit } ?? false
            if action == .slashing, mayFollow || attackTime >= now.cut { action = .recovering }
            if action == .recovering, attackTime >= now.cut + now.recovery {
                action = .none
                chainTime = config.attack.chainWindow
            }
        }
        guard action != .slashing, hasNextSlash || attackBuffer > 0, movement != .cleared else { return }
        swings += 1
        slash = action == .recovering || chainTime > 0 ? (slash + 1) % slashes.count : 0
        action = .slashing
        attackTime = 0
        attackBuffer = 0
        hasNextSlash = false
        chainTime = 0
        hitTime = nil
        dashEnemy = nil
        isWallCut = level.moves && wallTime > 0 && movement != .groundSlam
        isWallCutDone = false
        // From the wall it goes away from it, whatever is held.
        wallWay = movement == .wallSlide ? -wallSide : attackWay
        if isPassing, attackWay != facing {
            endDash(hitWall: false)
            vx = 0
        }
        if movement == .run || movement == .jump { facing = attackWay }
        emit(.attacked)
        startDash()
    }

    // MARK: Attack dash

    /// One press, one target: the nearest standing enemy in the pressed direction that is on screen, in range
    /// and not behind paper.
    private func dashTarget() -> Int? {
        let dash = config.dash
        var best: Int?
        var nearest = Double.infinity
        for (index, enemy) in enemies.enumerated() where enemy.phase == .standing && enemy.move != .air {
            let size = self.size(of: enemy)
            let ahead = (enemy.x - x) * attackWay, height = enemy.y - y
            let distance = (ahead * ahead + height * height).squareRoot()
            guard ahead > 0, distance <= dash.range, abs(height) <= dash.height, distance < nearest else { continue }
            guard enemy.x - size.width / 2 >= visible.left, enemy.x + size.width / 2 <= visible.right,
                  enemy.y >= visible.bottom, enemy.y + size.height <= visible.top else { continue }
            guard !isBlocked(from: (x, y + config.body.height / 2), to: (enemy.x, enemy.y + size.height / 2)) else { continue }
            best = index
            nearest = distance
        }
        return best
    }

    /// Whether a straight line touches a solid.
    private func isBlocked(from start: (x: Double, y: Double), to end: (x: Double, y: Double)) -> Bool {
        level.solids.contains { solid in
            var first = 0.0, last = 1.0
            let sides = [(start.x, end.x - start.x, solid.left, solid.right), (start.y, end.y - start.y, solid.bottom, solid.top)]
            for (origin, way, low, high) in sides {
                if way == 0 {
                    if origin <= low || origin >= high { return false }
                    continue
                }
                let one = (low - origin) / way, two = (high - origin) / way
                first = max(first, min(one, two))
                last = min(last, max(one, two))
            }
            return first < last
        }
    }

    /// Where a dash through this enemy may end: past it, on the same floor, clear of paper and short of the next enemy.
    /// Without room it ends in front of the enemy.
    private func exitBehind(_ index: Int, _ way: Double) -> Double {
        let dash = config.dash, enemy = enemies[index], half = config.body.width / 2, tall = config.body.height
        let from = enemy.x - way * dash.stop
        for past in stride(from: dash.through, to: -dash.stop, by: -8) {
            let exit = enemy.x + way * past, far = exit + way * dash.margin
            let left = min(from, far) - half, right = max(from, far) + half
            let hasFloor = level.solids.contains {
                abs(enemy.y - $0.top) < 0.001 && far - half >= $0.left && far + half <= $0.right
            }
            let hasPaper = level.solids.contains {
                right > $0.left && left < $0.right && enemy.y + tall > $0.bottom && enemy.y < $0.top
            }
            let isCrowded = enemies.indices.contains { other in
                let next = enemies[other]
                return other != index && (next.phase == .standing || next.phase == .step)
                    && abs(next.y - enemy.y) < tall && (next.x - enemy.x) * way > 0 && (next.x - exit) * way < dash.spacing
            }
            if hasFloor, !hasPaper, !isCrowded { return exit }
        }
        return from
    }

    /// Where to rise beside the edge of the enemy's own floor, or nil when nothing of it is in the way.
    private func bendBefore(_ enemy: Enemy, _ way: Double, _ goalX: Double) -> Double? {
        let floor = level.solids.first { abs(enemy.y - $0.top) < 0.001 && enemy.x > $0.left && enemy.x < $0.right }
        guard let floor, y < enemy.y else { return nil }
        let edge = (way > 0 ? floor.left : floor.right) - way * config.body.width / 2
        guard (edge - x) * way >= 0, (goalX - edge) * way > 0 else { return nil }
        let place = edge - way * config.dash.margin
        return (place - x) * way > 0 ? place : x
    }

    private func startDash() {
        // Without a valid enemy this stays a normal slash.
        guard movement != .groundSlam, let index = dashTarget() else { return }
        let dash = config.dash, enemy = enemies[index]
        let way: Double = enemy.x > x ? 1 : -1
        let distance = abs(enemy.x - x)
        facing = way
        if distance <= dash.nearest, abs(enemy.y - y) < config.body.height { return }
        let goalX = distance <= dash.stop ? x : enemy.x - way * dash.stop
        // From below the enemy's floor the way leads up beside its edge first, then level over it.
        let bendX = bendBefore(enemy, way, goalX), firstX = bendX ?? goalX
        let far = max(0.001, ((firstX - x) * (firstX - x) + (enemy.y - y) * (enemy.y - y)).squareRoot())
        movement = .dash
        dashEnemy = index
        dashExit = exitBehind(index, way)
        isPassing = false
        dashFrom = max(0, vx * way)
        dashTime = min(dash.longest, far / dash.speed)
        dashGoal = goalX
        isRising = bendX != nil
        dashVelocity = ((firstX - x) / far * dash.speed, (enemy.y - y) / far * dash.speed)
        groundCoyote = 0
        wallCoyote = 0
        slideTime = 0
        wallSide = 0
        stumbleTime = 0
        emit(.dashed)
    }

    /// Beside the edge and as high as the enemy's floor: on to the enemy.
    private func startLevel() -> Bool {
        guard isRising, let index = dashEnemy else { return false }
        let left = (dashGoal - x) * facing
        guard left > 0, abs(y - enemies[index].y) <= config.dash.margin else { return false }
        isRising = false
        y = enemies[index].y
        dashTime = left / config.dash.speed
        dashVelocity = (facing * config.dash.speed, 0)
        return true
    }

    /// Goes on level through the enemy. Returns false when there is no room for it.
    private func startPass() -> Bool {
        guard !isPassing, let index = dashEnemy else { return false }
        let left = (dashExit - x) * facing
        guard left > 0.001, abs(y - enemies[index].y) <= 1 else { return false }
        isPassing = true
        dashTime = left / config.dash.speed
        dashVelocity = (facing * config.dash.speed, 0)
        return true
    }

    /// Hands control back at once. The dash never goes on after a collision.
    private func endDash(hitWall: Bool) {
        dashTime = 0
        movement = isOnFloor ? .run : .jump
        isPassing = false
        // The speed carries on: never slower than before the dash.
        vx = hitWall ? 0 : facing * max(config.dash.exitSpeed, dashFrom)
        vy = movement == .run || hitWall ? 0 : config.dash.exitRise
        emit(hitWall ? .dashStopped : .dashEnded)
    }

    private var isOnFloor: Bool {
        let half = config.body.width / 2
        return level.solids.contains { abs(y - $0.top) < 0.001 && x + half > $0.left && x - half < $0.right }
    }

    // MARK: Movement

    private func startSlam() {
        guard movement != .run, movement != .groundSlam, !(movement == .dash && isOnFloor) else { return }
        movement = .groundSlam
        isPassing = false
        dashTime = 0
        hangTime = config.slam.hang
        wallCoyote = 0
        groundCoyote = 0
        vx *= config.slam.drift
        vy = 0
        emit(.slamStarted)
    }

    /// Uses a buffered jump as soon as the ground or a wall allows it.
    private func tryJump() {
        guard jumpBuffer > 0, movement != .groundSlam, movement != .dash else { return }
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
        if movement == .dash {
            vx = dashVelocity.x
            return
        }
        guard movement != .groundSlam, movement != .wallSlide else { return }
        var goal: Double
        var rate: Double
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
            // Speed from a dash fades instead of stopping short.
            if steering * vx > 0, abs(vx) > config.run.speed { rate = config.run.easing }
        }
        if stumbleTime > 0 { goal *= config.enemy.stumbleSpeed }
        vx = Self.approach(vx, goal, rate * dt)
    }

    private func fall(_ dt: Double) {
        if movement == .dash {
            vy = dashVelocity.y
            return
        }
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
        let wasRunning = movement == .run, isDashing = movement == .dash
        var isStopped = false

        x += vx * dt
        for solid in level.solids where overlaps(solid) {
            x = vx > 0 ? solid.left - half : solid.right + half
            vx = 0
            isStopped = true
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
            if isDashing, !landed { isStopped = true }
        }
        if movement == .cleared { return }
        if isDashing {
            dashTime -= dt
            if isStopped {
                endDash(hitWall: true)
                // The wall can be gripped in the same step, so a waiting jump becomes a wall jump.
                if movement != .run { updateWall(dt) }
            } else if landed || dashTime <= 1e-9, !startLevel(), !startPass() {
                endDash(hitWall: false)
            }
            return
        }

        if landed {
            if movement == .groundSlam {
                emit(.slamLanded)
                slamTargets()
                // A slam keeps the chain alive.
                chainTime = config.attack.chainWindow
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
        // At a post they step out on both sides, so nobody is left behind the ninja and the screen always opens.
        let ahead = enemy.isPost ? abs(enemy.x - x) : (enemy.x - x) * facing
        return ahead >= config.entrance.clearance && ahead <= triggerDistance
            && y >= enemy.y - level.below && y <= enemy.y + config.entrance.above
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
            if level.isEndless {
                guard enemy.time >= entrance.curl, abs(enemy.x - x) >= entrance.clearance, !isTaken(index) else { return }
                enemies[index].facing = x > enemy.x ? 1 : -1
                enter(index, .step, .enemyStepped)
                return
            }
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

    /// A hunting guard may stand in front of the tear, or be about to land there. Then the one inside waits.
    private func isTaken(_ index: Int) -> Bool {
        let enemy = enemies[index]
        return enemies.indices.contains { other in
            guard other != index, enemies[other].phase == .step || enemies[other].phase == .standing else { return false }
            return places(of: enemies[other]).contains {
                abs($0.x - enemy.x) < config.walk.spacing && abs($0.y - enemy.y) < config.enemy.height
            }
        }
    }

    private func enter(_ index: Int, _ phase: EnemyState, _ event: PlayerEvent.Kind, combo: Int = 0) {
        enemies[index].phase = phase
        enemies[index].time = 0
        enemies[index].pause = 0
        setMove(index, .rest)
        emit(event, x: enemies[index].x, y: enemies[index].y, combo: combo)
    }

    // MARK: Targets

    private func updateTargets(_ dt: Double) {
        let isStriking = action == .slashing && (movement != .dash || isPassing)
            && attackTime >= config.attack.slashes[slash].hitFrom
        let touch = config.enemy
        // One press, one enemy: a dash cuts only the enemy it was aimed at.
        if isStriking, dashEnemy == nil, !targetCut, let spot = level.target,
           bladeReaches(x: spot.x, y: spot.y, config.target.width, config.target.height) {
            cutTarget(at: spot)
        }
        if isStriking, isWallCut, !isWallCutDone, dashEnemy == nil {
            cleave(wallWay, reach: config.wallCut.reach, height: config.wallCut.height)
        }
        attackGap = max(0, attackGap - dt)
        for index in enemies.indices {
            updateEntrance(index, dt)
            let enemy = enemies[index]
            // Only a complete entrance makes an enemy dangerous.
            guard enemy.phase == .standing else { continue }
            let size = self.size(of: enemy)
            if isStriking, enemy.struckBy != swings, enemy.move != .air, dashEnemy == nil || dashEnemy == index,
               bladeReaches(x: enemy.x, y: enemy.y, size.width, size.height) {
                if enemy.role == .oni { strikeOni(index) } else { strikeEnemy(index) }
                if dashEnemy == index { sweepArc(from: index) }
                continue
            }
            if enemy.role == .oni {
                updateOni(index, dt)
                continue
            }
            enemies[index].ready = max(0, enemy.ready - dt)
            if enemy.isLeaping {
                // A dash that is on its way finds its guard where it was.
                if !(movement == .dash && dashEnemy == index) { updateLeap(index, dt) }
                continue
            }
            updateEnemyAttack(index, dt)
            updateWalk(index, dt)
            if contactPause == 0, movement != .dash, action != .slashing,
               abs(x - enemies[index].x) < (config.body.width + touch.width) / 2, isAtHeight(of: enemy) {
                contactPause = touch.contactPause
                stumbleTime = touch.stumble
                emit(.stumbled)
            }
        }
        updateArrows(dt, isStriking: isStriking)
        updateWaves(dt)
        updateRound(dt)
        updateRift()
    }

    // MARK: Enemy attacks

    private func isAtHeight(of enemy: Enemy) -> Bool {
        y < enemy.y + config.enemy.height && y + config.body.height > enemy.y
    }

    /// rest, windup (the warning), strike, rest. Only a few enemies may leave `rest` at the same time.
    private func updateEnemyAttack(_ index: Int, _ dt: Double) {
        let rules = self.rules(of: enemies[index]), isArcher = enemies[index].role == .archer
        enemies[index].moveTime += dt
        let enemy = enemies[index]
        switch enemy.move {
        case .rest:
            if x != enemy.x { enemies[index].facing = x > enemy.x ? 1 : -1 }
            let attackers = enemies.filter { $0.phase == .standing && $0.move != .rest }.count
            guard enemy.moveTime >= enemy.pause, attackers < rules.attackers, attackGap == 0,
                  isAtHeight(of: enemy) else { return }
            let isNear = abs(x - enemy.x) <= rules.range && (!isArcher || canShoot(enemy))
            guard isNear || canRush(index) else { return }
            enemies[index].isRushing = !isNear
            setMove(index, .windup)
            // Where several may attack, their warnings still begin one after the other.
            if rules.attackers > 1 { attackGap = config.rift.warnGap }
            emit(.enemyWarned, x: enemy.x, y: enemy.y)
        case .windup:
            let windup = enemy.isRushing ? config.hunt.rush.windup * rules.windup / config.enemy.windup : rules.windup
            guard enemy.moveTime >= windup else { return }
            if enemy.isRushing {
                setMove(index, .rush)
                emit(.enemyRushed, x: enemy.x, y: enemy.y)
                return
            }
            setMove(index, .strike)
            emit(.enemyStruck, x: enemy.x, y: enemy.y)
            if isArcher { arrows.append(Arrow(way: enemy.facing, y: enemy.y + config.arrow.height, x: enemy.x + enemy.facing * 24)) }
        case .strike:
            let ahead = (x - enemy.x) * enemy.facing
            if !isArcher, contactPause == 0, movement != .dash, isAtHeight(of: enemy),
               ahead > -config.body.width / 2, ahead < rules.strikeReach {
                hurt(enemy.facing)
            }
            guard enemy.moveTime >= rules.strike else { return }
            enemies[index].pause = rules.rest
            attackGap = rules.attackGap
            setMove(index, .rest)
        case .rush:
            // A dash that is on its way finds its guard where it was.
            if movement == .dash, dashEnemy == index { enemies[index].moveTime -= dt } else { updateRush(index, dt) }
        case .crouch, .air, .open, .roar:
            break
        }
    }

    /// Only an archer in sight shoots, with a free line and no other arrow in the air.
    private func canShoot(_ enemy: Enemy) -> Bool {
        let half = config.enemy.width / 2, height = enemy.y + config.arrow.height
        return arrows.count < config.arrow.most && enemy.x - half >= visible.left && enemy.x + half <= visible.right
            && !isBlocked(from: (enemy.x, height), to: (x, height))
    }

    /// Arrows fly level. Paper stops them, a slash cuts them and a dash goes through them.
    private func updateArrows(_ dt: Double, isStriking: Bool) {
        let rules = config.arrow, body = config.body
        for index in arrows.indices.reversed() {
            arrows[index].x += arrows[index].way * rules.speed * dt
            arrows[index].time += dt
            let arrow = arrows[index]
            let isInPaper = level.solids.contains { arrow.x > $0.left && arrow.x < $0.right && arrow.y > $0.bottom && arrow.y < $0.top }
            if arrow.time >= rules.life || isInPaper {
                arrows.remove(at: index)
            } else if isStriking, bladeReaches(x: arrow.x, y: arrow.y, rules.length, 0) {
                addPoints(rules.score)
                emit(.arrowCut, x: arrow.x, y: arrow.y)
                arrows.remove(at: index)
            } else if contactPause == 0, movement != .dash, abs(arrow.x - x) < (rules.length + body.width) / 2,
                      arrow.y > y, arrow.y < y + body.height {
                hurt(arrow.way)
                arrows.remove(at: index)
            }
        }
    }

    /// A strike or an arrow has hit the ninja.
    private func hurt(_ way: Double) {
        contactPause = config.enemy.contactPause
        stumbleTime = config.enemy.stumble
        combo = 0
        comboTime = 0
        if movement != .groundSlam { vx = way * config.enemy.push }
        emit(.wasHit)
        hurts += 1
        if level.hasHearts { hearts -= 1 }
    }

    private func setMove(_ index: Int, _ move: EnemyMove) {
        enemies[index].move = move
        enemies[index].moveTime = 0
    }

    /// Only in the combat test: a new round once every enemy is cut.
    private func updateRound(_ dt: Double) {
        guard let pause = level.returnAfter, enemies.allSatisfy({ $0.phase == .cut }) else { return }
        returnTime += dt
        guard returnTime >= pause else { return }
        returnTime = 0
        rounds += 1
        targetCut = false
        enemies = enemies.map {
            var enemy = makeEnemy(x: $0.home, y: $0.y, $0.role, .hidden)
            enemy.isCounted = $0.isCounted
            return enemy
        }
        emit(.roundStarted)
    }

    private func countHit() {
        // A cut never costs speed or control.
        hitTime = attackTime
        stumbleTime = 0
        contactPause = max(contactPause, config.dash.grace)
        combo += 1
        comboTime = isWallCutting ? config.wallCut.combo : config.combo.timeout
    }

    private func bladeReaches(x spotX: Double, y spotY: Double, _ width: Double, _ height: Double) -> Bool {
        let half = width / 2
        let back = x - facing * config.body.width / 2
        let tip = x + facing * config.attack.slashes[slash].reach
        return max(back, tip) > spotX - half && min(back, tip) < spotX + half
            && y - config.attack.below < spotY + height
            && y + config.body.height + config.attack.above > spotY
    }

    private func slamTargets() {
        func isInReach(_ spotX: Double, _ spotY: Double) -> Bool {
            abs(spotX - x) <= config.slam.reach && abs(spotY - y) < 1
        }
        if !targetCut, let spot = level.target, isInReach(spot.x, spot.y) { cutTarget(at: spot) }
        for index in enemies.indices where enemies[index].phase == .standing && enemies[index].move != .air {
            guard isInReach(enemies[index].x, enemies[index].y) else { continue }
            if enemies[index].role == .oni { strikeOni(index) } else { slamEnemy(index) }
        }
    }

    private func cutTarget(at spot: LevelLayout.Spot) {
        targetCut = true
        isTargetCounted = true
        countHit()
        addPoints(config.score.target)
        emit(.targetCut, x: spot.x, y: spot.y, combo: combo)
    }

    private func size(of enemy: Enemy) -> (width: Double, height: Double) {
        enemy.role == .oni ? (config.oni.width, config.oni.height) : (config.enemy.width, config.enemy.height)
    }

    // MARK: The Oni

    /// rest (it walks closer), windup (the warning), strike or air, then open: the only time a hit counts.
    private func updateOni(_ index: Int, _ dt: Double) {
        let rules = config.oni, part = config.part(of: enemies[index])
        enemies[index].moveTime += dt
        let oni = enemies[index], time = oni.moveTime
        let way: Double = x == oni.x ? oni.facing : x > oni.x ? 1 : -1
        switch oni.move {
        case .rest:
            enemies[index].facing = way
            let far = abs(x - oni.x), order = rules.order[part]
            let next = order[oni.turn % order.count]
            if far > rules.sweep.range * 0.8 { enemies[index].x = inArena(oni.x + way * rules.walk * dt, index) }
            let isTooFar = next == .sweep && far > rules.sweep.range
            guard time >= oni.pause, !isTooFar || time >= oni.pause + rules.approach else { return }
            enemies[index].attack = isTooFar ? .leap : next
            enemies[index].turn += 1
            enemies[index].leapFrom = enemies[index].x
            // The landing place is fixed with the warning, so there is time to leave it.
            enemies[index].leapTo = inArena(x, index)
            setMove(index, .windup)
            emit(.enemyWarned, x: enemies[index].x, y: oni.y)
        case .windup:
            guard time >= rules.windup(oni.attack) else { return }
            setMove(index, oni.attack == .leap ? .air : .strike)
            emit(.enemyStruck, x: oni.x, y: oni.y)
            guard oni.attack == .wave else { return }
            for side in (part == 2 ? [oni.facing, -oni.facing] : [oni.facing]) {
                waves.append(Wave(way: side, y: oni.y, x: oni.x + side * rules.width / 2))
            }
        case .air:
            let share = min(1, time / rules.leap.air)
            enemies[index].x = oni.leapFrom + (oni.leapTo - oni.leapFrom) * share
            guard share >= 1 else { return }
            setMove(index, .strike)
            emit(.oniLanded, x: enemies[index].x, y: oni.y)
            if abs(x - enemies[index].x) < rules.leap.reach, y < oni.y + rules.leap.height { tryHurt(way) }
        case .strike:
            let ahead = (x - oni.x) * oni.facing
            if oni.attack == .sweep, ahead > -config.body.width / 2, ahead < rules.sweep.reach, y < oni.y + rules.sweep.height {
                tryHurt(oni.facing)
            }
            guard time >= rules.strike(oni.attack) else { return }
            enemies[index].taken = 0
            setMove(index, .open)
            emit(.oniOpened, x: oni.x, y: oni.y)
        case .open:
            if time >= rules.open[part] { closeOni(index, part) }
        case .roar:
            if time >= rules.roar { closeOni(index, part) }
        case .crouch, .rush:
            break
        }
    }

    private func closeOni(_ index: Int, _ part: Int) {
        enemies[index].pause = config.oni.pause[part]
        setMove(index, .rest)
    }

    /// A new try begins with the part of the fight that was lost.
    private func resetOni() {
        guard let index = enemies.firstIndex(where: { $0.role == .oni }), enemies[index].phase == .standing else { return }
        enemies[index].hits = config.roles.oni.hits - config.part(of: enemies[index]) * config.oni.part
        enemies[index].x = level.enemies[index].x
        enemies[index].turn = 0
        enemies[index].pause = config.oni.roar
        points = pointsBefore
        setMove(index, .rest)
    }

    /// Keeps the Oni between the walls around its place.
    private func inArena(_ goal: Double, _ index: Int) -> Double {
        let home = level.enemies[index], half = config.oni.width / 2 + 8
        let walls = level.solids.filter { $0.top > home.y && $0.bottom < home.y + config.oni.height }
        let left = walls.map(\.right).filter { $0 <= home.x }.max() ?? -.infinity
        let right = walls.map(\.left).filter { $0 >= home.x }.min() ?? .infinity
        return max(left + half, min(right - half, goal))
    }

    private func tryHurt(_ way: Double) {
        if contactPause == 0, movement != .dash { hurt(way) }
    }

    /// Waves run along the floor. A jump or a dash gets past them.
    private func updateWaves(_ dt: Double) {
        let rules = config.oni.wave
        for index in waves.indices { waves[index].x += waves[index].way * rules.speed * dt }
        waves.removeAll { wave in
            level.solids.contains { wave.x > $0.left && wave.x < $0.right && wave.y + 1 > $0.bottom && wave.y + 1 < $0.top }
        }
        for wave in waves where abs(wave.x - x) < (rules.width + config.body.width) / 2 && y < wave.y + rules.height {
            tryHurt(wave.way)
        }
    }

    /// Outside its opening the Oni blocks. That costs nothing: the dash still goes through and the next slash can follow.
    private func strikeOni(_ index: Int, isUltimate: Bool = false) {
        enemies[index].struckBy = swings
        let oni = enemies[index]
        guard oni.move == .open else {
            hitTime = attackTime
            contactPause = max(contactPause, config.dash.grace)
            emit(.clanged, x: oni.x, y: oni.y)
            return
        }
        guard oni.hits > 1 else {
            waves = []
            cutEnemy(index, isUltimate: isUltimate)
            return
        }
        let part = config.part(of: oni)
        enemies[index].hits -= 1
        enemies[index].taken += 1
        countHit()
        addPoints(config.oni.score)
        emit(.oniHit, x: oni.x, y: oni.y, combo: combo)
        // The Oni's hits fill the meter too, because nobody else is there.
        if !isUltimate { addCharge() }
        if config.part(of: enemies[index]) != part {
            hearts = min(config.hearts.most, hearts + 1)
            enemies[index].turn = 0
            pointsBefore = points
            setMove(index, .roar)
            emit(.oniRoared, x: oni.x, y: oni.y)
        } else if enemies[index].taken >= config.oni.most {
            closeOni(index, part)
        }
    }

    /// One slash hits an enemy once. The first hit on a shield only tears it, and its guard needs a moment.
    private func strikeEnemy(_ index: Int) {
        guard enemies[index].hits > 1 else {
            cutEnemy(index)
            return
        }
        guard config.plates(of: enemies[index]) == 0 else {
            breakPlates(index, 1)
            return
        }
        enemies[index].struckBy = swings
        enemies[index].hits -= 1
        countHit()
        addPoints(config.shield.score)
        setMove(index, .rest)
        enemies[index].pause = config.shield.stagger
        emit(.shieldTorn, x: enemies[index].x, y: enemies[index].y, combo: combo)
    }

    /// Two plates take the force out of a slam: they burst, but the guard still stands. Everyone else is cut.
    private func slamEnemy(_ index: Int) {
        if config.plates(of: enemies[index]) >= 2 { breakPlates(index, 2) } else { cutEnemy(index) }
    }

    private func breakPlates(_ index: Int, _ count: Int) {
        enemies[index].struckBy = swings
        enemies[index].hits -= count
        countHit()
        addPoints(config.armor.score * count)
        setMove(index, .rest)
        enemies[index].isRushing = false
        enemies[index].pause = config.armor.stagger
        let enemy = enemies[index]
        emit(config.plates(of: enemy) > 0 ? .armorHit : .armorBroken, x: enemy.x, y: enemy.y, combo: combo)
    }

    /// Guards cut by the ultimate do not fill the meter again.
    private func cutEnemy(_ index: Int, isUltimate: Bool = false) {
        countHit()
        addPoints(config.roles[enemies[index].role].score)
        enemies[index].struckBy = swings
        enemies[index].isCounted = true
        enemies[index].walk = 0
        kills += 1
        enter(index, .cut, .enemyCut, combo: combo)
        if !isUltimate { addCharge() }
    }

    // MARK: Tests

    #if DEBUG
    func put(at spot: LevelLayout.Spot) {
        (x, y, vx, vy) = (spot.x, spot.y, 0, 0)
        (movement, hearts) = (.run, config.hearts.most)
    }

    func dress(_ index: Int, hits: Int) { enemies[index].hits = hits }

    func clearGuards(of section: Int) {
        for index in enemies.indices where enemies[index].section == section { enemies[index].phase = .cut }
    }
    #endif

    // MARK: Helpers

    private func emit(_ kind: PlayerEvent.Kind, side: Double = 0) {
        events.append(PlayerEvent(kind: kind, x: x, y: y, side: side))
    }

    private func emit(_ kind: PlayerEvent.Kind, x: Double, y: Double, combo: Int = 0) {
        events.append(PlayerEvent(kind: kind, x: x, y: y, combo: combo))
    }

    private static func approach(_ value: Double, _ goal: Double, _ step: Double) -> Double {
        value < goal ? min(value + step, goal) : max(value - step, goal)
    }
}
