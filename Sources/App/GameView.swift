import SpriteKit
import SwiftUI

struct GameView: UIViewRepresentable {
    func makeUIView(context: Context) -> GameSKView { GameSKView(frame: .zero) }
    func updateUIView(_ uiView: GameSKView, context: Context) {}
}

/// Hosts the scene and passes fingers, keys and mouse buttons on to its `InputRouter`.
final class GameSKView: SKView {
    private var level: TestLevelScene?

    override init(frame: CGRect) {
        super.init(frame: frame)
        ignoresSiblingOrder = true
        isMultipleTouchEnabled = true
        preferredFramesPerSecond = 120
        if GameConfig.standard.input.mouseArrows {
            addGestureRecognizer(UIHoverGestureRecognizer(target: self, action: #selector(mouseHovered)))
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("The game view is created in code") }

    // MARK: Layout

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Before the first turn to landscape the view can be upright for a moment.
        guard bounds.width > bounds.height, bounds.height > 0 else { return }
        let insets = window?.safeAreaInsets ?? safeAreaInsets
        if let level {
            level.arrange(size: bounds.size, insets: insets)
        } else {
            let scene = TestLevelScene(size: bounds.size)
            scene.arrange(size: bounds.size, insets: insets)
            level = scene
            presentScene(scene)
        }
    }

    // MARK: Touch and mouse

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let level else { return }
        for touch in touches {
            if level.menuPress() { continue }
            if touch.type == .indirectPointer {
                updateMouse(touch, event)
            } else {
                let place = position(of: touch.location(in: self))
                level.router.touchBegan(id(touch), x: place.x, y: place.y, time: touch.timestamp)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if touch.type == .indirectPointer {
                updateMouse(touch, event)
            } else {
                let place = position(of: touch.location(in: self))
                level?.router.touchMoved(id(touch), x: place.x, y: place.y, time: touch.timestamp)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }

    private func end(_ touches: Set<UITouch>) {
        for touch in touches {
            if touch.type == .indirectPointer {
                level?.router.mouseChanged(primary: false, secondary: false)
            } else {
                level?.router.touchEnded(id(touch))
            }
        }
    }

    private func updateMouse(_ touch: UITouch, _ event: UIEvent?) {
        // While a button is held, movement arrives here instead of as hovering.
        let place = position(of: touch.location(in: self))
        level?.router.mouseMoved(x: place.x, y: place.y)
        let mask = event?.buttonMask ?? []
        level?.router.mouseChanged(primary: mask.contains(.primary), secondary: mask.contains(.secondary))
    }

    @objc private func mouseHovered(_ hover: UIHoverGestureRecognizer) {
        switch hover.state {
        case .began, .changed:
            let place = position(of: hover.location(in: self))
            level?.router.mouseMoved(x: place.x, y: place.y)
        default:
            level?.router.mouseLeft()
        }
    }

    private func id(_ touch: UITouch) -> Int { ObjectIdentifier(touch).hashValue }

    /// In view units, with y pointing down.
    private func position(of place: CGPoint) -> (x: Double, y: Double) {
        let scale = GameConfig.standard.camera.viewHeight / Double(bounds.height)
        return (Double(place.x) * scale, Double(place.y) * scale)
    }

    // MARK: Keyboard

    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { becomeFirstResponder() }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var unused: Set<UIPress> = []
        for press in presses {
            let code = press.key?.keyCode
            if code == .keyboardR {
                level?.startRun()
            } else if let key = Self.key(code) {
                if key == .jump, level?.menuPress() == true { continue }
                level?.router.keyDown(key)
            } else {
                unused.insert(press)
            }
        }
        if !unused.isEmpty { super.pressesBegan(unused, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        release(presses)
        super.pressesEnded(presses, with: event)
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        release(presses)
        super.pressesCancelled(presses, with: event)
    }

    private func release(_ presses: Set<UIPress>) {
        for press in presses {
            if let key = Self.key(press.key?.keyCode) { level?.router.keyUp(key) }
        }
    }

    private static func key(_ code: UIKeyboardHIDUsage?) -> InputRouter.Key? {
        switch code {
        case .keyboardA, .keyboardLeftArrow: .left
        case .keyboardD, .keyboardRightArrow: .right
        case .keyboardSpacebar: .jump
        case .keyboardS, .keyboardDownArrow: .slam
        default: nil
        }
    }
}
