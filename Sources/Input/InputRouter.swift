import Foundation

/// Turns touches, keys and mouse buttons into one `PlayerInput`.
/// It knows nothing about UIKit, so the tests can press everything at once.
/// Positions are in view units with y pointing down.
final class InputRouter {
    enum Press {
        case jump, attack, slam
    }

    enum Key {
        case slower, faster, jump, slam
    }

    struct Button {
        let press: Press
        let x, y: Double
        /// Drawn size.
        let radius: Double
        /// Size that reacts to a finger.
        let reach: Double
    }

    private struct Touch {
        let startX: Double
        let steers: Bool
        var steer = 0.0
        var swipeX, swipeY, swipeTime: Double
        var hasSwiped = false
    }

    var viewWidth = 1.0
    var buttons: [Button] = []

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
        defer { presses = [] }
        return PlayerInput(
            steer: steer,
            jump: presses.contains(.jump),
            attack: presses.contains(.attack),
            slam: presses.contains(.slam)
        )
    }

    func clearPresses() {
        presses = []
    }

    func releaseAll() {
        touches = [:]
        heldKeys = []
        presses = []
        mouse = (false, false)
    }

    private var steer: Double {
        let keys = (heldKeys.contains(.faster) ? 1.0 : 0) - (heldKeys.contains(.slower) ? 1.0 : 0)
        let thumb = touches.values.filter(\.steers).reduce(0) { $0 + $1.steer }
        return max(-1, min(1, keys + thumb))
    }

    // MARK: Touch

    func touchBegan(_ id: Int, x: Double, y: Double, time: Double) {
        let button = buttons.first { hypot(x - $0.x, y - $0.y) <= $0.reach }
        if let button { presses.insert(button.press) }
        touches[id] = Touch(
            startX: x, steers: button == nil && x < viewWidth * config.steerZone,
            swipeX: x, swipeY: y, swipeTime: time
        )
    }

    /// A quick swipe down dives, also when it starts on a button or on the steering thumb.
    func touchMoved(_ id: Int, x: Double, y: Double, time: Double) {
        guard var touch = touches[id] else { return }
        defer { touches[id] = touch }
        touch.steer = max(-1, min(1, (x - touch.startX) / config.steerRadius))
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
        case .slower, .faster: break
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
}
