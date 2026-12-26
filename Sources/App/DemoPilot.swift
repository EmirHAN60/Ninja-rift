#if DEBUG
import Foundation

/// Plays the level by itself up to a chosen moment and then holds still, for screenshots in the simulator:
/// `-level stage1 -demoUntil slide` with one of the moments below, or `-demoUntil finish`.
/// `-from 5110,380` starts at another place of the level.
final class DemoPilot {
    private enum Moment: String {
        case attack, slide, bounce, slam, blade, slit, curl, step, enemy, cut, ink, climb, pillars, edge, fall, last, finish
        /// Beside a guard of a later stage
        case look, torn, arrow, hit, pause
        /// In the Oni's stage
        case sweep, sweepHit, leap, wave, waves, open, roar
        /// Out of hearts beside the first guard of a stage
        case down
        /// In the combat test
        case second, third, fourth, warning, strike, dash, combo, chain
        /// In Endless mode: several guards, a climb, a cut from the wall, a guard post and its open screen,
        /// the blade gathering light, the big cut, the numbers and the end
        case crowd, ascent, wallCut, post, opened, gather, storm, numbers, over
        /// Endless mode further on: a hit on plates, a veteran, the warning of a charge, a guard in the air, and later lights
        case armor, veteran, charge, leaping, moon, jade
        /// In the chain test, before the first press
        case ready
    }

    private let moment = UserDefaults.standard.string(forKey: "demoUntil").flatMap(Moment.init)
    private var isDone = false
    private var done: Set<String> = []
    private var frame = 0
    private var marks: [String: Int] = [:]
    private var lastCut = 0
    private var nextPress = 0

    var isActive: Bool { moment != nil }
    var wantsRevive: Bool { moment == .down }
    var endsInPause: Bool { moment == .pause && isDone }

    /// Remembers when something happened first. One frame can hold several steps, so the scene reports every event.
    func note(_ event: PlayerEvent) {
        if event.kind == .enemyCut { lastCut = frame }
        if marks[event.kind.rawValue] == nil { marks[event.kind.rawValue] = frame }
    }

    /// Opens the level that `-level` names, instead of the menu.
    @MainActor
    static func openLevel(_ model: GameModel) {
        if UserDefaults.standard.string(forKey: "shop") != nil {
            model.openShop()
            // `-try azure` previews a blade.
            if let blade = UserDefaults.standard.string(forKey: "try") { model.preview([.blade: blade]) }
            return
        }
        if UserDefaults.standard.bool(forKey: "askReminders") {
            model.showReminderQuestion()
            return
        }
        let levels = ["chain": LevelLayout.chainTest, "combat": .combatTest, "rift": .rift]
        guard let name = UserDefaults.standard.string(forKey: "level") else { return }
        guard var level = levels[name] ?? LevelLayout.stages.first(where: { "stage\($0.stage?.number ?? 0)" == name }) else { return }
        if let from = UserDefaults.standard.string(forKey: "from")?.split(separator: ",").compactMap({ Double($0) }), from.count == 2 {
            level.start = LevelLayout.Spot(x: from[0], y: from[1])
        }
        model.open(level)
    }

    /// Runs the whole way to the moment within one frame.
    func play(_ player: PlayerController, advance: (PlayerInput) -> Void) {
        guard !isDone, let moment else { return }
        isDone = true
        while frame < 60 * 240, !hasReached(moment, player) {
            advance(input(for: player, moment))
            frame += 1
        }
    }

