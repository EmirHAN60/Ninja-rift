import XCTest

/// Real fingers on a running game: iOS delivers the touches, the game reads them, and `TouchProbe` tells what came of them.
/// They also run on a connected iPhone.
///
/// The test tool of the simulator is not exact: it delivers every tap as two touches, and with several fingers down it sometimes
/// swaps their places. So the presses are compared with the touches that really arrived, and the direction is read before a swap can happen.
/// Only a hand on a real iPhone can confirm the rest.
@MainActor
final class TwoThumbTests: XCTestCase {
    private struct Report: Decodable {
        struct Button: Decodable {
            let press: String
            let x, y, radius, reach: Double
        }

        struct Line: Decodable {
            let event: String
            let side, at, x, y, facing, steer: Double
            let tick, fingers: Int
        }

        let width, height: Double
        /// Top, left, bottom, right.
        let safe: [Double]
        let orientation: Int
        /// Steps of the rules since the level was opened, 120 for each second of the game.
        let tick: Int
        let buttons: [Button]
        let lines: [Line]
        let touches: [String]

        func all(_ event: String) -> [Line] { lines.filter { $0.event == event } }
        /// How many touches began on a button. The touches are noted in the 420 units of the game, the buttons in points.
        func delivered(_ press: String) -> Int {
            guard let button = buttons.first(where: { $0.press == press }) else { return 0 }
            let scale = height / 420
            return touches.filter { touch in
                let parts = touch.split(separator: " ")
                guard touch.hasPrefix("began"), parts.count == 3 else { return false }
                let place = parts[1].split(separator: ",").compactMap { Double($0) }
                return place.count == 2 && hypot(place[0] * scale - button.x, place[1] * scale - button.y) <= button.reach
            }.count
        }
        func place(_ press: String) throws -> CGPoint {
            let button = try XCTUnwrap(buttons.first { $0.press == press })
            return CGPoint(x: button.x, y: button.y)
        }
    }

    private let app = XCUIApplication()

    // MARK: Two thumbs

    func testDashGoesTheWayTheThumbHolds() throws {
        // The guard on the right is nearer, but the thumb holds left.
        let left = try play(level: "chain", from: "460,0", thumb: [(0.1, -1)], presses: [(0.25, "attack")], until: 1.2)
        let dash = try XCTUnwrap(left.all("dashed").first)
        XCTAssertEqual(dash.facing, -1)
        XCTAssertEqual(left.lines.map(\.fingers).max(), 2, "Both thumbs were down")
        XCTAssertEqual(try XCTUnwrap(left.all("enemyCut").first).at, 380, accuracy: 1)

        // And the other way round.
        let right = try play(level: "chain", from: "300,0", thumb: [(0.1, 1)], presses: [(0.25, "attack")], until: 1.2)
        XCTAssertEqual(try XCTUnwrap(right.all("dashed").first).facing, 1)
        XCTAssertEqual(try XCTUnwrap(right.all("enemyCut").first).at, 380, accuracy: 1)
    }

    func testSteeringGoesOnWhileAttacking() throws {
        let report = try play(
            level: "chain", from: "70,0", thumb: [(0.1, 1)],
            presses: [(0.3, "attack"), (0.8, "attack"), (1.3, "attack")], until: 2
        )
        let attacks = report.all("attacked")
        XCTAssertGreaterThanOrEqual(attacks.count, 3)
        XCTAssertLessThanOrEqual(attacks.count, report.delivered("attack"), "One attack for each touch, never more")
        XCTAssertGreaterThanOrEqual(report.all("enemyCut").count, 3)
        let first = attacks[0].tick, last = attacks[1].tick
        let between = report.lines.filter { $0.tick >= first && $0.tick <= last }
        XCTAssertTrue(between.allSatisfy { $0.steer > 0.95 }, "Pressing never lets go of the direction")
        XCTAssertEqual(report.lines.map(\.fingers).max(), 2, "Both thumbs were down")
    }

