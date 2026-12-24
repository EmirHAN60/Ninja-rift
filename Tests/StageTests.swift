import XCTest
@testable import NinjaRift

/// The guard roles, hearts, score, stages and saved progress.
final class StageTests: XCTestCase {
    private typealias Spot = LevelLayout.Spot

    /// A long floor with guards that are ready at once. It counts as a stage, so hearts and score matter.
    private func fight(_ enemies: [LevelLayout.EnemySpot], lanterns: [Spot] = [], change: (inout GameConfig) -> Void = { _ in }) -> PlayerController {
        var config = GameConfig.standard
        change(&config)
        let level = LevelLayout(
            start: Spot(x: 0, y: 0), solids: [LevelLayout.Solid(left: -2000, bottom: -400, right: 2000, top: 0)], ink: [],
            lanterns: lanterns, target: nil, enemies: enemies, finish: Spot(x: 1900, y: 0), isReady: true,
            stage: LevelLayout.Stage(number: 1, par: 60, stars: [400, 100_000])
        )
        return PlayerController(config: config, level: level)
    }

    @discardableResult
    private func run(_ player: PlayerController, _ ticks: Int, _ input: (Int) -> PlayerInput = { _ in PlayerInput() }) -> [PlayerEvent.Kind] {
        (0..<ticks).flatMap { tick -> [PlayerEvent.Kind] in
            player.step(input(tick))
            return player.events.map(\.kind)
        }
    }

    // MARK: Roles

    func testAShieldTakesTwoSlashes() {
        let player = fight([LevelLayout.EnemySpot(x: 150, y: 0, role: .shield)])
        let first = run(player, 60) { PlayerInput(attack: $0 == 0) }
        XCTAssertEqual(first.filter { $0 == .shieldTorn }.count, 1, "One slash hits once")
        XCTAssertEqual(player.enemies[0].phase, .standing)
        XCTAssertGreaterThan(player.x, 150, "The dash still goes through")
        run(player, 60) { PlayerInput(steer: $0 < 3 ? -1 : 0, attack: $0 == 0) }
        XCTAssertEqual(player.enemies[0].phase, .cut)
    }

    func testASlamCutsThroughAShield() {
        let player = fight([LevelLayout.EnemySpot(x: 60, y: 0, role: .shield)])
        run(player, 200) { PlayerInput(jump: $0 == 0, slam: $0 == 40) }
        XCTAssertEqual(player.enemies[0].phase, .cut)
    }

    func testASpearReachesFartherAndWarnsLonger() {
        let config = GameConfig.standard
        XCTAssertGreaterThan(config.rules(for: .spear).strikeReach, config.enemy.strikeReach)
        XCTAssertGreaterThan(config.rules(for: .spear).windup, config.enemy.windup)
        XCTAssertFalse(run(fight([LevelLayout.EnemySpot(x: 110, y: 0)]), 200).contains(.wasHit))
        XCTAssertTrue(run(fight([LevelLayout.EnemySpot(x: 110, y: 0, role: .spear)]), 200).contains(.wasHit))
    }

    func testAnArrowCanBeCutOrJumped() {
        let archer = [LevelLayout.EnemySpot(x: 300, y: 0, role: .archer)]
        XCTAssertTrue(run(fight(archer), 300).contains(.wasHit))
        let cutting = fight(archer)
        let kinds = run(cutting, 240) { _ in
            PlayerInput(attack: cutting.arrows.contains { $0.x - cutting.x < 60 } && cutting.action == .none)
        }
        XCTAssertTrue(kinds.contains(.arrowCut))
        XCTAssertFalse(kinds.contains(.wasHit))
        let jumping = fight(archer)
        XCTAssertFalse(run(jumping, 200) { _ in PlayerInput(jump: jumping.arrows.contains { $0.x - jumping.x < 110 }) }.contains(.wasHit))
    }

    func testAnArcherOffTheScreenDoesNotShoot() {
        let player = fight([LevelLayout.EnemySpot(x: 300, y: 0, role: .archer)])
        player.visible = VisibleArea(left: -200, right: 300, bottom: -100, top: 320)
        XCTAssertFalse(run(player, 300).contains(.enemyWarned))
    }

    func testMixedGuardsNeverAttackTogether() {
        let player = fight([
            LevelLayout.EnemySpot(x: 60, y: 0), LevelLayout.EnemySpot(x: -100, y: 0, role: .spear),
            LevelLayout.EnemySpot(x: 260, y: 0, role: .archer), LevelLayout.EnemySpot(x: -50, y: 0, role: .shield)
        ])
        for _ in 0..<2400 {
            player.step(PlayerInput())
            XCTAssertLessThanOrEqual(player.enemies.filter { $0.move != .rest }.count, 1)
        }
    }

    // MARK: Hearts and score

