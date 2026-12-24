import XCTest
@testable import NinjaRift

/// Walking guards, the ink arc, the ultimate, Endless mode and the numbers beside a cut guard.
final class RiftTests: XCTestCase {
    private typealias EnemySpot = LevelLayout.EnemySpot

    /// A long floor with guards that are ready at once.
    private func fight(
        _ enemies: [EnemySpot], from start: Double = 0, moves: Bool = false, change: (inout GameConfig) -> Void = { _ in }
    ) -> PlayerController {
        var config = GameConfig.standard
        change(&config)
        let level = LevelLayout(
            start: LevelLayout.Spot(x: start, y: 0), solids: [LevelLayout.Solid(left: -2000, bottom: -400, right: 2000, top: 0)],
            ink: [], lanterns: [], target: nil, enemies: enemies, finish: nil, isReady: true, moves: moves
        )
        return PlayerController(config: config, level: level)
    }

    @discardableResult
    private func run(_ player: PlayerController, _ ticks: Int, _ input: (Int) -> PlayerInput = { _ in PlayerInput() }) -> [PlayerEvent] {
        (0..<ticks).flatMap { tick -> [PlayerEvent] in
            player.step(input(tick))
            return player.events
        }
    }

    // MARK: Walking guards

    func testAGuardComesCloserAndStopsInReach() {
        let player = fight([EnemySpot(x: 300, y: 0)], moves: true)
        run(player, 240)
        XCTAssertLessThan(player.enemies[0].x, 240)
        XCTAssertGreaterThanOrEqual(player.enemies[0].x, 169, "Not farther from its place than its leash")
    }

    func testASpearGivesWay() {
        let player = fight([EnemySpot(x: 300, y: 0, role: .spear)], from: 230, moves: true) { $0.roles.spear.range = 1 }
        run(player, 60)
        XCTAssertGreaterThan(player.enemies[0].x, 300)
    }

    func testUnseenAGuardPatrolsAroundItsPlace() {
        let player = fight([EnemySpot(x: 900, y: 0)], moves: true)
        var places: [Double] = []
        for _ in 0..<1200 {
            player.step(PlayerInput())
            places.append(player.enemies[0].x)
        }
        XCTAssertLessThan(places.min()!, 870)
        XCTAssertGreaterThan(places.min()!, 850)
        XCTAssertGreaterThan(places.max()!, 930)
        XCTAssertLessThan(places.max()!, 950)
    }

    func testThePracticeLevelsStandStill() {
        XCTAssertFalse(LevelLayout.chainTest.moves || LevelLayout.combatTest.moves)
        let player = fight([EnemySpot(x: 300, y: 0)])
        run(player, 240)
        XCTAssertEqual(player.enemies[0].x, 300)
    }

    func testGuardsKeepApartAndStandStillToAttack() {
        for (level, seed) in [(LevelLayout.rift, 3), (LevelLayout.rift, 11), (LevelLayout.secondStage, 1)] {
            let player = PlayerController(level: level)
            player.seed = seed
            var random = PaperRandom(seed: UInt64(seed)), steer = 1.0, wrong: [String] = []
            for tick in 0..<9600 where !player.isOver {
                if tick % 70 == 0 { steer = [-1, 0, 1, 1][Int(random.next() * 3.99)] }
                player.visible = VisibleArea(left: player.x - 400, right: player.x + 400, bottom: player.y - 200, top: player.y + 300)
                let before = player.enemies
                player.step(PlayerInput(steer: steer, jump: random.next() < 0.02, attack: random.next() < 0.05, ultimate: random.next() < 0.02))
                let standing = player.enemies.indices.filter { player.enemies[$0].phase == .standing }
                for index in standing {
                    let enemy = player.enemies[index]
                    if before[index].move != .rest, before[index].move == enemy.move, before[index].x != enemy.x { wrong.append("\(tick) walks while it attacks") }
                    let hasFloor = level.solids.contains { $0.top == enemy.y && enemy.x - 20 >= $0.left && enemy.x + 20 <= $0.right }
                    if !hasFloor { wrong.append("\(tick) left its floor") }
                    let isCrowded = standing.contains { $0 != index && player.enemies[$0].y == enemy.y && abs(player.enemies[$0].x - enemy.x) < 70 }
                    if isCrowded { wrong.append("\(tick) stands in another guard") }
                }
            }
            XCTAssertEqual(wrong.prefix(3), [])
        }
    }

