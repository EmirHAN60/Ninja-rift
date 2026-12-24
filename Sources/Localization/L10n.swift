import Foundation

/// Every text the player sees. The words are in Resources/Localizable.xcstrings.
enum L10n {
    static var title: String { text("title") }
    static var goal: String { text("goal") }
    static var goalCombat: String { text("goal.combat") }
    static var goalChain: String { text("goal.chain") }
    static var hits: String { text("hits") }
    static var signDash: String { text("sign.dash") }
    static var start: String { text("start") }
    static var signAttack: String { text("sign.attack") }
    static var signAttackHow: String { text("sign.attack.how") }
    static var signWalls: String { text("sign.walls") }
    static var signWallsHow: String { text("sign.walls.how") }
    static var signSlam: String { text("sign.slam") }
    static var signSlamHow: String { text("sign.slam.how") }
    static var signInk: String { text("sign.ink") }
    static var done: String { text("done") }
    static var again: String { text("again") }

    static func result(cuts: Int, skipped: Int, falls: Int, seconds: Double) -> String {
        let time = seconds.formatted(.number.precision(.fractionLength(1)))
        return String(format: text("result"), cuts, cuts + skipped, skipped, falls, time)
    }

    private static func text(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }
}
