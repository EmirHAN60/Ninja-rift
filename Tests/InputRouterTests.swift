import XCTest
@testable import NinjaRift

final class InputRouterTests: XCTestCase {
    private func makeRouter(swipeUpJumps: Bool = false) -> InputRouter {
        var config = GameConfig.standard.input
        config.swipeUpJumps = swipeUpJumps
        let router = InputRouter(config: config)
        router.viewWidth = 900
        router.buttons = [
            InputRouter.Button(press: .jump, x: 838, y: 354, radius: 38, reach: 50),
            InputRouter.Button(press: .attack, x: 742, y: 362, radius: 34, reach: 46)
        ]
        return router
    }

    func testThreeFingersAtOnce() {
        let router = makeRouter()
        router.touchBegan(1, x: 150, y: 300, time: 0)
        router.touchMoved(1, x: 210, y: 300, time: 0.05)
        router.touchBegan(2, x: 838, y: 354, time: 0.1)
        router.touchBegan(3, x: 742, y: 362, time: 0.1)
        let input = router.take()
        XCTAssertEqual(input.steer, 1)
        XCTAssertTrue(input.jump)
        XCTAssertTrue(input.attack)
        XCTAssertFalse(input.slam)

        let next = router.take()
        XCTAssertEqual(next.steer, 1, "Steering lasts while the thumb is down")
        XCTAssertFalse(next.jump, "A press counts once")
        XCTAssertFalse(next.attack)
        router.touchEnded(1)
        XCTAssertEqual(router.take().steer, 0)
    }

    func testSwipeDownDivesOnce() {
        let router = makeRouter()
        router.touchBegan(1, x: 838, y: 330, time: 0)
        XCTAssertTrue(router.take().jump)
        router.touchMoved(1, x: 840, y: 380, time: 0.1)
        XCTAssertTrue(router.take().slam)
        router.touchMoved(1, x: 840, y: 400, time: 0.15)
        XCTAssertFalse(router.take().slam)
    }

    func testSlowDragIsNoSwipe() {
        let router = makeRouter()
        router.touchBegan(1, x: 150, y: 200, time: 0)
        for step in 1...10 { router.touchMoved(1, x: 150, y: 200 + Double(step) * 10, time: Double(step) * 0.1) }
        XCTAssertFalse(router.take().slam)
    }

    func testSwipeUpJumpsOnlyWithTheFlag() {
        for flag in [false, true] {
            let router = makeRouter(swipeUpJumps: flag)
            router.touchBegan(1, x: 500, y: 300, time: 0)
            router.touchMoved(1, x: 500, y: 240, time: 0.1)
            XCTAssertEqual(router.take().jump, flag)
        }
    }

    func testKeyboardAndMouseTogether() {
        let router = makeRouter()
        router.keyDown(.faster)
        router.keyDown(.jump)
        router.mouseChanged(primary: true, secondary: false)
        let input = router.take()
        XCTAssertEqual(input.steer, 1)
        XCTAssertTrue(input.jump)
        XCTAssertTrue(input.attack)
        router.keyDown(.jump)
        XCTAssertFalse(router.take().jump, "A held key does not repeat")
    }

    func testMouseAlone() {
        let router = makeRouter()
        router.mouseChanged(primary: true, secondary: false)
        router.mouseChanged(primary: true, secondary: true)
        let input = router.take()
        XCTAssertTrue(input.attack)
        XCTAssertTrue(input.jump)
        XCTAssertEqual(input.steer, 0)
    }
}
