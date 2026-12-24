#if DEBUG
import Foundation

/// Plays the level by itself up to a chosen moment and then holds still, for screenshots in the simulator:
/// `-demoUntil slide` with one of the moments below, or `-demoUntil finish`.
final class DemoPilot {
    private enum Moment: String {
        case attack, slide, bounce, slam, blade, slit, curl, step, enemy, cut, finish
    }

    private let moment = UserDefaults.standard.string(forKey: "demoUntil").flatMap(Moment.init)
    private var isDone = false
    private var done: Set<String> = []
    private var frame = 0
    private var marks: [String: Int] = [:]

    var isActive: Bool { moment != nil }

    /// Runs the whole way to the moment within one frame.
    func play(_ player: PlayerController, start: () -> Void, advance: (PlayerInput) -> Void) {
        guard !isDone, let moment else { return }
        isDone = true
        start()
        while frame < 60 * 30, !hasReached(moment, player) {
            advance(input(for: player))
            for event in player.events where marks[event.kind.rawValue] == nil { marks[event.kind.rawValue] = frame }
            frame += 1
        }
    }

    private func input(for player: PlayerController) -> PlayerInput {
        var input = PlayerInput(steer: 1)
        let level = player.level
        if player.x > level.target.x - 60, once("attack") { input.attack = true }
        if player.isGrounded, player.y == 0, player.x > 1320 { input.jump = true }
        if player.movement == .wallSlide { input.jump = true }
        if player.isGrounded, player.y == 400, player.x > 1500, once("hop") { input.jump = true }
        if done.contains("hop"), player.y > 490, once("slam") { input.slam = true }
        if player.enemy == .standing, player.x > level.enemy.x - 75, once("strike") { input.attack = true }
        return input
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
        case .finish: player.canRestart
        }
    }
}
#endif