    func testThumbTurnsBetweenTwoAttacks() throws {
        let report = try play(
            level: "chain", from: "300,0", thumb: [(0.1, 1), (0.55, -1)],
            presses: [(0.25, "attack"), (0.8, "attack")], until: 1.8
        )
        // Every tap arrives as two touches, and between the two of the second tap the tool may swap the thumbs.
        // So only the first attack of each tap counts.
        let attacks = report.all("attacked"), first = try XCTUnwrap(attacks.first)
        let second = try XCTUnwrap(attacks.first { $0.tick > first.tick + 40 })
        XCTAssertEqual([first.facing, second.facing], [1, -1], "First to the right, then to the left")
    }

    func testJumpAndAttackTogetherWhileSteering() throws {
        let report = try play(
            level: "chain", from: "70,0", thumb: [(0.1, 1)], presses: [(0.3, "jump"), (0.33, "attack")], until: 1.2
        )
        XCTAssertTrue((1...max(1, report.delivered("jump"))).contains(report.all("jumped").count))
        XCTAssertTrue((1...max(1, report.delivered("attack"))).contains(report.all("attacked").count))
        // Three, if the tool lets the two taps overlap.
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(report.lines.map(\.fingers).max()), 2, "Several fingers were down at once")
        XCTAssertEqual(try XCTUnwrap(report.all("attacked").first).steer, 1, accuracy: 0.05)
    }

    func testWallJumpsWhileTheThumbHoldsOneWay() throws {
        let report = try play(
            level: "stage1", from: "1250,0", thumb: [(0.1, 1)],
            presses: (0..<10).map { (0.4 + 0.4 * Double($0), "jump") }, until: 4.6
        )
        let jumps = report.all("wallJumped")
        XCTAssertGreaterThanOrEqual(jumps.count, 2)
        XCTAssertTrue(jumps.contains { $0.side == 1 } && jumps.contains { $0.side == -1 }, "From wall to wall")
        XCTAssertGreaterThan(try XCTUnwrap(report.lines.map(\.y).max()), 200, "It climbs")
    }

    func testSwipeDownSlams() throws {
        // With the right thumb, while the left one steers.
        let right = try play(level: "combat", from: "80,0", thumb: [(0.1, 1)], presses: [(0.3, "jump")], swipe: 0.5, until: 1.5)
        XCTAssertEqual(right.all("slamStarted").count, 1)
        XCTAssertEqual(right.all("slamLanded").count, 1)
        XCTAssertEqual(right.lines.map(\.fingers).max(), 2, "Both thumbs were down")
        XCTAssertGreaterThan(try XCTUnwrap(right.all("jumped").first).steer, 0.95, "The direction is held during the jump")
    }

    func testButtonsAtTheTop() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        let report = try open(level: "chain", from: "70,0")
        try send([tap(report.place("pause"), report, at: 0)])
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 30), "The pause menu is open")
        sleep(3)
        try shoot("pause")
    }

    // MARK: Layout

    func testEverythingFitsTurnedBothWays() throws {
        for (turn, name) in [(UIDeviceOrientation.landscapeLeft, "left"), (.landscapeRight, "right")] {
            XCUIDevice.shared.orientation = turn
            let report = try open(level: "combat", from: "80,0")
            print("PROBE \(name) \(report.width)x\(report.height) safe \(report.safe) orientation \(report.orientation)")
            XCTAssertGreaterThan(report.width, report.height)
            XCTAssertEqual(report.orientation, name == "left" ? 3 : 4, "The game turns with the iPhone")
            XCTAssertTrue(report.buttons.contains { $0.press == "ultimate" }, "The ring counts too")
            for button in report.buttons {
                print("PROBE \(name) \(button.press) x \(button.x) y \(button.y) radius \(button.radius) reach \(button.reach)")
                XCTAssertGreaterThanOrEqual(button.x - button.radius, report.safe[1])
                XCTAssertLessThanOrEqual(button.x + button.radius, report.width - report.safe[3], "Clear of the camera")
                XCTAssertGreaterThanOrEqual(button.y - button.radius, report.safe[0])
                XCTAssertLessThanOrEqual(button.y + button.radius, report.height - report.safe[2], "Clear of the home bar")
                XCTAssertGreaterThanOrEqual(button.reach * 2, 44, "Large enough for a finger")
                for other in report.buttons where other.press != button.press {
                    XCTAssertGreaterThan(hypot(button.x - other.x, button.y - other.y), button.radius + other.radius)
                }
            }
            try shoot("game-\(name)")
        }
    }

    func testMenuFitsAndStartsAStage() throws {
        for (turn, name) in [(UIDeviceOrientation.landscapeLeft, "left"), (.landscapeRight, "right")] {
            XCUIDevice.shared.orientation = turn
            app.launchArguments = ["-AppleLanguages", "(en)"]
            app.launch()
            let play = app.buttons.element(boundBy: 0)
            XCTAssertTrue(play.waitForExistence(timeout: 30))
            sleep(2)
            let screen = app.frame
            for button in app.buttons.allElementsBoundByIndex {
                XCTAssertTrue(screen.contains(button.frame), "\(button.label) \(button.frame) in \(screen)")
            }
            try shoot("menu-\(name)")
            if name == "right" {
                play.tap()
                XCTAssertTrue(play.waitForNonExistence(timeout: 10), "The menu makes room for the stage")
            }
        }
    }

    func testShopFitsAndSells() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en)", "-shop", "gems"]
        app.launch()
        let pack = app.buttons["500 gems, $1.99"]
        XCTAssertTrue(pack.waitForExistence(timeout: 40), "The pretend store has prices")
        let screen = app.frame
        for name in ["Back", "Outfits", "Blades", "Bundles", "Gems"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.exists && screen.contains(button.frame), "\(name) \(button.frame) in \(screen)")
        }
        pack.tap()
        app.buttons["Outfits"].tap()
        let outfit = app.buttons["Crimson Ronin, 300 gems"]
        if outfit.waitForExistence(timeout: 10) { outfit.tap() }
        XCTAssertTrue(app.buttons["Crimson Ronin, Worn"].waitForExistence(timeout: 10), "Bought and put on")
        try shoot("shop")
        app.buttons["Blades"].tap()
        let look = app.buttons["Preview: Azure Lightning"]
        XCTAssertTrue(look.waitForExistence(timeout: 10) && screen.contains(look.frame), "A blade can be tried")
        look.tap()
        XCTAssertTrue(look.isSelected)
        XCTAssertFalse(app.buttons["Azure Lightning, Worn"].exists, "Trying is not buying")
        try shoot("shop-preview")
        app.buttons["Back"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play'")).firstMatch.waitForExistence(timeout: 10))
    }

    // MARK: Fingers

    /// Starts a level and plays one gesture: `thumb` holds a direction from each time on, `presses` are taps of the other hand.
    private func play(
        level: String, from: String, thumb: [(time: Double, way: Double)], presses: [(time: Double, name: String)],
        swipe: Double? = nil, until end: Double
    ) throws -> Report {
        XCUIDevice.shared.orientation = .landscapeLeft
        let report = try open(level: level, from: from, isCoarse: true)
        // A slow simulator plays in slow motion. The fingers slow down with it, except for the swipe, which has to be quick.
        let slow = min(15, max(1, 1 / (try speed())))
        print("PROBE speed \(String(format: "%.2f", 1 / slow))")
        let middle = CGPoint(x: report.safe[1] + 110, y: report.height - 90)
        let left = Finger(at: upright(middle, report), time: 0)
        var x = middle.x
        // The tool slides evenly from one place to the next, so a thumb that rests needs a place for every moment.
        func rest(from start: Double, to stop: Double) {
            for time in stride(from: start, to: stop - 0.02, by: 0.05) {
                left.move(to: upright(CGPoint(x: x, y: middle.y), report), time: time)
            }
        }
        var free = 0.02
        for hold in thumb {
            rest(from: free, to: hold.time * slow)
            free = hold.time * slow + 0.08
            // Far enough to turn round from the other end, in small moves like a real thumb.
            let goal = middle.x + hold.way * 60
            for part in 1...4 {
                left.move(to: upright(CGPoint(x: x + (goal - x) * Double(part) / 4, y: middle.y), report), time: hold.time * slow + Double(part) * 0.015)
            }
            x = goal
        }
        rest(from: free, to: end * slow)
        left.lift(at: end * slow)
        var fingers = [left]
        for press in presses { fingers.append(tap(try report.place(press.name), report, at: press.time * slow, for: 0.09 * slow)) }
        if let swipe = swipe.map({ $0 * slow }) {
            let top = CGPoint(x: report.width * 0.7, y: report.height * 0.35)
            let finger = Finger(at: upright(top, report), time: swipe)
            for part in 1...5 {
                finger.move(to: upright(CGPoint(x: top.x, y: top.y + Double(part) * 22), report), time: swipe + Double(part) * 0.016)
            }
            finger.lift(at: swipe + 0.12 * slow)
            fingers.append(finger)
        }
        // The guards were awake while the speed was measured, so the restart button sets the level up again.
        try send([tap(try report.place("restart"), report, at: 0)])
        try send(fingers)
        try letPass(ticks: 30)
        let result = try read()
        let events = result.lines.filter { !$0.event.isEmpty }
        print("PROBE \(name) \(events.map { "\($0.tick) \($0.event)@\(Int($0.x)),\(Int($0.y)) steer \($0.steer) fingers \($0.fingers)" })")
        print("PROBE \(name) touches \(result.touches)")
        try shoot(name.filter(\.isLetter))
        return result
    }

    private func tap(_ place: CGPoint, _ report: Report, at time: Double, for length: Double = 0.09) -> Finger {
        let finger = Finger(at: upright(place, report), time: time)
        finger.move(to: upright(place, report), time: time + length / 2)
        finger.lift(at: time + length)
        return finger
    }

    /// The tool takes every place as if the iPhone stood upright, however it is turned.
    private func upright(_ place: CGPoint, _ report: Report) -> CGPoint {
        report.orientation == UIInterfaceOrientation.landscapeRight.rawValue
            ? CGPoint(x: report.height - place.y, y: place.x)
            : CGPoint(x: place.y, y: report.width - place.x)
    }

    private func send(_ fingers: [Finger]) throws {
        XCTAssertNil(PlayFingers(fingers, .portrait))
    }

    private func open(level: String, from: String, isCoarse: Bool = false) throws -> Report {
        continueAfterFailure = false
        app.launchArguments = ["-probe", "YES", "-level", level, "-from", from, "-AppleLanguages", "(en)", "-coarse", isCoarse ? "YES" : "NO"]
        app.launch()
        XCTAssertTrue(game.waitForExistence(timeout: 30))
        // Until the view has turned and the curtain is open.
        try letPass(ticks: 90)
        return try read()
    }

    private func letPass(ticks: Int) throws {
        let first = try read().tick, end = Date(timeIntervalSinceNow: 40)
        while try read().tick < first + ticks {
            XCTAssertLessThan(Date(), end, "The game goes on")
            usleep(200_000)
        }
    }

    /// Seconds of the game for each real second, up to 1.
    private func speed() throws -> Double {
        let first = try read().tick, start = Date()
        sleep(3)
        return Double(try read().tick - first) / 120 / Date().timeIntervalSince(start)
    }

    private var game: XCUIElement { app.descendants(matching: .any)["game"].firstMatch }

    private func read() throws -> Report {
        let text = try XCTUnwrap(game.value as? String)
        return try JSONDecoder().decode(Report.self, from: Data(text.utf8))
    }

    /// For the check on GitHub: a picture in the folder that `SHOTS` names.
    private func shoot(_ name: String) throws {
        let environment = ProcessInfo.processInfo.environment
        guard let folder = environment["SHOTS"], let device = environment["DEVICE"] else { return }
        let place = URL(fileURLWithPath: folder).appendingPathComponent("touch-\(device)-\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: place)
    }
}