    // MARK: The ink arc

    func testTheArcBreaksAWarningButNeverCuts() {
        let player = fight([EnemySpot(x: 150, y: 0), EnemySpot(x: 290, y: 0, role: .spear)], moves: true) {
            $0.roles.sword.range = 1
            $0.roles.spear.range = 400
        }
        let kinds = run(player, 70) { PlayerInput(steer: 1, attack: $0 == 5) }.map(\.kind)
        XCTAssertEqual(kinds.filter { $0 == .staggered }.count, 1)
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .standing], "Every guard needs its own press")
    }

    // MARK: The ultimate

    /// The first cut fills the meter.
    private func charged(_ others: [Double]) -> PlayerController {
        let player = fight(([150] + others).map { EnemySpot(x: $0, y: 0) }) {
            $0.ultimate.kills = 1
            $0.roles.sword.range = 1
        }
        let kinds = run(player, 60) { PlayerInput(attack: $0 == 0) }.map(\.kind)
        XCTAssertTrue(kinds.contains(.ultimateReady))
        XCTAssertEqual(player.charge, 1)
        return player
    }

    func testTheMeterNeedsTenCuts() {
        XCTAssertEqual(GameConfig.standard.ultimate.kills, 10)
        let player = PlayerController(level: .chainTest)
        XCTAssertFalse(run(player, 60) { _ in PlayerInput(ultimate: true) }.contains { $0.kind == .ultimateStarted })
    }

    func testTheUltimateCutsEveryoneAhead() {
        let player = charged([320, 400, 500, -300])
        let events = run(player, 80) { PlayerInput(steer: 1, ultimate: $0 == 0) }
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .cut, .cut, .cut, .standing])
        XCTAssertEqual(player.charge, 0, "It does not fill itself")
        XCTAssertEqual(player.kills, 4)
        XCTAssertEqual(events.filter { $0.kind == .enemyCut }.map(\.combo), [2, 3, 4])
        XCTAssertTrue(events.contains { $0.kind == .ultimateEnded })
        XCTAssertNil(player.ultimate)
    }

    func testWithNobodyAheadItStaysReady() {
        let player = charged([-600])
        let kinds = run(player, 20) { PlayerInput(ultimate: $0 == 0) }.map(\.kind)
        XCTAssertTrue(kinds.contains(.ultimateRefused))
        XCTAssertEqual(player.charge, 1)
        XCTAssertNil(player.ultimate)
    }

    func testTheWorldStandsStillAndTheJumpGoesOn() {
        let player = charged([400])
        run(player, 13) { PlayerInput(jump: $0 == 0) }
        let y = player.y, vy = player.vy
        XCTAssertGreaterThan(y, 0)
        run(player, 20) { PlayerInput(ultimate: $0 == 0) }
        XCTAssertEqual(player.y, y)
        XCTAssertEqual(player.vy, vy)
        run(player, 160)
        XCTAssertEqual(player.y, 0)
        XCTAssertEqual(player.movement, .run)
    }

    // MARK: Endless mode

    func testTheFirstWave() {
        let player = PlayerController(level: .rift)
        run(player, 480)
        XCTAssertEqual(player.wave, 1)
        XCTAssertEqual(player.enemies.filter { $0.phase != .cut }.count, 4)
        XCTAssertEqual(player.waveGuards, 5)
        XCTAssertEqual(player.enemies.count, player.config.rift.slots, "The same few guards are used again")
    }

    func testTheRunEndsWithoutHearts() {
        let player = PlayerController(level: .rift)
        var ends = 0
        while !player.isOver, player.time < 300 {
            player.step(PlayerInput())
            ends += player.events.filter { $0.kind == .riftEnded }.count
        }
        XCTAssertEqual(ends, 1)
        XCTAssertEqual(player.hurts, 3)
        XCTAssertTrue(run(player, 60).isEmpty)
        player.restart()
        XCTAssertFalse(player.isOver)
        XCTAssertEqual(player.hearts, 3)
        XCTAssertEqual(player.wave, 0)
    }

    func testTheBestOfEndlessModeIsKept() throws {
        var progress = Progress()
        XCTAssertTrue(progress.record(RiftBest(wave: 5, kills: 40, score: 9000)))
        XCTAssertFalse(progress.record(RiftBest(wave: 7, kills: 30, score: 8000)))
        XCTAssertEqual(progress.rift, RiftBest(wave: 7, kills: 40, score: 9000))
        XCTAssertEqual(try JSONDecoder().decode(Progress.self, from: JSONEncoder().encode(progress)), progress)
        let old = Data(#"{"best":{"1":{"score":2000,"time":50,"stars":2}}}"#.utf8)
        let loaded = try JSONDecoder().decode(Progress.self, from: old)
        XCTAssertEqual(loaded.best[1]?.stars, 2, "Progress from before Endless mode still counts")
        XCTAssertNil(loaded.rift)
    }

    @MainActor
    func testEndlessModeGivesNoGemsAndKeepsTheStages() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "rift-test"))
        defaults.removePersistentDomain(forName: "rift-test")
        let model = GameModel(store: ProgressStore(defaults: defaults))
        let view = GameSKView(model: model)
        view.frame = CGRect(x: 0, y: 0, width: 800, height: 390)
        view.layoutIfNeeded()
        let gems = model.wallet.gems
        model.open(.rift)
        XCTAssertEqual(view.levelScene?.isPlaying, true)
        let player = PlayerController(level: .rift)
        run(player, 480)
        model.finish(player)
        XCTAssertEqual(model.screen, .result)
        XCTAssertEqual(model.result?.rift?.wave, 1)
        XCTAssertEqual(model.progress.rift?.wave, 1)
        XCTAssertEqual(model.wallet.gems, gems)
        XCTAssertEqual(model.currentStage.stage?.number, 1)
        model.pressMain()
        XCTAssertTrue(model.level.isEndless, "Again")
        XCTAssertNil(model.screen)
    }

    // MARK: Display

    func testNeverMoreThanFourNumbers() {
        let popups = PopupLayer()
        popups.add(1, at: .zero)
        XCTAssertEqual(popups.count, 0, "One hit is no combo")
        for count in 2...12 { popups.add(count, at: CGPoint(x: CGFloat(count), y: 0)) }
        XCTAssertEqual(popups.count, 4)
        popups.room = PopupLayer.Room(left: 50, right: 700, top: 300)
        for _ in 0..<90 {
            popups.update(1.0 / 60, camera: CGPoint(x: 400, y: -900))
            for number in popups.children where !number.isHidden {
                XCTAssertLessThanOrEqual(number.position.y, 300, "Below the display")
                XCTAssertGreaterThanOrEqual(number.position.x, 90)
            }
        }
        XCTAssertEqual(popups.count, 0)
    }

    func testTheRingHasItsOwnButtonAndKey() {
        let router = InputRouter()
        router.viewWidth = 900
        router.buttons = [InputRouter.Button(press: .ultimate, x: 784, y: 280, radius: 29, reach: 38)]
        router.touchBegan(1, x: 790, y: 270, time: 0)
        let first = router.take()
        XCTAssertTrue(first.ultimate)
        XCTAssertFalse(first.attack || first.jump)
        XCTAssertFalse(router.take().ultimate)
        router.keyDown(.ultimate)
        XCTAssertTrue(router.take().ultimate)
    }
}
