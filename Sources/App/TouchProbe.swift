#if DEBUG
import UIKit

/// Debug builds only: writes down what the game made of the fingers, for `UITests`. Start the app with `-probe YES`.
final class TouchProbe {
    static let isOn = UserDefaults.standard.bool(forKey: "probe")
    private var lines: [[String: Any]] = []
    private var tick = 0

    /// One line for every event, and one every tenth of a second in between.
    func note(_ player: PlayerController, steer: Double, fingers: Int) {
        guard Self.isOn, lines.count < 600 else { return }
        tick += 1
        let kinds: [(name: String, side: Double, x: Double)] = player.events.map { ($0.kind.rawValue, $0.side, $0.x) }
        for event in kinds.isEmpty && tick % 12 == 0 ? [("", 0, player.x)] : kinds {
            lines.append([
                "event": event.name, "side": event.side, "at": event.x,
                "tick": tick, "x": player.x, "y": player.y, "facing": player.facing, "steer": steer, "fingers": fingers
            ])
        }
    }

    /// The places of the buttons in points of the view, the safe area, and everything noted so far.
    @MainActor
    func report(router: InputRouter, view: UIView) -> String {
        let scale = Double(view.bounds.height) / GameConfig.standard.camera.viewHeight
        let safe = view.window?.safeAreaInsets ?? .zero
        let buttons = router.buttons.map { button -> [String: Any] in
            ["press": "\(button.press)", "x": button.x * scale, "y": button.y * scale,
             "radius": button.radius * scale, "reach": button.reach * scale]
        }
        let report: [String: Any] = [
            "width": Double(view.bounds.width), "height": Double(view.bounds.height),
            "safe": [safe.top, safe.left, safe.bottom, safe.right].map { Double($0) },
            "orientation": view.window?.windowScene?.interfaceOrientation.rawValue ?? 0,
            "buttons": buttons, "lines": lines
        ]
        let data = try? JSONSerialization.data(withJSONObject: report)
        return data.map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
#endif
