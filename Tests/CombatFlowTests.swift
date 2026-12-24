import XCTest
@testable import NinjaRift

/// The slash chain, the attack dash, the combo and the enemies' attacks, each in a tiny level of its own.
final class CombatFlowTests: XCTestCase {
    private typealias Solid = LevelLayout.Solid
    private typealias Spot = LevelLayout.Spot

    /// A long floor. The enemies are ready after a few steps, wherever they are.
    private func fight(
        from start: Spot = Spot(x: 0, y: 0), enemies: [Spot] = [], solids: [Solid] = [], roles: [EnemyRole] = [],
        stage: LevelLayout.Stage? = nil, change: (inout GameConfig) -> Void = { _ in }
    ) -> PlayerController {
        var config = GameConfig.standard
        config.entrance.blade = 0
        config.entrance.slit = 0
        config.entrance.curl = 0
        config.entrance.step = 0
        config.entrance.clearance = -1e6
        config.entrance.reaction = 1e6
        config.entrance.above = 1e6
        change(&config)
        let level = LevelLayout(
            start: start, solids: [Solid(left: -2000, bottom: -400, right: 2000, top: 0)] + solids, ink: [], lanterns: [],
            target: Spot(x: -1900, y: 0), enemies: enemies.enumerated().map {
                LevelLayout.EnemySpot(x: $1.x, y: $1.y, role: $0 < roles.count ? roles[$0] : .sword)
            },
            finish: Spot(x: 1900, y: 0), below: 1e6, stage: stage
        )
        let player = PlayerController(config: config, level: level)
        for _ in 0..<6 { player.step(PlayerInput()) }
        XCTAssertTrue(player.enemies.allSatisfy { $0.phase == .standing })
        return player
    }

    @discardableResult
    private func run(_ player: PlayerController, _ ticks: Int, _ input: (Int) -> PlayerInput = { _ in PlayerInput() }) -> [PlayerEvent.Kind] {
        (0..<ticks).flatMap { tick -> [PlayerEvent.Kind] in
            player.step(input(tick))
            return player.events.map(\.kind)
        }
    }

    private func attackOnce(_ tick: Int) -> PlayerInput { PlayerInput(attack: tick == 0) }

    // MARK: Chain

    func testPressesRunThroughAllFourSlashes() {
        let player = fight()
        var slashes: [Int] = []
        for tick in 0..<110 {
            player.step(PlayerInput(attack: tick % 12 == 0))
            if player.events.contains(where: { $0.kind == .attacked }) { slashes.append(player.slash) }
        }
        XCTAssertEqual(Array(slashes.prefix(5)), [0, 1, 2, 3, 0])
    }

    func testRecoveryIsInterruptedAtOnce() {
        let player = fight()
        run(player, 22, attackOnce)
        XCTAssertEqual(player.action, .recovering)
        player.step(PlayerInput(attack: true))
        XCTAssertEqual(player.action, .slashing)
        XCTAssertEqual(player.slash, 1)
    }

    func testMovingAndJumpingGoOnDuringASlash() {
        let player = fight()
        run(player, 30) { PlayerInput(steer: 1, attack: $0 == 28) }
        XCTAssertEqual(player.action, .slashing)
        XCTAssertGreaterThan(player.vx, 200)
        player.step(PlayerInput(steer: 1, jump: true))
        XCTAssertEqual(player.movement, .jump)
        XCTAssertEqual(player.action, .slashing)
    }

    // MARK: Dash

    func testDashCutsTheEnemyAhead() {
        let player = fight(enemies: [Spot(x: 200, y: 0)])
        let kinds = run(player, 60, attackOnce)
        XCTAssertTrue(kinds.contains(.dashed))
        XCTAssertEqual(player.enemies[0].phase, .cut)
        XCTAssertEqual(player.combo, 1)
    }

    func testDashFollowsThePressedDirection() {
        let player = fight(enemies: [Spot(x: -200, y: 0)])
        XCTAssertFalse(run(player, 60, attackOnce).contains(.dashed))
        XCTAssertTrue(run(player, 60) { PlayerInput(steer: $0 < 3 ? -1 : 0, attack: $0 == 0) }.contains(.dashed))
        XCTAssertEqual(player.enemies[0].phase, .cut)
    }

