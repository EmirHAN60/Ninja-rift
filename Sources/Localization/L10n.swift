import Foundation

/// Every text the player sees. The words are in Resources/Localizable.xcstrings.
enum L10n {
    static var title: String { text("title") }
    static var goal: String { text("goal") }
    static var hits: String { text("hits") }
    static var signDash: String { text("sign.dash") }
    static var signAttack: String { text("sign.attack") }
    static var signAttackHow: String { text("sign.attack.how") }
    static var signWalls: String { text("sign.walls") }
    static var signWallsHow: String { text("sign.walls.how") }
    static var signSlam: String { text("sign.slam") }
    static var signSlamHow: String { text("sign.slam.how") }
    static var signInk: String { text("sign.ink") }
    static var done: String { text("done") }
    static var again: String { text("again") }
    static var signSpear: String { text("sign.spear") }
    static var signSpearHow: String { text("sign.spear.how") }
    static var signArcher: String { text("sign.archer") }
    static var signArcherHow: String { text("sign.archer.how") }
    static var signShield: String { text("sign.shield") }
    static var signShieldHow: String { text("sign.shield.how") }
    static var play: String { text("play") }
    static var resumeGame: String { text("continue") }
    static var resume: String { text("resume") }
    static var restart: String { text("restart") }
    static var menu: String { text("menu") }
    static var next: String { text("next") }
    static var paused: String { text("paused") }
    static var locked: String { text("locked") }
    static var practice: String { text("practice") }
    static var practiceChain: String { text("practice.chain") }
    static var practiceCombat: String { text("practice.combat") }
    static var practiceOni: String { text("practice.oni") }
    static var signOni: String { text("sign.oni") }
    static var signOniHow: String { text("sign.oni.how") }
    static var allDone: String { text("all.done") }
    static var newBest: String { text("new.best") }
    static var rowPoints: String { text("row.points") }
    static var rowTime: String { text("row.time") }
    static var rowUnhurt: String { text("row.unhurt") }
    static var rowFalls: String { text("row.falls") }
    static var rowScore: String { text("row.score") }

    static func sound(_ isOn: Bool) -> String { text(isOn ? "sound.on" : "sound.off") }
    static func stage(_ number: Int) -> String { String(format: text("stage"), number) }
    static func stageName(_ number: Int) -> String { text("stage.\(number)") }
    static func best(_ score: Int) -> String { String(format: text("best"), score) }
    static func stars(_ count: Int) -> String { String(format: text("stars"), count) }

    static func cuts(_ cuts: Int, of all: Int, seconds: Double) -> String {
        let time = seconds.formatted(.number.precision(.fractionLength(1)))
        return String(format: text("cuts"), cuts, all, time)
    }

    private static func text(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }
}
