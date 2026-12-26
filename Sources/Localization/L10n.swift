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

    static var shop: String { text("shop") }
    static var back: String { text("back") }
    static var wear: String { text("wear") }
    static var worn: String { text("worn") }
    static func gift(_ gems: Int) -> String { String(format: text("gift"), gems) }
    static func giftTaken(_ gems: Int) -> String { String(format: text("gift.taken"), gems) }
    static func remindGift(_ gems: Int) -> String { String(format: text("remind.gift"), gems) }
    static var preview: String { text("preview") }
    static func previewOf(_ item: String) -> String { String(format: text("preview.of"), item) }
    static var owned: String { text("owned") }
    static var noAdsHow: String { text("noads.how") }
    static var restore: String { text("restore") }
    static var restoreDone: String { text("restore.done") }
    static var restoreNone: String { text("restore.none") }
    static var storeOffline: String { text("store.offline") }
    static var storePending: String { text("store.pending") }
    static var storeFailed: String { text("store.failed") }
    static var gemsNote: String { text("gems.note") }
    static var storeTest: String { text("store.test") }
    static var privacy: String { text("privacy") }
    static var gemsDouble: String { text("gems.double") }
    static var gemsDoubled: String { text("gems.doubled") }
    static var reviveTitle: String { text("revive.title") }
    static var reviveHow: String { text("revive.how") }
    static var reviveYes: String { text("revive.yes") }
    static var reviveNo: String { text("revive.no") }
    static var adTest: String { text("ad.test") }
    static var adClose: String { text("ad.close") }

    static var rift: String { text("rift") }
    static var riftOver: String { text("rift.over") }
    static var endRun: String { text("rift.end") }
    static var rowDistance: String { text("row.distance") }
    static var rowKills: String { text("row.kills") }
    static var ultimateReady: String { text("ultimate.ready") }
    static func riftBest(_ metres: Int) -> String { String(format: text("rift.best"), metres) }
    static func depth(_ number: Int) -> String { String(format: text("depth"), number) }
    static func runTag(_ metres: Int, depth: Int) -> String { String(format: text("run.tag"), metres, depth) }
    static func postTag(_ left: Int) -> String { String(format: text("post.tag"), left) }

    static func gems(_ amount: Int) -> String { String(format: text("gems"), amount) }
    static func gemsEarned(_ amount: Int) -> String { String(format: text("gems.earned"), amount) }
    static func gemsMissing(_ amount: Int) -> String { String(format: text("gems.missing"), amount) }
    static func tab(_ name: String) -> String { text("tab.\(name)") }
    static func outfit(_ id: String) -> String { text("outfit.\(id)") }
    static func blade(_ id: String) -> String { text("blade.\(id)") }
    static func product(_ product: ShopProduct) -> String { product.kind == .gems ? gems(product.gems) : text("product.\(product.id)") }
    static func sound(_ isOn: Bool) -> String { text(isOn ? "sound.on" : "sound.off") }
    static var remindTitle: String { text("remind.title") }
    static var remindHow: String { text("remind.how") }
    static var remindYes: String { text("remind.yes") }
    static var remindNo: String { text("remind.no") }
    static var remindBlocked: String { text("remind.blocked") }
    static var remindBlockedHow: String { text("remind.blocked.how") }
    static var remindSettings: String { text("remind.settings") }
    static var remindGems: String { text("remind.gems.title") }
    static var remindGemsHow: String { text("remind.gems.body") }
    static var remindBack: String { text("remind.comeback.title") }
    static var remindBackDone: String { text("remind.comeback.done") }
    static func remindBackHow(_ stage: String) -> String { String(format: text("remind.comeback.body"), stage) }
    static func reminders(_ isOn: Bool) -> String { text(isOn ? "remind.on" : "remind.off") }
    static func stage(_ number: Int) -> String { String(format: text("stage"), number) }
    static func stageName(_ number: Int) -> String { text("stage.\(number)") }
    static func best(_ score: Int) -> String { String(format: text("best"), score) }
    static func stars(_ count: Int) -> String { String(format: text("stars"), count) }

    static func cuts(_ cuts: Int, of all: Int, seconds: Double) -> String {
        let time = seconds.formatted(.number.precision(.fractionLength(1)))
        return String(format: text("cuts"), cuts, all, time)
    }

    static func text(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }
}
