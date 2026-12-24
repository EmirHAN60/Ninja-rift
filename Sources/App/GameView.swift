import SpriteKit
import SwiftUI

struct GameView: UIViewRepresentable {
    let model: GameModel

    func makeUIView(context: Context) -> GameSKView { GameSKView(model: model) }
    func updateUIView(_ uiView: GameSKView, context: Context) {}
}

/// Hosts the scene and passes fingers, keys and mouse buttons on to its `InputRouter`.
final class GameSKView: SKView {
    private(set) var levelScene: LevelScene?
    private let model: GameModel

    init(model: GameModel) {
        self.model = model
        super.init(frame: .zero)
        model.view = self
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
        if let levelScene {
            levelScene.arrange(size: bounds.size, insets: insets)
        } else {
            present(model.level)
            #if DEBUG
            DemoPilot.openLevel(model)
            #endif
        }
    }

    /// Puts a level on the screen, ready to start.
    func present(_ layout: LevelLayout, isPreview: Bool = false) {
        // The old level goes first, so its pictures and the new ones are never in memory together.
        levelScene = nil
        presentScene(nil)
        let new = LevelScene(level: layout, size: bounds.size, isPreview: isPreview)
        new.wear(model.wallet.wornOutfit, model.wallet.wornBlade)
        new.arrange(size: bounds.size, insets: window?.safeAreaInsets ?? safeAreaInsets)
        new.onFinish = { [weak model] in model?.finish($0) }
        new.onPause = { [weak model] in model?.pause() }
        new.onSound = { [weak model] in model?.play($0) }
        new.onDown = { [weak model] in model?.offerRevive() }
        new.canRevive = { [weak model] in model?.ads.isVideoReady ?? false }
        levelScene = new
        presentScene(new)
    }

    #if DEBUG
    // Lets the UI tests read what the game made of their fingers.
    override var isAccessibilityElement: Bool {
        get { TouchProbe.isOn || super.isAccessibilityElement }
        set { super.isAccessibilityElement = newValue }
    }

    override var accessibilityIdentifier: String? {
        get { TouchProbe.isOn ? "game" : super.accessibilityIdentifier }
        set { super.accessibilityIdentifier = newValue }
    }

    override var accessibilityValue: String? {
        get {
            guard TouchProbe.isOn, let levelScene else { return super.accessibilityValue }
            return levelScene.probe.report(router: levelScene.router, view: self)
        }
        set { super.accessibilityValue = newValue }
    }
    #endif

    // MARK: Touch and mouse

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let levelScene else { return }
        for touch in touches {
            if touch.type == .indirectPointer {
                updateMouse(touch, event)
            } else {
                let place = position(of: touch.location(in: self))
                levelScene.router.touchBegan(id(touch), x: place.x, y: place.y, time: touch.timestamp)
                #if DEBUG
                levelScene.probe.note("began", finger: id(touch), x: place.x, y: place.y, time: touch.timestamp)
                #endif
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if touch.type == .indirectPointer {
                updateMouse(touch, event)
            } else {
                let place = position(of: touch.location(in: self))
                levelScene?.router.touchMoved(id(touch), x: place.x, y: place.y, time: touch.timestamp)
                #if DEBUG
                levelScene?.probe.note("moved", finger: id(touch), x: place.x, y: place.y, time: touch.timestamp)
                #endif
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches) }

    private func end(_ touches: Set<UITouch>) {
        for touch in touches {
            if touch.type == .indirectPointer {
                levelScene?.router.mouseChanged(primary: false, secondary: false)
            } else {
                levelScene?.router.touchEnded(id(touch))
                #if DEBUG
                let place = position(of: touch.location(in: self))
                levelScene?.probe.note("ended", finger: id(touch), x: place.x, y: place.y, time: touch.timestamp)
                #endif
            }
        }
    }

    private func updateMouse(_ touch: UITouch, _ event: UIEvent?) {
        // While a button is held, movement arrives here instead of as hovering.
        let place = position(of: touch.location(in: self))
        levelScene?.router.mouseMoved(x: place.x, y: place.y)
        let mask = event?.buttonMask ?? []
        levelScene?.router.mouseChanged(primary: mask.contains(.primary), secondary: mask.contains(.secondary))
    }

    @objc private func mouseHovered(_ hover: UIHoverGestureRecognizer) {
        switch hover.state {
        case .began, .changed:
            let place = position(of: hover.location(in: self))
            levelScene?.router.mouseMoved(x: place.x, y: place.y)
        default:
            levelScene?.router.mouseLeft()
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
        #if DEBUG
        if TouchProbe.isCoarse { contentScaleFactor = 1 }
        #endif
        if window != nil { becomeFirstResponder() }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var unused: Set<UIPress> = []
        for press in presses {
            let code = press.key?.keyCode
            if code == .keyboardR, model.screen == nil || model.screen == .pause || model.screen == .result {
                model.restart()
            } else if code == .keyboardEscape || code == .keyboardP {
                switch model.screen {
                case .pause: model.resume()
                case .shop: model.showMenu()
                default: model.pause()
                }
            } else if model.screen != nil {
                if code == .keyboardSpacebar || code == .keyboardReturnOrEnter { model.pressMain() }
            } else if let key = Self.key(code) {
                levelScene?.router.keyDown(key)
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
            if let key = Self.key(press.key?.keyCode) { levelScene?.router.keyUp(key) }
        }
    }

    private static func key(_ code: UIKeyboardHIDUsage?) -> InputRouter.Key? {
        switch code {
        case .keyboardA, .keyboardLeftArrow: .left
        case .keyboardD, .keyboardRightArrow: .right
        case .keyboardSpacebar: .jump
        case .keyboardS, .keyboardDownArrow: .slam
        case .keyboardE: .ultimate
        default: nil
        }
    }
}
