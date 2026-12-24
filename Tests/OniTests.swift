import XCTest
@testable import NinjaRift

/// The Oni: warnings, openings, its three parts and the gate behind it.
final class OniTests: XCTestCase {
    /// The Oni stands ready, and the ninja starts at `start`.
    private func fight(from start: Double, change: (inout GameConfig) -> Void = { _ in }) -> PlayerController {
        var config = GameConfig.standard
        change(&config)
        var level = LevelLayout.oniStage
        level.start = LevelLayout.Spot(x: start, y: 0)
        level.isReady = true
        return PlayerController(config: config, level: level)
    }

    @discardableResult
    private func run(_ player: PlayerController, until done: (Enemy) -> Bool, seconds: Double = 20, _ input: () -> PlayerInput = { PlayerInput() }) -> Bool {
        let end = player.time + seconds
        while player.time < end {
            if done(player.oni!) { return true }
            player.step(input())
        }
        return done(player.oni!)
    }

    func testEveryAttackIsWarnedAndLeavesAnOpening() {
        let player = fight(from: 500) { $0.hearts.most = 1000 }
        let rules = player.config.oni
        var warned: Double?
        var openings = 0
        for _ in 0..<4800 {
            player.step(PlayerInput())
            for event in player.events {
                switch event.kind {
                case .enemyWarned: warned = player.time
                case .enemyStruck:
                    guard let start = warned else { return XCTFail("A strike without a warning") }
                    XCTAssertGreaterThanOrEqual(player.time - start, min(rules.sweep.windup, rules.leap.windup, rules.wave.windup) - 0.01)
                    warned = nil
                case .oniOpened: openings += 1
                default: break
                }
            }
        }
        XCTAssertGreaterThan(openings, 5)
        XCTAssertGreaterThanOrEqual(rules.open.min()!, 1)
    }

    func testOnlyAnOpeningCanBeHit() {
        let player = fight(from: 480)
        player.step(PlayerInput(attack: true))
        var kinds: [PlayerEvent.Kind] = []
        for _ in 0..<40 {
            player.step(PlayerInput())
            kinds += player.events.map(\.kind)
        }
        XCTAssertTrue(kinds.contains(.clanged))
        XCTAssertEqual(player.oni?.hits, 27)
        XCTAssertGreaterThan(player.x, 620, "The dash still goes through")

        XCTAssertTrue(run(player, until: { $0.move == .open }))
        let way: Double = player.oni!.x > player.x ? 1 : -1
        player.step(PlayerInput(steer: way, attack: true))
        run(player, until: { $0.hits == 26 }, seconds: 1)
        XCTAssertEqual(player.oni?.hits, 26)
    }

    func testAnOpeningTakesThreeHits() {
        let player = fight(from: 560) { $0.oni.open = [30, 30, 30] }
        XCTAssertTrue(run(player, until: { $0.move == .open }))
        run(player, until: { $0.move != .open }) {
            PlayerInput(steer: player.oni!.x > player.x ? 1 : -1, attack: player.action != .slashing)
        }
        XCTAssertEqual(player.oni?.hits, 24)
        XCTAssertEqual(player.oni?.move, .rest)
    }

    func testAWaveCanBeJumped() {
        func meetsWave(jumping: Bool) -> Int {
            let player = fight(from: 150) {
                $0.oni.order = [[.wave], [.wave], [.wave]]
                $0.oni.walk = 0
            }
            run(player, until: { _ in !player.waves.isEmpty })
            run(player, until: { _ in player.waves.isEmpty }) {
                PlayerInput(jump: jumping && player.isGrounded && player.waves.contains { abs($0.x - player.x) < 75 })
            }
            return player.hurts
        }
        XCTAssertEqual(meetsWave(jumping: true), 0)
        XCTAssertEqual(meetsWave(jumping: false), 1)
    }

    func testLosingRepeatsOnlyTheCurrentPart() {
        let player = fight(from: 560) {
            $0.oni.open = [30, 30, 30]
            $0.oni.most = 99
        }
        let attack = { PlayerInput(steer: player.oni!.x > player.x ? 1 : -1, attack: player.oni!.move == .open && player.action != .slashing) }
        XCTAssertTrue(run(player, until: { $0.hits <= 16 }, seconds: 60, attack))
        let points = player.points
        XCTAssertGreaterThan(points, 0)
        let falls = player.falls
        XCTAssertTrue(run(player, until: { _ in player.falls > falls }, seconds: 200))
        XCTAssertEqual(player.oni?.hits, 18)
        XCTAssertEqual(player.hearts, 3)
        XCTAssertLessThan(player.points, points, "Hits of the lost try do not count twice")
    }

    func testTheGateOpensOnlyBehindTheOni() {
        let player = fight(from: 780) { $0.roles.oni = .init(hits: 1, score: 1000) }
        for _ in 0..<60 { player.step(PlayerInput(steer: 1)) }
        XCTAssertGreaterThan(player.x, 800)
        XCTAssertNotEqual(player.movement, .cleared)
        XCTAssertTrue(run(player, until: { $0.phase == .cut }) {
            PlayerInput(steer: player.oni!.x > player.x ? 1 : -1, attack: player.oni!.move == .open && player.action == .none)
        })
        run(player, until: { _ in player.movement == .cleared }, seconds: 5) { PlayerInput(steer: player.x < 790 ? 1 : 0.3) }
        XCTAssertEqual(player.movement, .cleared)
    }
}