    func testNoDashWithoutAValidEnemy() {
        XCTAssertFalse(run(fight(enemies: [Spot(x: 260, y: 0)]), 60, attackOnce).contains(.dashed), "Out of range")
        let wall = Solid(left: 90, bottom: 0, right: 110, top: 300)
        XCTAssertFalse(run(fight(enemies: [Spot(x: 200, y: 0)], solids: [wall]), 60, attackOnce).contains(.dashed), "Behind a wall")
        let player = fight(enemies: [Spot(x: 200, y: 0)])
        player.visible = VisibleArea(left: -300, right: 190, bottom: -100, top: 320)
        let kinds = run(player, 60, attackOnce)
        XCTAssertFalse(kinds.contains(.dashed), "Off the screen")
        XCTAssertTrue(kinds.contains(.attacked), "It is still a normal slash")
    }

    func testOnePressCutsOneEnemy() {
        let player = fight(enemies: [Spot(x: 120, y: 0), Spot(x: 210, y: 0)])
        run(player, 60, attackOnce)
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .standing])
    }

    func testDashesChainFromEnemyToEnemy() {
        let player = fight(enemies: [150, 330, 510, 690].map { Spot(x: $0, y: 0) })
        run(player, 200) { PlayerInput(attack: $0 % 8 == 0) }
        XCTAssertTrue(player.enemies.allSatisfy { $0.phase == .cut })
        XCTAssertEqual(player.combo, 4)
    }

    // MARK: Continuity

    func testAHitKeepsTheSpeed() {
        let player = fight(enemies: [Spot(x: 300, y: 0)])
        run(player, 50) { _ in PlayerInput(steer: 1) }
        var slowest = Double.infinity
        for tick in 0..<60 {
            player.step(PlayerInput(steer: 1, attack: tick == 0))
            slowest = min(slowest, player.vx)
        }
        XCTAssertEqual(player.enemies[0].phase, .cut)
        XCTAssertGreaterThan(player.x, 340, "It went through")
        XCTAssertGreaterThanOrEqual(slowest, player.config.run.speed)
    }

    func testJumpPressedOnTheWayStartsRightAfterTheCut() {
        let player = fight(enemies: [Spot(x: 200, y: 0)])
        var cutAt: Int?
        for tick in 0..<60 {
            player.step(PlayerInput(steer: 1, jump: tick == 6, attack: tick == 0))
            if player.events.contains(where: { $0.kind == .enemyCut }) { cutAt = tick }
            guard player.events.contains(where: { $0.kind == .jumped }) else { continue }
            XCTAssertLessThanOrEqual(tick - (cutAt ?? -100), 2)
            return
        }
        XCTFail("The jump was lost")
    }

    func testTurningEndsThePass() {
        let player = fight(enemies: [Spot(x: 200, y: 0)])
        for tick in 0..<60 {
            player.step(PlayerInput(steer: player.enemies[0].phase == .cut ? -1 : 1, attack: tick == 0))
        }
        XCTAssertEqual(player.enemies[0].phase, .cut)
        XCTAssertLessThan(player.x, 154)
    }

    func testAWaitingPressKeepsItsDirection() {
        let player = fight(from: Spot(x: 70, y: 0), enemies: [Spot(x: 200, y: 0), Spot(x: 40, y: 0)])
        run(player, 60) { PlayerInput(steer: $0 == 4 ? -1 : 0, attack: $0 == 0 || $0 == 4) }
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .cut])
    }

    func testHoldingForwardNeverCutsTheNextEnemy() {
        let player = fight(enemies: [200, 310, 420].map { Spot(x: $0, y: 0) })
        run(player, 120) { PlayerInput(steer: 1, attack: $0 == 0) }
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .standing, .standing])
    }

    func testThePassEndsBeforeAWall() {
        let wall = Solid(left: 240, bottom: 0, right: 260, top: 300)
        let player = fight(enemies: [Spot(x: 200, y: 0)], solids: [wall])
        let kinds = run(player, 60, attackOnce)
        XCTAssertTrue(kinds.contains(.enemyCut))
        XCTAssertFalse(kinds.contains(.dashStopped))
    }

    /// The gate used to say "0 of 5" when the guards had come back before the ninja reached it.
    func testANewRoundKeepsTheCount() {
        let level = LevelLayout(
            start: Spot(x: 0, y: 0), solids: [Solid(left: -2000, bottom: -400, right: 2000, top: 0)], ink: [], lanterns: [],
            target: Spot(x: -1900, y: 0), enemies: [LevelLayout.EnemySpot(x: 400, y: 0)], finish: Spot(x: 1900, y: 0), returnAfter: 0.1
        )
        let player = PlayerController(level: level)
        XCTAssertEqual(player.skipped, 2)
        for _ in 0..<1200 where player.rounds == 0 { player.step(PlayerInput(steer: player.x < 230 ? 1 : 0, attack: player.enemies[0].phase == .standing)) }
        XCTAssertEqual(player.rounds, 1)
        XCTAssertEqual(player.cuts, 1)
        XCTAssertEqual(player.skipped, 1)
    }

    /// An early press in a jump used to send the dash into the edge of the shelf.
    func testDashRisesOverTheEdgeOfTheEnemysFloor() {
        let player = fight(
            from: Spot(x: 0, y: 40), enemies: [Spot(x: 200, y: 70)], solids: [Solid(left: 80, bottom: 44, right: 300, top: 70)]
        )
        let kinds = run(player, 60, attackOnce)
        XCTAssertFalse(kinds.contains(.dashStopped))
        XCTAssertEqual(player.enemies[0].phase, .cut)
        XCTAssertEqual(player.y, 70)
    }

    // MARK: Collisions

    private func dashIntoLedge() -> PlayerController {
        fight(
            from: Spot(x: 0, y: 40), enemies: [Spot(x: 200, y: 70)],
            solids: [Solid(left: 80, bottom: -10, right: 150, top: 72), Solid(left: 150, bottom: -10, right: 300, top: 70)]
        )
    }

    func testWallStopsTheDashAndGivesControlBack() {
        let player = dashIntoLedge()
        let kinds = run(player, 20, attackOnce)
        XCTAssertTrue(kinds.contains(.dashStopped))
        XCTAssertLessThanOrEqual(player.x, 80 - player.config.body.width / 2)
        XCTAssertNotEqual(player.movement, .dash)
        run(player, 60) { _ in PlayerInput(steer: -1) }
        XCTAssertLessThan(player.x, 40)
    }

    func testJumpPressedDuringTheDashBecomesAWallJump() {
        let player = dashIntoLedge()
        for tick in 0..<60 {
            player.step(PlayerInput(jump: tick == 2, attack: tick == 0))
            guard player.events.contains(where: { $0.kind == .dashStopped }) else { continue }
            XCTAssertTrue(player.events.contains { $0.kind == .wallJumped }, "In the same step")
            return
        }
        XCTFail("The dash never reached the wall")
    }

    // MARK: Chain test

    func testChainTestIsReadyAtOnceAndAfterEveryRestart() {
        let player = PlayerController(level: .chainTest)
        XCTAssertEqual(player.enemies.map(\.phase), Array(repeating: .standing, count: 4))
        run(player, 40, attackOnce)
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .standing, .standing, .standing], "The first is in reach from the start")
        player.restart()
        XCTAssertEqual(player.enemies.map(\.phase), Array(repeating: .standing, count: 4))
        XCTAssertEqual(player.x, player.level.start.x)
        XCTAssertEqual(player.combo, 0)
    }

    // MARK: Slam

    func testSlamInterruptsAnAirDashAndKeepsTheChain() {
        let player = fight(from: Spot(x: 0, y: 120), enemies: [Spot(x: 200, y: 0)])
        var hasLanded = false
        for tick in 0..<60 where !hasLanded {
            player.step(PlayerInput(attack: tick == 0, slam: tick == 3))
            if tick == 3 { XCTAssertEqual(player.movement, .groundSlam) }
            hasLanded = player.events.contains { $0.kind == .slamLanded }
        }
        XCTAssertTrue(hasLanded)
        run(player, 40)
        player.step(PlayerInput(attack: true))
        XCTAssertEqual(player.slash, 1)
    }

    // MARK: Combo and enemy attacks

    func testComboRunsOut() {
        let player = fight(enemies: [Spot(x: 100, y: 0)]) { $0.combo.timeout = 1 }
        run(player, 60, attackOnce)
        XCTAssertEqual(player.combo, 1)
        run(player, 120)
        XCTAssertEqual(player.combo, 0)
    }

    func testOnlyOneEnemyAttacksAtATimeAndWarnsFirst() {
        let player = fight(enemies: [Spot(x: -60, y: 0), Spot(x: 60, y: 0)])
        var hits = 0
        var warnedAt: Int?
        for tick in 0..<1200 {
            player.step(PlayerInput())
            XCTAssertLessThanOrEqual(player.enemies.filter { $0.move != .rest }.count, player.config.enemy.attackers)
            for event in player.events {
                if event.kind == .enemyWarned { warnedAt = tick }
                if event.kind == .wasHit {
                    hits += 1
                    if let warnedAt { XCTAssertGreaterThanOrEqual(Double(tick - warnedAt) / 120, player.config.enemy.windup - 0.01) }
                }
            }
        }
        XCTAssertGreaterThan(hits, 0)
    }
}
