#if DEBUG
import UIKit

/// Debug builds only: writes down what the game made of the fingers, for `UITests`. Start the app with `-probe YES`.
/// `-coarse YES` draws fewer pixels, because the simulator on a rented Mac draws only a few pictures a second.
final class TouchProbe {
    static let isOn = UserDefaults.standard.bool(forKey: "probe")
    static let isCoarse = UserDefaults.standard.bool(forKey: "coarse")
    private var lines: [[String: Any]] = []
    private var tick = 0
    /// What iOS delivered, one line for every touch that began, turned or ended.
    private(set) var touches: [String] = []

    /// Writes down how long the app took from its start to the first picture, so screenshots can wait for it.
    @MainActor
    static func noteFirstFrame() {
        guard !hasShown else { return }
        hasShown = true
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, 4, &info, &size, nil, 0) == 0 else { return }
        let start = info.kp_proc.p_starttime
        let seconds = Date().timeIntervalSince1970 - Double(start.tv_sec) - Double(start.tv_usec) / 1_000_000
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("first-frame.txt")
        try? String(format: "%.2f", seconds).write(to: file, atomically: true, encoding: .utf8)
    }
    @MainActor private static var hasShown = false

    /// A new run starts a new page.
    func clear() {
        lines = []
        touches = []
    }

    func note(_ what: String, finger: Int, x: Double, y: Double, time: Double) {
        guard Self.isOn, touches.count < 400 else { return }
        touches.append("\(what)\(finger % 1000) \(Int(x)),\(Int(y)) \(String(format: "%.3f", time.truncatingRemainder(dividingBy: 100)))")
    }

    /// One line for every event, and one every tenth of a second in between.
    func note(_ player: PlayerController, steer: Double, fingers: Int) {
        guard Self.isOn else { return }
        tick += 1
        guard lines.count < 900 else { return }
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
            "tick": tick, "buttons": buttons, "lines": lines, "touches": touches
        ]
        let data = try? JSONSerialization.data(withJSONObject: report)
        return data.map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
#endif
