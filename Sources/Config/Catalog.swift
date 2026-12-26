import UIKit

/// What the ninja wears. `OUTFITS` in Web/index.html holds the same items. Clothes change only the picture, never the rules.
struct Outfit: Identifiable {
    /// What sits on the hood.
    enum Crest {
        case none, topknot, ears, moon
    }

    let id: String
    /// In gems. Free items are owned from the start.
    let price: Int
    let body, tunic, cloak, fold, mask, rim: UIColor
    let crest: Crest

    static let all = [
        Outfit(
            id: "ink", price: 0, body: Theme.ink, tunic: Theme.tunic, cloak: Theme.cloak, fold: Theme.cloakFold,
            mask: Theme.torn, rim: Theme.torn, crest: .none
        ),
        Outfit(
            id: "crimson", price: 300, body: UIColor(hex: 0x7A1A20), tunic: UIColor(hex: 0x241C28), cloak: UIColor(hex: 0x241C28),
            fold: UIColor(hex: 0x5A5266), mask: Theme.torn, rim: Theme.torn, crest: .topknot
        ),
        Outfit(
            id: "white", price: 450, body: UIColor(hex: 0xF7F2E8), tunic: UIColor(hex: 0xA9B8D0), cloak: UIColor(hex: 0xDCE5F2),
            fold: UIColor(hex: 0x8FA3C2), mask: Theme.red, rim: Theme.ink, crest: .ears
        ),
        Outfit(
            id: "gold", price: 700, body: UIColor(hex: 0x2A2016), tunic: Theme.gold, cloak: Theme.gold,
            fold: UIColor(hex: 0xA06C18), mask: UIColor(hex: 0xFFE9B0), rim: Theme.torn, crest: .moon
        )
    ]
}

/// The sword with its slash and afterimages. `BLADES` in Web/index.html holds the same items.
struct Blade: Identifiable {
    /// What flies off a slash.
    enum Spark {
        case none, petal, bolt, glint
    }

    let id: String
    let price: Int
    /// The slash: its dark edge, its light, its color, and the color of the fourth one.
    let edge, light, streak, last: UIColor
    let steel, grip: UIColor
    /// Without a color, afterimages take the one of the stage.
    let ghost: UIColor?
    let spark: Spark

    static let all = [
        Blade(
            id: "crimson", price: 0, edge: Theme.ink, light: Theme.torn, streak: Theme.red, last: Theme.gold,
            steel: Theme.blade, grip: Theme.gold, ghost: nil, spark: .none
        ),
        Blade(
            id: "sakura", price: 250, edge: UIColor(hex: 0x6E2145), light: UIColor(hex: 0xFFF3F7), streak: UIColor(hex: 0xEE7FA8),
            last: UIColor(hex: 0xD63E78), steel: UIColor(hex: 0xFFE3EE), grip: UIColor(hex: 0xB03A68), ghost: UIColor(hex: 0xA8436C), spark: .petal
        ),
        Blade(
            id: "azure", price: 400, edge: UIColor(hex: 0x122A52), light: UIColor(hex: 0xF2FBFF), streak: UIColor(hex: 0x3F9FE6),
            last: UIColor(hex: 0x2A62D0), steel: UIColor(hex: 0xD3EFFF), grip: UIColor(hex: 0x2A62D0), ghost: UIColor(hex: 0x1F5FAE), spark: .bolt
        ),
        Blade(
            id: "gold", price: 600, edge: UIColor(hex: 0x4D3206), light: UIColor(hex: 0xFFF8DC), streak: Theme.gold,
            last: UIColor(hex: 0xF7D25A), steel: UIColor(hex: 0xFFE9A8), grip: UIColor(hex: 0x8A5A12), ghost: UIColor(hex: 0x8A5F12), spark: .glint
        )
    ]
}

/// What is sold for real money. The App Store decides the price; `examplePrice` shows only in the pretend store of debug builds.
struct ShopProduct: Identifiable {
    enum Kind {
        case bundle, removeAds, gems
    }

    let id: String
    let kind: Kind
    let examplePrice: String
    var outfit: String?
    var blade: String?
    var gems = 0
    var removesAds = false

    /// Everything but gem packs is bought once and can be restored.
    var isConsumable: Bool { kind == .gems }

    static let all = [
        ShopProduct(id: "starter", kind: .bundle, examplePrice: "$4.99", outfit: "crimson", blade: "sakura", gems: 500, removesAds: true),
        ShopProduct(id: "golden", kind: .bundle, examplePrice: "$7.99", outfit: "gold", blade: "gold", gems: 1000),
        ShopProduct(id: "noads", kind: .removeAds, examplePrice: "$2.99", removesAds: true),
        ShopProduct(id: "gems500", kind: .gems, examplePrice: "$1.99", gems: 500),
        ShopProduct(id: "gems1200", kind: .gems, examplePrice: "$3.99", gems: 1200),
        ShopProduct(id: "gems3000", kind: .gems, examplePrice: "$7.99", gems: 3000)
    ]
}

/// Gems for a cleared stage. `REWARD` in Web/index.html holds the same numbers.
enum GemReward {
    /// For the first clear of each stage.
    static let first = [60, 70, 80, 100, 150]
    /// For every star that is new.
    static let star = 20
    /// For any later clear.
    static let again = 10
    /// The gift in the main menu, once a day.
    static let daily = 20
}

/// Ads between stages: at least this many cleared stages and seconds after the last ad or the start of the app.
struct AdPace {
    static let clears = 2
    static let seconds = 180.0

    private var clearsSince = 0
    private var last: Double

    init(now: Double) { last = now }

    mutating func stageCleared() { clearsSince += 1 }

    /// Counts for every ad, also for videos the player chose.
    mutating func adShown(at now: Double) {
        clearsSince = 0
        last = now
    }

    func isDue(at now: Double) -> Bool { clearsSince >= Self.clears && now - last >= Self.seconds }
}
