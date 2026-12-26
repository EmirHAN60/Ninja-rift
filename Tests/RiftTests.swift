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
            player.restart()
            var random = PaperRandom(seed: UInt64(seed)), steer = 1.0, wrong: [String] = []
            for tick in 0..<9600 where !player.isOver {
                if tick % 70 == 0 { steer = [-1, 0, 1, 1, 1][Int(random.next() * 4.99)] }
                player.visible = VisibleArea(left: player.x - 400, right: player.x + 400, bottom: player.y - 200, top: player.y + 300)
                let before = player.enemies
                player.step(PlayerInput(steer: steer, jump: random.next() < 0.02, attack: random.next() < 0.05, ultimate: random.next() < 0.02))
                let standing = player.enemies.indices.filter { player.enemies[$0].phase == .standing }
                for index in standing {
                    let enemy = player.enemies[index]
                    // Endless mode: a charge and a leap are ways to move, and everything else that attacks stands still.
                    if enemy.move == .rush || enemy.isLeaping { continue }
                    if before[index].move != .rest, before[index].move == enemy.move, before[index].x != enemy.x { wrong.append("\(tick) walks while it attacks") }
                    let hasFloor = [-19.0, 19].allSatisfy { side in
                        player.level.solids.contains { $0.top == enemy.y && enemy.x + side >= $0.left && enemy.x + side <= $0.right }
                    }
                    if !hasFloor { wrong.append("\(tick) left its floor") }
                    let isCrowded = standing.contains {
                        let other = player.enemies[$0]
                        return $0 != index && other.y == enemy.y && other.move != .air && abs(other.x - enemy.x) < (level.isEndless ? 60 : 70)
                    }
                    if isCrowded { wrong.append("\(tick) stands in another guard") }
                }
            }
            XCTAssertEqual(wrong.prefix(3), [])
        }
    }

    // MARK: Guards who hunt, and their plates

    func testPlatesTakeOneHitEachAndEveryHitNeedsItsOwnPress() {
        let player = fight([EnemySpot(x: 150, y: 0)], moves: true) { $0.roles.sword.range = 1 }
        player.dress(0, hits: 3)
        XCTAssertEqual(player.config.plates(of: player.enemies[0]), 2)
        // Every dash ends behind the guard, so the next one goes the other way.
        func press(_ way: Double) -> [PlayerEvent.Kind] {
            run(player, 60) { PlayerInput(steer: $0 == 0 ? way : 0, attack: $0 == 0) }.map(\.kind)
        }
        let first = press(1)
        XCTAssertTrue(first.contains(.armorHit))
        XCTAssertEqual(player.enemies[0].hits, 2, "One press, one plate")
        XCTAssertTrue(press(-1).contains(.armorBroken))
        XCTAssertEqual(player.enemies[0].phase, .standing)
        XCTAssertTrue(press(1).contains(.enemyCut))
        XCTAssertEqual(player.combo, 3)
    }

    /// Records what a scripted runner meets on its way, up to `metres`.
    private func hunted(seed: Int, ticks: Int, each: (PlayerController, [Enemy]) -> Void) -> PlayerController {
        let player = endless(seed), pilot = DemoPilot()
        for tick in 0..<ticks where !player.isOver {
            player.visible = VisibleArea(left: player.x - 300, right: player.x + 520, bottom: player.y - 160, top: player.y + 260)
            let before = player.enemies
            // The runner presses once a frame, and the rules run twice as often.
            var input = pilot.runInput(for: player, tick / 2)
            if tick % 2 == 1 { input = PlayerInput(steer: input.steer) }
            player.step(input)
            each(player, before)
        }
        return player
    }

    func testHuntersComeOverButAlwaysWarn() {
        var rushes = 0, landings = 0, wrong: [String] = []
        for seed in 1...6 {
            _ = hunted(seed: seed, ticks: 14400) { player, before in
                let rules = player.config.hunt
                for (old, new) in zip(before, player.enemies) where old.phase == .standing && new.phase == .standing {
                    if old.move == .rest, ![.rest, .windup, .crouch].contains(new.move) { wrong.append("\(new.move) without a warning") }
                    if new.move == .rush, old.move != .rush {
                        rushes += 1
                        if old.move != .windup || old.moveTime < rules.rush.windup * 0.7 - 0.02 { wrong.append("Short warning of a charge") }
                    }
                    if old.move == .air, new.move != .air {
                        landings += 1
                        if new.y != old.leapToFloor { wrong.append("Lands beside the ring") }
                    }
                }
            }
        }
        print("PROBE hunt: \(rushes) charges, \(landings) landings")
        XCTAssertEqual(wrong.prefix(3), [])
        XCTAssertGreaterThan(rushes + landings, 0)
    }

    func testPlatesAndLightsComeWithTheDistance() {
        var lights: [Int] = [], early = 0, late = 0
        let player = endless(3)
        for _ in 0..<90 {
            guard let next = player.sections.last else { return XCTFail("The way ends") }
            player.put(at: LevelLayout.Spot(x: next.x + 60, y: next.y))
            player.step(PlayerInput())
            if player.events.contains(where: { $0.kind == .themeChanged }) { lights.append(player.theme) }
            for enemy in player.enemies where enemy.section >= 0 && enemy.phase != .cut {
                XCTAssertLessThanOrEqual(enemy.hits, player.config.armor.hitsMost)
                let plates = player.config.plates(of: enemy)
                let metres = enemy.home / player.config.rift.metre
                if metres < 100 { early += plates } else if metres > 1000 { late += plates }
            }
        }
        XCTAssertEqual(early, 0, "The first guards fall with one hit")
        XCTAssertGreaterThan(late, 0)
        XCTAssertGreaterThan(lights.count, 3)
        XCTAssertEqual(lights, lights.sorted())
    }

    @MainActor
    func testTheNextLightIsDrawnAheadAndOldOnesGo() {
        let lights = RiftLights(size: CGSize(width: 800, height: 420))
        lights.prepare(6)
        let light = lights.light(6)
        XCTAssertEqual(light.tone.accent, StageTone.rift[1].accent, "The lights go round")
        XCTAssertEqual(light.parts.count, PaperArt.Part.allCases.count)
        lights.keep([1])
        XCTAssertTrue(lights.light(1) === light)
        lights.keep([2])
        XCTAssertFalse(lights.light(1) === light)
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

    // MARK: The wall cut

    /// A wall to slide down, and two guards beside it that never attack.
    private func besideWall(moves: Bool, paper: [LevelLayout.Solid] = []) -> PlayerController {
        var config = GameConfig.standard
        config.roles.sword.range = 1
        let level = LevelLayout(
            start: LevelLayout.Spot(x: -30, y: 0),
            solids: [
                LevelLayout.Solid(left: -2000, bottom: -400, right: 2000, top: 0),
                LevelLayout.Solid(left: -200, bottom: 0, right: -60, top: 900)
            ] + paper,
            ink: [], lanterns: [], target: nil, enemies: [EnemySpot(x: 50, y: 0), EnemySpot(x: 90, y: 0)], finish: nil,
            isReady: true, moves: moves
        )
        return PlayerController(config: config, level: level)
    }

    /// Jumps against the wall and slashes once on the way down.
    private func slashFromWall(_ player: PlayerController) -> [PlayerEvent] {
        var hasSlashed = false, longest = 0.0
        let events = (0..<200).flatMap { tick -> [PlayerEvent] in
            let slashes = !hasSlashed && player.movement == .wallSlide && player.vy <= 0
            hasSlashed = hasSlashed || slashes
            player.step(PlayerInput(steer: tick < 60 ? -1 : 0, jump: tick == 0, attack: slashes))
            longest = max(longest, player.comboTime)
            return player.events
        }
        if player.kills > 0 { XCTAssertEqual(longest, player.config.wallCut.combo, "The combo lasts longer") }
        return events
    }

    func testASlashFromTheWallCutsEveryoneInReach() {
        let player = besideWall(moves: true), events = slashFromWall(player)
        XCTAssertEqual(events.filter { $0.kind == .wallCut }.map(\.side), [1], "Once, away from the wall")
        XCTAssertEqual(player.enemies.map(\.phase), [.cut, .cut])
        XCTAssertEqual(player.charge, 4, "Two cuts, worth two each")
    }

    func testTheWallCutStopsAtPaper() {
        let player = besideWall(moves: true, paper: [LevelLayout.Solid(left: 0, bottom: 0, right: 10, top: 300)])
        XCTAssertTrue(slashFromWall(player).contains { $0.kind == .wallCut })
        XCTAssertEqual(player.kills, 0)
    }

    func testThePracticeLevelsHaveNoWallCut() {
        let player = besideWall(moves: false)
        XCTAssertFalse(slashFromWall(player).contains { $0.kind == .wallCut })
        XCTAssertEqual(player.kills, 0)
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

    private func endless(_ seed: Int) -> PlayerController {
        let player = PlayerController(level: .rift)
        player.seed = seed
        player.restart()
        return player
    }

    /// Whatever the seed, the paper has no gap that cannot be jumped and no step that needs more than a wall jump,
    /// and it stays short however long the run gets.
    func testTheWayGoesOnWithoutEnd() {
        for seed in 1...12 {
            let player = endless(seed)
            var last = player.sections[0]
            XCTAssertEqual(last.name, "field")
            for _ in 0..<60 {
                guard let next = player.sections.first(where: { $0.id == last.id + 1 }) else { return XCTFail("The way ends") }
                XCTAssertEqual(next.x, last.end)
                XCTAssertEqual(next.y, last.y + last.rise)
                XCTAssertNotEqual(next.name, last.name)
                XCTAssertEqual(next.id % 4 == 3, RiftSection.all.first { $0.name == next.name }?.door != nil)
                XCTAssertTrue(player.level.solids.contains { $0.left == next.x && $0.top == next.y }, "A floor to arrive on")
                player.put(at: LevelLayout.Spot(x: next.x + 60, y: next.y))
                player.step(PlayerInput())
                XCTAssertEqual(player.y, next.y)
                XCTAssertLessThanOrEqual(player.sections.count, 7)
                XCTAssertEqual(player.enemies.count, player.config.rift.slots, "The same few guards are used again")
                last = next
            }
        }
    }

    func testEverySectionFitsThePictures() {
        for section in RiftSection.all {
            for solid in section.solids {
                let part = PaperArt.Part(solid), size = part.size
                let width = solid.right - solid.left, height = solid.top - solid.bottom
                XCTAssertLessThanOrEqual(width, Double(size.width), section.name)
                XCTAssertEqual(width.truncatingRemainder(dividingBy: 30), 0, section.name)
                if part == .wall { XCTAssertLessThanOrEqual(height, Double(size.height)) } else { XCTAssertEqual(height, Double(size.height), section.name) }
            }
            for spot in section.spots {
                XCTAssertTrue(section.solids.contains { $0.top == spot.y && spot.x - 24 >= $0.left && spot.x + 24 <= $0.right }, section.name)
            }
        }
    }

    func testAPostOpensWithItsLastCut() throws {
        let player = endless(1)
        while !player.sections.contains(where: { $0.door != nil }) {
            player.put(at: LevelLayout.Spot(x: player.sections.last!.x + 60, y: player.sections.last!.y))
            player.step(PlayerInput())
        }
        let place = try XCTUnwrap(player.sections.first { $0.door != nil }), door = try XCTUnwrap(place.door)
        XCTAssertTrue(player.level.solids.contains { $0.left == door.left && $0.top == door.top })
        player.put(at: LevelLayout.Spot(x: place.x + 60, y: place.y))
        player.step(PlayerInput())
        XCTAssertGreaterThan(player.postGuards, 1)
        let depth = player.wave
        player.clearGuards(of: place.id)
        player.step(PlayerInput())
        XCTAssertTrue(player.events.contains { $0.kind == .postOpened })
        XCTAssertEqual(player.wave, depth + 1)
        XCTAssertEqual(player.postGuards, 0)
        XCTAssertFalse(player.level.solids.contains { $0.left == door.left && $0.top == door.top })
    }

    func testAFallCostsAHeartAndLeadsBackToTheSection() throws {
        let player = try XCTUnwrap((1...30).lazy.map(self.endless).first { $0.sections.contains { $0.name == "pools" } })
        let pools = try XCTUnwrap(player.sections.first { $0.name == "pools" })
        player.put(at: LevelLayout.Spot(x: pools.x + 330, y: pools.y - 60))
        let events = run(player, 60)
        XCTAssertEqual(events.filter { $0.kind == .returned }.count, 1)
        XCTAssertEqual(player.hearts, 2)
        XCTAssertEqual(player.falls, 1)
        XCTAssertEqual(player.x, pools.x + 60, accuracy: 60)
        XCTAssertEqual(player.y, pools.y)
    }

    func testTheRunEndsWithoutHearts() {
        let player = endless(1)
        var ends = 0
        while !player.isOver, player.time < 300 {
            // Up to the first guard, and then no resistance.
            let isMet = player.enemies.contains { $0.phase == .standing && abs($0.x - player.x) < 60 }
            player.step(PlayerInput(steer: isMet ? 0 : 0.6))
            ends += player.events.filter { $0.kind == .riftEnded }.count
        }
        XCTAssertEqual(ends, 1)
        XCTAssertEqual(player.hurts, 3)
        XCTAssertTrue(run(player, 60).isEmpty)
        player.restart()
        XCTAssertFalse(player.isOver)
        XCTAssertEqual(player.hearts, 3)
        XCTAssertEqual(player.wave, 1)
        XCTAssertEqual(player.sections.first?.id, 0)
    }

    func testTheBestOfEndlessModeIsKept() throws {
        var progress = Progress()
        XCTAssertTrue(progress.record(RiftBest(distance: 500, kills: 40, score: 9000)))
        XCTAssertFalse(progress.record(RiftBest(distance: 700, kills: 30, score: 8000)))
        XCTAssertEqual(progress.rift, RiftBest(distance: 700, kills: 40, score: 9000))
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
        run(player, 120) { _ in PlayerInput(steer: 1) }
        XCTAssertGreaterThan(player.metres, 3)
        model.finish(player)
        XCTAssertEqual(model.screen, .result)
        XCTAssertEqual(model.result?.rift?.distance, player.metres)
        XCTAssertEqual(model.progress.rift?.distance, player.metres)
        XCTAssertEqual(model.wallet.gems, gems)
        XCTAssertEqual(model.currentStage.stage?.number, 1)
        model.pressMain()
        XCTAssertTrue(model.level.isEndless, "Again")
        XCTAssertNil(model.screen)
    }

    // MARK: Sound

    func testOnlyTheMostImportantSoundsOfAFrameStart() {
        let asked: Set<Sound> = [.cut, .note2, .note5, .slash1, .land, .warn, .wallCut, .arrow]
        let chosen = SoundMix.choose(asked)
        XCTAssertEqual(chosen.count, SoundMix.starts)
        XCTAssertEqual(chosen.prefix(3), [.warn, .wallCut, .cut])
        XCTAssertFalse(chosen.contains(.note2), "Only the highest note of a chain")
        XCTAssertEqual(SoundMix.choose([.jump]), [.jump])
    }

    func testABusyVoiceGivesWayOnlyToWhatMattersMore() {
        let free = [(weight: 9, start: 0.0, end: 5.0), (weight: 2, start: 1.0, end: 1.5)]
        XCTAssertEqual(SoundMix.voice(for: .jump, among: free, at: 2), 1)
        let busy = [(weight: 5, start: 0.0, end: 5.0), (weight: 4, start: 2.0, end: 5.0), (weight: 4, start: 1.0, end: 5.0)]
        XCTAssertEqual(SoundMix.voice(for: .cut, among: busy, at: 3), 2, "The oldest of the least important")
        XCTAssertNil(SoundMix.voice(for: .jump, among: busy, at: 3))
    }

    // MARK: Performance

    /// The work of the main thread while a scripted player runs, for the report. The Macs differ, so only a wide limit is checked.
    @MainActor
    func testTheRunStaysLight() throws {
        // The first one also pays for fonts and pictures that every level shares.
        for (name, level) in [("first", LevelLayout.rift), ("rift", .rift), ("stage 2", .secondStage)] {
            let scene = LevelScene(level: level, size: CGSize(width: 874, height: 402))
            scene.arrange(size: scene.size, insets: .zero)
            scene.startRun()
            var frames: [Double] = [], most = 0
            for frame in 0..<1800 {
                let work = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
                scene.playTestFrame(frame)
                frames.append(Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - work) / 1e6)
                most = max(most, scene.nodeCount)
            }
            let slowest = frames.enumerated().sorted { $0.element > $1.element }.prefix(4)
                .map { "\($0.offset): \(String(format: "%.1f", $0.element))" }
            frames.sort()
            let half = frames[900], nearly = frames[1782], worst = frames[1799]
            print("PROBE \(name) frame: \(String(format: "%.2f ms half, %.2f ms 99 %%, %.2f ms worst", half, nearly, worst)), \(most) nodes, slowest \(slowest)")
            XCTAssertLessThan(half, 16)
            XCTAssertLessThan(most, 2500)
        }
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
