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
        router.keyDown(.right)
        router.keyDown(.jump)
        router.mouseChanged(primary: true, secondary: false)
        let input = router.take()
        XCTAssertEqual(input.steer, 1)
        XCTAssertTrue(input.jump)
        XCTAssertTrue(input.attack)
        router.keyDown(.jump)
        XCTAssertFalse(router.take().jump, "A held key does not repeat")
    }

    func testTurningAroundNeedsNoLongDrag() {
        let router = makeRouter()
        router.touchBegan(1, x: 100, y: 300, time: 0)
        router.touchMoved(1, x: 300, y: 300, time: 0.3)
        XCTAssertEqual(router.take().steer, 1)
        router.touchMoved(1, x: 220, y: 300, time: 0.6)
        XCTAssertEqual(router.take().steer, -1)
    }

    func testRightSideNeverTouchesTheSteeringThumb() {
        let router = makeRouter()
        router.touchBegan(1, x: 150, y: 300, time: 0)
        router.touchMoved(1, x: 110, y: 300, time: 0.05)
        router.touchBegan(2, x: 838, y: 330, time: 0.1)
        router.touchMoved(2, x: 838, y: 385, time: 0.2)
        let input = router.take()
        XCTAssertEqual(input.steer, -1)
        XCTAssertTrue(input.jump)
        XCTAssertTrue(input.slam)
        router.touchEnded(2)
        XCTAssertEqual(router.take().steer, -1)
    }

    func testRestartWaitsUntilItIsTaken() {
        let router = makeRouter()
        router.buttons.append(InputRouter.Button(press: .restart, x: 866, y: 34, radius: 19, reach: 28))
        router.touchBegan(1, x: 866, y: 34, time: 0)
        _ = router.take()
        XCTAssertTrue(router.takeRestart())
        XCTAssertFalse(router.takeRestart())
        XCTAssertFalse(router.takePause())
    }

    func testMouseArrowsSteerOnlyWithTheFlag() {
        for flag in [false, true] {
            var config = GameConfig.standard.input
            config.mouseArrows = flag
            let router = InputRouter(config: config)
            router.arrows = [InputRouter.Arrow(way: 1, x: 158, y: 364, radius: 36, reach: 44)]
            router.mouseMoved(x: 160, y: 360)
            router.mouseChanged(primary: true, secondary: true)
            let input = router.take()
            XCTAssertEqual(input.steer, flag ? 1 : 0)
            XCTAssertTrue(input.attack)
            XCTAssertTrue(input.jump)
            router.mouseMoved(x: 500, y: 100)
            XCTAssertEqual(router.take().steer, 0)
        }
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
