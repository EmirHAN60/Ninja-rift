import Foundation

/// Turns touches, keys and mouse buttons into one `PlayerInput`.
/// It knows nothing about UIKit, so the tests can press everything at once.
/// Positions are in view units with y pointing down.
final class InputRouter {
    enum Press {
        case jump, attack, slam, ultimate, restart, pause
    }

    enum Key {
        case left, right, jump, slam, ultimate
    }

    struct Button {
        let press: Press
        let x, y: Double
        /// Drawn size.
        let radius: Double
        /// Size that reacts to a finger.
        let reach: Double
    }

    /// Steers while the mouse points at it. Used only with the `mouseArrows` test switch.
    struct Arrow {
        let way: Double
        let x, y: Double
        let radius: Double
        let reach: Double
    }

    private struct Touch {
        /// Where the thumb counts as resting.
        var middleX: Double
        let y: Double
        let steers: Bool
        var steer = 0.0
        var swipeX, swipeY, swipeTime: Double
        var hasSwiped = false
    }

    var viewWidth = 1.0
    var buttons: [Button] = []
    var arrows: [Arrow] = []
    private(set) var pointedWay = 0.0

    private let config: GameConfig.Input
    private var touches: [Int: Touch] = [:]
    private var heldKeys: Set<Key> = []
    private var presses: Set<Press> = []
    private var mouse = (primary: false, secondary: false)

    init(config: GameConfig.Input = GameConfig.standard.input) {
        self.config = config
    }

    /// Returns this moment's input. A press is handed over once; steering lasts as long as it is held.
    func take() -> PlayerInput {
        defer { presses.formIntersection([.restart, .pause]) }
        return PlayerInput(
            steer: steer,
            jump: presses.contains(.jump),
            attack: presses.contains(.attack),
            slam: presses.contains(.slam),
            ultimate: presses.contains(.ultimate)
        )
    }

    /// Whether the restart or the pause button was pressed since the last call.
    func takeRestart() -> Bool { presses.remove(.restart) != nil }
    func takePause() -> Bool { presses.remove(.pause) != nil }

    /// Where the steering thumb rests and how far it steers, for drawing.
    var thumb: (x: Double, y: Double, steer: Double)? {
        touches.values.first(where: \.steers).map { ($0.middleX, $0.y, $0.steer) }
    }

    /// How many fingers are down.
    var fingers: Int { touches.count }

    func clearPresses() {
        presses = []
    }

    func releaseAll() {
        touches = [:]
        heldKeys = []
        presses = []
        mouse = (false, false)
        pointedWay = 0
    }

    private var steer: Double {
        let keys = (heldKeys.contains(.right) ? 1.0 : 0) - (heldKeys.contains(.left) ? 1.0 : 0)
        let thumb = touches.values.filter(\.steers).reduce(0) { $0 + $1.steer }
        return max(-1, min(1, keys + thumb + pointedWay))
    }

    // MARK: Touch

    func touchBegan(_ id: Int, x: Double, y: Double, time: Double) {
        let button = buttons.first { hypot(x - $0.x, y - $0.y) <= $0.reach }
        if let button { presses.insert(button.press) }
        touches[id] = Touch(
            middleX: x, y: y, steers: button == nil && x < viewWidth * config.steerZone,
            swipeX: x, swipeY: y, swipeTime: time
        )
    }

    /// A quick swipe down dives, also when it starts on a button or on the steering thumb.
    func touchMoved(_ id: Int, x: Double, y: Double, time: Double) {
        guard var touch = touches[id] else { return }
        defer { touches[id] = touch }
        touch.middleX = max(x - config.steerRadius, min(x + config.steerRadius, touch.middleX))
        touch.steer = (x - touch.middleX) / config.steerRadius
        if time - touch.swipeTime > config.swipeTime {
            touch.swipeTime = time
            touch.swipeX = x
            touch.swipeY = y
            touch.hasSwiped = false
        }
        let sideways = abs(x - touch.swipeX)
        let down = y - touch.swipeY
        guard !touch.hasSwiped, abs(down) >= config.swipeDistance, abs(down) >= sideways * 1.2 else { return }
        if down > 0 {
            presses.insert(.slam)
            touch.hasSwiped = true
        } else if config.swipeUpJumps {
            presses.insert(.jump)
            touch.hasSwiped = true
        }
    }

    func touchEnded(_ id: Int) {
        touches[id] = nil
    }

    // MARK: Keyboard and mouse

    func keyDown(_ key: Key) {
        guard heldKeys.insert(key).inserted else { return }
        switch key {
        case .jump: presses.insert(.jump)
        case .slam: presses.insert(.slam)
        case .ultimate: presses.insert(.ultimate)
        case .left, .right: break
        }
    }

    func keyUp(_ key: Key) {
        heldKeys.remove(key)
    }

    /// Left attacks and right jumps. Only a button that was not down before counts.
    func mouseChanged(primary: Bool, secondary: Bool) {
        if primary, !mouse.primary { presses.insert(.attack) }
        if secondary, !mouse.secondary { presses.insert(.jump) }
        mouse = (primary, secondary)
    }

    /// Pointing at an arrow steers. No button is needed, so left and right click keep their jobs.
    func mouseMoved(x: Double, y: Double) {
        let arrow = config.mouseArrows ? arrows.first { hypot(x - $0.x, y - $0.y) <= $0.reach } : nil
        pointedWay = arrow?.way ?? 0
    }

    func mouseLeft() {
        pointedWay = 0
    }
}