    private func input(for player: PlayerController, _ moment: Moment) -> PlayerInput {
        var input = PlayerInput(steer: 1)
        let level = player.level
        if [.look, .torn, .arrow, .hit, .down].contains(moment) { return guardInput(for: player, moment) }
        if let oni = player.oni { return oniInput(for: player, oni) }
        if level.isEndless {
            // Up to the first guard, and then no resistance.
            let isMet = player.enemies.contains { $0.phase == .standing && abs($0.x - player.x) < 60 }
            return moment == .over ? PlayerInput(steer: isMet ? 0 : 0.6) : runInput(for: player, frame)
        }
        if level.returnAfter != nil { return combatInput(for: player, moment) }
        guard let target = level.target else { return PlayerInput() }
        if player.x > target.x - 60, once("attack") { input.attack = true }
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

    /// Runs on, jumps where it has to, climbs, and attacks whoever is near.
    func runInput(for player: PlayerController, _ frame: Int) -> PlayerInput {
        if player.movement == .wallSlide { return PlayerInput(jump: true) }
        let standing = player.enemies.filter { $0.phase == .standing }
        func far(_ enemy: Enemy) -> Double { hypot(enemy.x - player.x, 2 * (enemy.y - player.y)) }
        let next = standing.filter { abs($0.x - player.x) < 330 && abs($0.y - player.y) < 160 }.min { far($0) < far($1) }
        if player.movement == .wallBounce { return PlayerInput(attack: next != nil && mayPress(frame)) }
        var input = PlayerInput(steer: 1)
        if let next {
            let ahead = next.x - player.x, up = next.y - player.y
            input.steer = abs(ahead) < 20 ? 0 : ahead > 0 ? 1 : -1
            input.jump = player.movement == .run && up > 60 && abs(ahead) < 150
            if abs(ahead) < 215, up < 140, up < 30 || player.movement != .run { input.attack = mayPress(frame) }
        } else if let hidden = player.enemies.first(where: {
            $0.isPost && $0.phase != .cut && $0.phase != .standing && abs($0.x - player.x) < 260 && abs($0.y - player.y) < 130
        }) {
            // Makes room for a guard that is about to step out.
            input.steer = abs(hidden.x - player.x) < 140 ? (frame % 300 < 150 ? -1 : 1) : 0
        }
        if player.movement == .run {
            let way: Double = input.steer < 0 ? -1 : 1, edge = player.x + way * 34
            let hasWall = player.level.solids.contains {
                guard $0.bottom < player.y + 40, $0.top > player.y + 20 else { return false }
                let gap = way > 0 ? $0.left - player.x : player.x - $0.right
                return gap >= 12 && gap < 40
            }
            if hasWall || player.level.ink.contains(where: { edge > $0.left && edge < $0.right }) { input.jump = true }
        }
        input.ultimate = standing.count >= 3
        return input
    }

    private func mayPress(_ frame: Int) -> Bool {
        guard frame >= nextPress else { return false }
        nextPress = frame + 16
        return true
    }

    /// Leaves the marked places, jumps over waves and attacks while the Oni stands open.
    private func oniInput(for player: PlayerController, _ oni: Enemy) -> PlayerInput {
        if oni.phase == .cut { return PlayerInput(steer: 1) }
        guard oni.phase == .standing else { return PlayerInput(steer: player.x < 440 ? 1 : 0) }
        let way: Double = oni.x > player.x ? 1 : -1, far = abs(oni.x - player.x)
        var input = PlayerInput()
        input.jump = player.isGrounded && player.waves.contains { (player.x - $0.x) * $0.way > 0 && abs(player.x - $0.x) < 75 }
        switch oni.move {
        case .open:
            input.steer = way
            input.attack = far < 225 && frame % 12 == 0
        case .windup, .air:
            if oni.attack == .sweep, far < 150 { input.steer = -way }
            let side = player.x - oni.leapTo
            if oni.attack == .leap, abs(side) < 110 { input.steer = player.x < 130 ? 1 : player.x > 830 ? -1 : side < 0 ? -1 : 1 }
        case .rest:
            input.steer = far < 150 ? -way : far > 230 ? way : 0
        case .strike, .roar, .crouch, .rush:
            break
        }
        return input
    }

    /// Walks until a guard stands near, then waits for its attack or tears its shield.
    private func guardInput(for player: PlayerController, _ moment: Moment) -> PlayerInput {
        let next = player.enemies.first { $0.phase == .standing && $0.x > player.x }
        guard let next, next.x - player.x < (moment == .arrow ? 260 : 110) else { return PlayerInput(steer: 0.6) }
        return PlayerInput(attack: moment == .torn && frame % 20 == 0)
    }

    /// Slashes on the spot, waits beside the first guard, or fights its way from guard to guard.
    private func combatInput(for player: PlayerController, _ moment: Moment) -> PlayerInput {
        switch moment {
        case .second, .third, .fourth:
            return PlayerInput(attack: frame % 6 == 0)
        case .warning, .strike:
            return PlayerInput(steer: player.x < 432 ? 1 : 0)
        default:
            break
        }
        var input = PlayerInput(steer: 1)
        let next = player.enemies.first { $0.phase != .cut }
        // Waits in front of a guard that has not come out yet.
        if let next, next.phase != .standing, next.x - player.x < 170, abs(next.y - player.y) < 1 { input.steer = 0 }
        if let next, next.phase == .standing, next.x - player.x < 190, abs(next.y - player.y) < 60 { input.attack = player.action == .none }
        if player.isGrounded {
            let jumpsFrom = [640.0, 915, 1615]
            input.jump = jumpsFrom.contains { player.x > $0 && player.x < $0 + 30 }
        }
        if player.movement == .wallSlide { input.jump = true }
        return input
    }

    private func isAtEdge(_ player: PlayerController) -> Bool {
        player.level.solids.contains {
            $0.right - $0.left > 60 && $0.top == player.y && player.x > $0.right - 20 && player.x < $0.right + 13
        }
    }

    private func once(_ name: String) -> Bool { done.insert(name).inserted }

    private func isNear(_ player: PlayerController, _ fits: (Enemy) -> Bool) -> Bool {
        player.enemies.contains { $0.phase == .standing && abs($0.x - player.x) < 260 && fits($0) }
    }

    /// Four seconds after a light has begun, so it is all there.
    private func hasLight(_ theme: Int, _ player: PlayerController) -> Bool {
        guard player.theme >= theme else { return false }
        if marks["light"] == nil { marks["light"] = frame }
        return frame > (marks["light"] ?? frame) + 240
    }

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
        case .fall: since(.returned, 30)
        case .look: since(.enemyWarned, 12)
        case .torn: since(.shieldTorn, 10)
        case .arrow: since(.enemyStruck, 14)
        case .hit: since(.wasHit, 3)
        case .pause: frame > 40
        case .down: player.isDown
        case .sweep: player.oni.map { $0.move == .windup && $0.attack == .sweep && $0.moveTime > 0.4 } ?? false
        case .sweepHit: player.oni.map { $0.move == .strike && $0.attack == .sweep && $0.moveTime > 0.05 } ?? false
        case .leap: player.oni.map { $0.move == .air && $0.moveTime > 0.3 } ?? false
        case .wave: player.oni.map { $0.move == .windup && $0.attack == .wave && $0.moveTime > 0.4 } ?? false
        case .waves: player.waves.count == 2 && abs(player.waves[0].x - player.waves[1].x) > 200
        case .open: player.oni.map { $0.move == .open && $0.taken == 1 } ?? false
        case .roar: player.oni.map { $0.move == .roar && $0.moveTime > 0.2 } ?? false
        case .last: player.enemies[8].phase == .standing && player.x > 10270
        case .finish: player.canRestart
        case .second: player.slash == 1 && player.attackTime > 0.1
        case .third: player.slash == 2 && player.attackTime > 0.1
        case .fourth: player.slash == 3 && player.attackTime > 0.14
        case .warning: since(.enemyWarned, 12)
        case .strike: since(.enemyStruck, 1)
        case .dash: since(.dashed, 5)
        case .combo: player.combo >= 3
        case .ready: frame > 40
        case .crowd: player.enemies.filter { $0.phase == .standing }.count >= 3
        case .ascent: player.movement == .wallBounce && player.wallJumps >= 3
        case .wallCut: since(.wallCut, 4)
        case .post: player.sections.contains { $0.door != nil && player.x > $0.x + 500 }
        case .opened: since(.postOpened, 9)
        case .gather: player.ultimate.map { $0 > 0.12 } ?? false
        case .storm: player.ultimate.map { $0 > player.config.ultimate.windup + 0.08 } ?? false
        case .numbers: player.combo >= 4 && frame == lastCut + 8 && player.ultimate == nil
        case .armor: since(.armorHit, 4)
        case .veteran: isNear(player) { player.config.plates(of: $0) > 1 && $0.move == .rest }
        case .charge: isNear(player) { $0.move == .windup && $0.isRushing && $0.moveTime > 0.35 }
        case .leaping: isNear(player) { $0.isLeaping && $0.move == .air && $0.moveTime > 0.2 }
        case .moon, .jade: hasLight(moment == .moon ? 1 : 2, player)
        case .over: player.isOver && since(.riftEnded, 60)
        case .chain: player.enemies.filter { $0.phase == .cut }.count >= 3 && player.movement == .dash
        }
    }
}
#endif
