import XCTest
@testable import NinjaRift

final class PlayerControllerTests: XCTestCase {
    private struct Run: Decodable {
        let name: String
        /// From before guards walked: the combat that was approved by hand. It is replayed on the stages as they were then.
        let approved: Bool?
        let seed: Int?
        /// `stage1` to `stage5`, `combat`, `chain` or `rift`.
        let level: String
        /// Whether a screen around the ninja limits what enemies and dashes can see.
        let screen: Bool
        let ticks: Int
        /// Tick, steering from then on, and presses: 1 jump, 2 attack, 4 slam, 8 ultimate.
        let inputs: [[Double]]
        let events: [String]
        let x, y, vx, vy: Double
        let wallJumps, cuts, falls, combo, rounds, points, hurts: Int
        let kills, charge, wave, distance, sections: Int?
    }

    /// The same presses must lead to the same run in the browser and here.
    func testRecordedBrowserRunsMatch() throws {
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "recorded-runs", withExtension: "json"))
        let runs = try JSONDecoder().decode([Run].self, from: Data(contentsOf: file))
        XCTAssertEqual(runs.filter { $0.approved == true }.count, 59)
        XCTAssertEqual(runs.count, 77)
        var levels = ["combat": LevelLayout.combatTest, "chain": .chainTest, "rift": .rift], approved = levels
        for (level, guards) in zip(LevelLayout.stages, [9, 25, 25, 23, 1]) {
            let name = "stage\(level.stage!.number)"
            levels[name] = level
            approved[name] = level
            approved[name]?.enemies = Array(level.enemies.prefix(guards))
            approved[name]?.moves = false
        }
        for run in runs {
            let isApproved = run.approved == true
            let player = PlayerController(level: (isApproved ? approved : levels)[run.level]!)
            player.seed = run.seed ?? 1
            player.restart()
            var events: [String] = []
            var steer = 0.0
            var next = 0
            for tick in 0..<run.ticks {
                var input = PlayerInput(steer: steer)
                if next < run.inputs.count, Int(run.inputs[next][0]) == tick {
                    steer = run.inputs[next][1]
                    let presses = Int(run.inputs[next][2])
                    input = PlayerInput(
                        steer: steer, jump: presses & 1 != 0, attack: presses & 2 != 0, slam: presses & 4 != 0,
                        ultimate: presses & 8 != 0
                    )
                    next += 1
                }
                if run.screen {
                    player.visible = VisibleArea(left: player.x - 350, right: player.x + 560, bottom: player.y - 250, top: player.y + 320)
                }
                player.step(input)
                // The meter fills in the old runs too, but nothing uses it there.
                events += player.events.filter { !isApproved || $0.kind != .ultimateReady }.map { "\(tick) \($0.kind.rawValue)" }
            }
            // The first difference says more than two long lists.
            let difference = zip(events, run.events).first { $0 != $1 }
            XCTAssertNil(difference.map { "\($0.0) instead of \($0.1)" }, run.name)
            XCTAssertEqual(events.count, run.events.count, run.name)
            XCTAssertEqual(player.x, run.x, accuracy: 1e-6, run.name)
            XCTAssertEqual(player.y, run.y, accuracy: 1e-6, run.name)
            XCTAssertEqual(player.vx, run.vx, accuracy: 1e-6, run.name)
            XCTAssertEqual(player.vy, run.vy, accuracy: 1e-6, run.name)
            XCTAssertEqual(player.wallJumps, run.wallJumps, run.name)
            XCTAssertEqual(player.cuts, run.cuts, run.name)
            XCTAssertEqual(player.falls, run.falls, run.name)
            XCTAssertEqual(player.combo, run.combo, run.name)
            XCTAssertEqual(player.rounds, run.rounds, run.name)
            XCTAssertEqual(player.points, run.points, run.name)
            XCTAssertEqual(player.hurts, run.hurts, run.name)
            if let kills = run.kills { XCTAssertEqual(player.kills, kills, run.name) }
            if let charge = run.charge { XCTAssertEqual(player.charge, charge, run.name) }
            if let distance = run.distance { XCTAssertEqual(player.metres, distance, run.name) }
            if let sections = run.sections { XCTAssertEqual(player.sectionCount, sections, run.name) }
            if let wave = run.wave { XCTAssertEqual(player.wave, wave, run.name) }
        }
    }

    // MARK: Wall jumps

    func testWallJumpNeedsAPress() {
        let player = playerOnFirstWall()
        for _ in 0..<240 { player.step(PlayerInput()) }
        XCTAssertEqual(player.wallJumps, 0)
    }

    func testJumpPressedJustBeforeTheWallIsBuffered() {
        // The press comes 12 ticks (0.1 s) before the wall is reached.
        let touch = ticksToSecondWall()
        XCTAssertEqual(wallJumps(pressingAt: touch - 12), 2)
        XCTAssertEqual(wallJumps(pressingAt: touch - 24), 1, "A much earlier press is forgotten")
    }

    func testWallJumpStillWorksJustAfterLettingGo() {
        let player = playerOnFirstWall()
        while player.movement == .wallSlide { player.step(PlayerInput()) }
        XCTAssertNotEqual(player.movement, .run, "The ninja must still be in the air")
        for _ in 0..<8 { player.step(PlayerInput()) }
        player.step(PlayerInput(jump: true))
        XCTAssertEqual(player.movement, .wallBounce)
    }

    func testSteeringShapesAWallJumpButNeverTurnsIt() {
        func speed(_ steer: Double) -> Double {
            let player = playerOnFirstWall()
            player.step(PlayerInput(jump: true))
            for _ in 0..<20 { player.step(PlayerInput(steer: steer)) }
            return player.vx
        }
        XCTAssertLessThan(speed(-1), speed(0))
        XCTAssertGreaterThan(speed(1), speed(0))
        XCTAssertLessThan(speed(1), 0)
    }

    func testHoldingOneDirectionDoesNotBreakTheClimb() {
        for steer in [-1.0, 0, 1] {
            let player = playerOnFirstWall()
            var ticks = 0
            while !(player.movement == .run && player.y == 400), ticks < 120 * 10 {
                player.step(PlayerInput(steer: steer, jump: player.movement == .wallSlide))
                ticks += 1
            }
            XCTAssertEqual(player.y, 400, "Steering \(steer)")
        }
    }

    // MARK: Free movement

    func testStandsStopsAndTurnsAround() {
        let player = PlayerController()
        for _ in 0..<60 { player.step(PlayerInput()) }
        XCTAssertEqual(player.x, player.level.start.x)
        for _ in 0..<60 { player.step(PlayerInput(steer: 1)) }
        XCTAssertEqual(player.vx, player.config.run.speed)
        for _ in 0..<20 { player.step(PlayerInput()) }
        XCTAssertEqual(player.vx, 0)
        for _ in 0..<60 { player.step(PlayerInput(steer: -1)) }
        XCTAssertEqual(player.vx, -player.config.run.speed)
        XCTAssertEqual(player.facing, -1)
    }

    // MARK: Paper-tear entrance

    func testFastApproachLeavesTimeToReact() {
        let player = playerOnPlatform()
        var readyDistance = 0.0
        while player.enemies[0].phase != .standing, player.x < player.level.enemies[0].x {
            player.step(PlayerInput(steer: 1))
            readyDistance = player.level.enemies[0].x - player.x
        }
        XCTAssertEqual(player.enemies[0].phase, .standing)
        let config = player.config
        XCTAssertGreaterThanOrEqual(readyDistance, config.run.speed * config.entrance.reaction + config.entrance.clearance - 10)
    }

    func testBacktrackingNeverStartsASecondEntrance() {
        let player = playerOnPlatform()
        let home = player.level.enemies[0].x
        var kinds: [PlayerEvent.Kind] = [], entrance: [PlayerEvent.Kind] = []
        func walk(_ steer: Double, until isThere: () -> Bool) {
            var ticks = 0
            while !isThere(), ticks < 120 * 20 {
                player.step(PlayerInput(steer: steer))
                kinds += player.events.map(\.kind)
                // Only the first guard's: there is another one behind it.
                entrance += player.events.filter { $0.x == home }.map(\.kind)
                ticks += 1
            }
        }
        // The turn back comes in the middle of the entrance, which waits for the ninja to return.
        walk(1) { player.enemies[0].phase == .slit }
        walk(-1) { player.x < 1500 }
        XCTAssertEqual(player.enemies[0].phase, .curl, "Nobody steps out behind the ninja")
        XCTAssertFalse(kinds.contains(.stumbled))
        walk(1) { player.enemies[0].phase == .standing }
        walk(-1) { player.x < 1500 }
        walk(1) { player.x > player.level.enemies[0].x + 100 }
        for kind in [PlayerEvent.Kind.bladeShown, .slitOpened, .paperCurled, .enemyStepped, .enemyReady] {
            XCTAssertEqual(entrance.filter { $0 == kind }.count, 1, kind.rawValue)
        }
    }

    // MARK: Ink and lanterns

    func testFallLeadsBackToTheLastLantern() {
        let player = playerOnPlatform()
        // Runs off the first ledge without jumping. The enemies stay as they were.
        var phase = EnemyState.hidden
        for _ in 0..<(120 * 20) where player.falls == 0 {
            phase = player.enemies[0].phase
            player.step(PlayerInput(steer: 1))
        }
        XCTAssertEqual(player.falls, 1)
        XCTAssertEqual(player.x, player.level.lanterns[0].x)
        XCTAssertEqual(player.y, player.level.lanterns[0].y)
        XCTAssertEqual(player.vx, 0)
        XCTAssertEqual(player.movement, .run)
        XCTAssertEqual(player.enemies[0].phase, phase)
        XCTAssertGreaterThan(player.time, 0)
    }

    /// Nobody waits right beside the place where a run goes on.
    func testLanternsAreAwayFromEnemies() {
        let level = LevelLayout.firstStage
        for lantern in level.lanterns {
            for enemy in level.enemies { XCTAssertGreaterThan(abs(enemy.x - lantern.x), 200) }
        }
    }

    // MARK: Attack beside movement

    func testAttackDoesNotChangeTheMovement() {
        let plain = PlayerController(), striking = PlayerController()
        for tick in 0..<900 {
            let jump = tick % 50 == 0, steer = tick % 300 < 220 ? 1.0 : -1.0
            plain.step(PlayerInput(steer: steer, jump: jump))
            striking.step(PlayerInput(steer: steer, jump: jump, attack: tick % 37 == 0))
            XCTAssertEqual(plain.x, striking.x)
            XCTAssertEqual(plain.y, striking.y)
            XCTAssertEqual(plain.movement, striking.movement)
        }
    }

    func testAttackContinuesThroughAWallJump() {
        let player = playerOnFirstWall()
        player.step(PlayerInput(attack: true))
        player.step(PlayerInput(jump: true))
        XCTAssertEqual(player.movement, .wallBounce)
        XCTAssertEqual(player.action, .slashing)
    }

    // MARK: Slam, enemy and restart

    func testSlamWorksOnlyInTheAir() {
        let player = PlayerController()
        player.step(PlayerInput(slam: true))
        XCTAssertEqual(player.movement, .run)
        player.step(PlayerInput(jump: true))
        for _ in 0..<20 { player.step(PlayerInput()) }
        player.step(PlayerInput(slam: true))
        XCTAssertEqual(player.movement, .groundSlam)
        var hasLanded = false
        for _ in 0..<60 where !hasLanded {
            player.step(PlayerInput())
            hasLanded = player.events.contains { $0.kind == .slamLanded }
        }
        XCTAssertTrue(hasLanded)
        XCTAssertEqual(player.movement, .run)
    }

    func testRestartGivesAFreshRun() {
        let player = playerOnFirstWall()
        player.step(PlayerInput(jump: true))
        player.restart()
        XCTAssertEqual(player.x, LevelLayout.firstStage.start.x)
        XCTAssertEqual(player.movement, .run)
        XCTAssertEqual(player.wallJumps, 0)
        XCTAssertEqual(player.time, 0)
        XCTAssertEqual(player.vx, 0)
        XCTAssertEqual(player.enemies[0].phase, .hidden)
    }

    // MARK: Helpers

    private func playerOnPlatform() -> PlayerController {
        let player = playerOnFirstWall()
        while !(player.movement == .run && player.y == 400) {
            player.step(PlayerInput(jump: player.movement == .wallSlide))
        }
        return player
    }

    /// Runs to the twin walls, jumps, and stops at the first grip.
    private func playerOnFirstWall() -> PlayerController {
        let player = PlayerController()
        while player.movement != .wallSlide {
            player.step(PlayerInput(steer: 1, jump: player.movement == .run && player.x > 1320))
        }
        // Gains height, so there is room to slide.
        while player.vy > 0 { player.step(PlayerInput()) }
        return player
    }

    private func ticksToSecondWall() -> Int {
        let player = playerOnFirstWall()
        player.step(PlayerInput(jump: true))
        var ticks = 1
        while player.movement != .wallSlide {
            player.step(PlayerInput())
            ticks += 1
        }
        return ticks
    }

    private func wallJumps(pressingAt tick: Int) -> Int {
        let player = playerOnFirstWall()
        player.step(PlayerInput(jump: true))
        for step in 1..<(ticksToSecondWall() + 10) { player.step(PlayerInput(jump: step == tick)) }
        return player.wallJumps
    }
}