    func testThreeHitsLeadBackAndALanternHeals() {
        let player = fight([LevelLayout.EnemySpot(x: 50, y: 0)])
        var fewest = 3
        while player.falls == 0, player.time < 30 {
            fewest = min(fewest, player.hearts)
            player.step(PlayerInput())
        }
        XCTAssertEqual(fewest, 1)
        XCTAssertEqual(player.falls, 1)
        XCTAssertEqual(player.hurts, 3)
        XCTAssertEqual(player.hearts, 3)

        let healed = fight([LevelLayout.EnemySpot(x: 50, y: 0)], lanterns: [Spot(x: 200, y: 0)])
        while healed.hurts == 0, healed.time < 30 { healed.step(PlayerInput()) }
        XCTAssertEqual(healed.hearts, 2)
        while healed.lantern < 0, healed.time < 30 { healed.step(PlayerInput(steer: 1, jump: healed.isGrounded)) }
        XCTAssertEqual(healed.hearts, 3)
    }

    func testPracticeHasNoHeartsToLose() {
        let player = PlayerController(level: .combatTest)
        run(player, 4000) { _ in PlayerInput(steer: player.x < 432 ? 1 : 0) }
        XCTAssertGreaterThan(player.hurts, 3)
        XCTAssertEqual(player.falls, 0)
    }

    func testACombinationIsWorthMore() {
        let player = fight([100, 240, 380].map { LevelLayout.EnemySpot(x: $0, y: 0) })
        run(player, 200) { PlayerInput(attack: $0 % 8 == 0) }
        XCTAssertEqual(player.combo, 3)
        XCTAssertEqual(player.points, 100 + 125 + 150)
    }

    func testTheGateAddsTheBonuses() {
        let player = fight([])
        run(player, 1200) { _ in PlayerInput(steer: 1) }
        XCTAssertTrue(player.canRestart)
        let time = player.time - player.clearedTime
        XCTAssertEqual(player.timeBonus, Int(((60 - time) * 20).rounded()))
        XCTAssertEqual(player.score, player.timeBonus + 500)
        XCTAssertEqual(player.stars, 2)
    }

    // MARK: Stages

    func testEveryStageIsBuiltForTheDash() {
        for (index, level) in LevelLayout.stages.enumerated() {
            XCTAssertEqual(level.stage?.number, index + 1)
            XCTAssertNotNil(level.finish)
            for spot in level.enemies.map({ Spot(x: $0.x, y: $0.y) }) + level.lanterns {
                XCTAssertTrue(level.solids.contains { $0.top == spot.y && spot.x > $0.left && spot.x < $0.right }, "Stage \(index + 1), \(spot.x)")
            }
            for pool in level.ink where index > 0 { XCTAssertLessThanOrEqual(pool.right - pool.left, 120) }
        }
    }

    // MARK: Progress

    func testProgressKeepsTheBestAndOpensTheNextStage() {
        var progress = Progress()
        XCTAssertTrue(progress.isOpen(1))
        XCTAssertFalse(progress.isOpen(2))
        XCTAssertTrue(progress.record(stage: 1, StageBest(score: 2000, time: 50, stars: 1)))
        XCTAssertFalse(progress.record(stage: 1, StageBest(score: 1500, time: 40, stars: 2)))
        XCTAssertEqual(progress.best[1], StageBest(score: 2000, time: 40, stars: 2))
        XCTAssertTrue(progress.isOpen(2))
        XCTAssertFalse(progress.isOpen(3))
        XCTAssertFalse(progress.isOpen(5))
        _ = progress.record(stage: 5, StageBest(score: 1, time: 1, stars: 1))
        XCTAssertTrue(progress.isOpen(5), "Won in practice")
        XCTAssertFalse(progress.isOpen(4))
    }

    func testProgressIsSavedAndBrokenDataIsANewGame() throws {
        let name = "progress-test"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ProgressStore(defaults: defaults)
        XCTAssertEqual(store.load(), Progress())
        var progress = Progress()
        _ = progress.record(stage: 1, StageBest(score: 2000, time: 50, stars: 1))
        store.save(progress)
        XCTAssertEqual(store.load(), progress)
        defaults.set(Data("broken".utf8), forKey: "progress")
        XCTAssertEqual(store.load(), Progress())
    }

    @MainActor
    func testMenusFollowTheRun() throws {
        let name = "menu-test"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let model = GameModel(store: ProgressStore(defaults: defaults))
        let view = GameSKView(model: model)
        view.frame = CGRect(x: 0, y: 0, width: 800, height: 390)
        view.layoutIfNeeded()
        XCTAssertEqual(model.screen, .menu)
        model.pressMain()
        XCTAssertNil(model.screen)
        XCTAssertEqual(model.level.stage?.number, 1)
        model.pause()
        XCTAssertEqual(model.screen, .pause)
        XCTAssertEqual(view.levelScene?.isHeld, true)
        model.resume()
        XCTAssertEqual(view.levelScene?.isHeld, false)
        let player = PlayerController(level: .firstStage)
        model.finish(player)
        XCTAssertEqual(model.screen, .result)
        XCTAssertEqual(model.currentStage.stage?.number, 2)
        model.pressMain()
        XCTAssertEqual(model.level.stage?.number, 2)
    }
}
