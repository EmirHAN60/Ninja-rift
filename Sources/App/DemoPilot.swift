#if DEBUG
import Foundation

/// Plays the level by itself up to a chosen moment and then holds still, for screenshots in the simulator:
/// `-demoUntil slide` with one of the moments below, or `-demoUntil finish`.
final class DemoPilot {
    private enum Moment: String {
        case attack, slide, bounce, slam, blade, slit, curl, step, enemy, cut, ink, climb, pillars, edge, fall, oni, finish
    }

    private let moment = UserDefaults.standard.string(forKey: "demoUntil").flatMap(Moment.init)
    private var isDone = false
    private var done: Set<String> = []
    private var frame = 0
    private var marks: [String: Int] = [:]

    var isActive: Bool { moment != nil }

    /// Remembers when something happened first. One frame can hold several steps, so the scene reports every event.
    func note(_ event: PlayerEvent) {
        if marks[event.kind.rawValue] == nil { marks[event.kind.rawValue] = frame }
    }

    /// Runs the whole way to the moment within one frame.
    func play(_ player: PlayerController, start: () -> Void, advance: (PlayerInput) -> Void) {
        guard !isDone, let moment else { return }
        isDone = true
        start()
        while frame < 60 * 120, !hasReached(moment, player) {
            advance(input(for: player, moment))
            frame += 1
        }
    }

    private func input(for player: PlayerController, _ moment: Moment) -> PlayerInput {
        var input = PlayerInput(steer: 1)
        let level = player.level
        if player.x > level.target.x - 60, once("attack") { input.attack = true }
        if player.isGrounded, isAtEdge(player) { input.jump = true }
        // For a picture of a fall, one jump is left out.
        if moment == .fall, player.falls == 0, player.x > 7440, player.x < 7640 { input.jump = false }
        if player.movement == .wallSlide { input.jump = true }
        if player.isGrounded, player.y == 400, player.x > 1500, once("hop") { input.jump = true }
        if done.contains("hop"), player.y > 490, once("slam") { input.slam = true }
        let isClose = player.enemies.contains { $0.phase == .standing && $0.x > player.x && $0.x - player.x < 75 }
        if isClose, player.action == .none { input.attack = true }
        return input
    }

    private func isAtEdge(_ player: PlayerController) -> Bool {
        player.level.solids.contains {
            $0.right - $0.left > 60 && $0.top == player.y && player.x > $0.right - 20 && player.x < $0.right + 13
        }
    }

    private func once(_ name: String) -> Bool { done.insert(name).inserted }

    private func hasReached(_ moment: Moment, _ player: PlayerController) -> Bool {
        func since(_ kind: PlayerEvent.Kind, _ frames: Int) -> Bool {
            marks[kind.rawValue].map { frame >= $0 + frames } ?? false
        }
        return switch moment {
        case .attack: since(.targetCut, 3)
        case .slide: player.movement == .wallSlide && player.wallJumps == 1
        case .bounce: player.movement == .wallBounce && player.wallJumps == 2 && player.vy < 480
        case .slam: since(.slamLanded, 6)
        case .blade: since(.bladeShown, 13)
        case .slit: since(.slitOpened, 9)
        case .curl: since(.paperCurled, 11)
        case .step: since(.enemyStepped, 9)
        case .enemy: since(.enemyReady, 4)
        case .cut: since(.enemyCut, 8)
        case .ink: player.x > 2550
        case .climb: player.x > 4710 && player.wallJumps > 8
        case .pillars: player.x > 6240
        case .edge: player.enemies[4].phase == .standing && player.x > 7230
        case .fall: since(.returned, 10)
        case .oni: player.enemies.last?.phase == .standing && player.x > 10270
        case .finish: player.canRestart
        }
    }
}
#endif
