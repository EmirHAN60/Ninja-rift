import Foundation

/// Gems, items and what is worn. It stays on this device and needs no connection.
struct Wallet: Codable, Equatable {
    enum Slot: String {
        case outfit, blade
    }

    private(set) var gems = 0
    /// Items bought with gems, as `outfit.white`.
    private(set) var bought: Set<String> = []
    /// Bundles and Remove Ads, as the App Store last reported them.
    private(set) var owned: Set<String> = []
    private(set) var outfit = Outfit.all[0].id
    private(set) var blade = Blade.all[0].id
    /// The stars that already paid gems, by stage.
    private(set) var paidStars: [Int: Int] = [:]
    /// Purchases whose gems have arrived, so none pays twice.
    private(set) var delivered: [UInt64] = []
    /// The day of the last daily gift, as `2027-03-01`. Optional, because older saves do not have it.
    private(set) var giftDay: String?

    var wornOutfit: Outfit { Outfit.all.first { $0.id == outfit } ?? Outfit.all[0] }
    var wornBlade: Blade { Blade.all.first { $0.id == blade } ?? Blade.all[0] }
    var hasNoAds: Bool { ShopProduct.all.contains { $0.removesAds && owned.contains($0.id) } }

    func worn(_ slot: Slot) -> String { slot == .outfit ? outfit : blade }

    private static func price(_ slot: Slot, _ id: String) -> Int? {
        slot == .outfit ? Outfit.all.first { $0.id == id }?.price : Blade.all.first { $0.id == id }?.price
    }

    /// An item is free, bought with gems, or part of a bundle that was bought.
    func has(_ slot: Slot, _ id: String) -> Bool {
        guard let price = Self.price(slot, id) else { return false }
        return price == 0 || bought.contains("\(slot.rawValue).\(id)")
            || ShopProduct.all.contains { owned.contains($0.id) && (slot == .outfit ? $0.outfit : $0.blade) == id }
    }

    /// Buys the item with gems if it is new, and puts it on. Returns whether there were enough gems.
    mutating func take(_ slot: Slot, _ id: String) -> Bool {
        guard let price = Self.price(slot, id) else { return false }
        if !has(slot, id) {
            guard gems >= price else { return false }
            gems -= price
            bought.insert("\(slot.rawValue).\(id)")
        }
        wear(slot, id)
        return true
    }

    private mutating func wear(_ slot: Slot, _ id: String) {
        guard has(slot, id) else { return }
        if slot == .outfit { outfit = id } else { blade = id }
    }

    /// The gems for a cleared stage. A replay pays only for stars that are new.
    mutating func reward(stage: Int, stars: Int) -> Int {
        guard GemReward.first.indices.contains(stage - 1) else { return 0 }
        let before = paidStars[stage]
        let amount = (before == nil ? GemReward.first[stage - 1] : GemReward.again) + GemReward.star * max(0, stars - (before ?? 0))
        paidStars[stage] = max(stars, before ?? 0)
        gems += amount
        return amount
    }

    // MARK: The daily gift

    private static func day(_ date: Date, _ zone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Once for each day of the calendar, never twice when the clock is set back. Days that were missed are gone.
    func hasGift(at now: Date = .now, in zone: TimeZone = .current) -> Bool {
        Self.day(now, zone) > giftDay ?? ""
    }

    /// Returns the gems, or 0 when today's gift was already taken.
    mutating func takeGift(at now: Date = .now, in zone: TimeZone = .current) -> Int {
        guard hasGift(at: now, in: zone) else { return 0 }
        giftDay = Self.day(now, zone)
        gems += GemReward.daily
        return GemReward.daily
    }

    mutating func add(_ amount: Int) { gems += max(0, amount) }

    /// Hands out what a purchase contains, once for each transaction.
    mutating func deliver(_ product: ShopProduct, transaction: UInt64, withGems: Bool = true) {
        if !product.isConsumable { owned.insert(product.id) }
        guard !delivered.contains(transaction) else { return }
        delivered = Array(delivered.suffix(99)) + [transaction]
        if withGems { gems += product.gems }
        if let outfit = product.outfit { wear(.outfit, outfit) }
        if let blade = product.blade { wear(.blade, blade) }
    }

    /// The App Store's own list. After a refund, an item that is no longer owned comes off.
    mutating func setOwned(_ products: Set<String>) {
        owned = products
        if !has(.outfit, outfit) { outfit = Outfit.all[0].id }
        if !has(.blade, blade) { blade = Blade.all[0].id }
    }
}

#if DEBUG
extension Wallet {
    /// For screenshots: `-wear white,azure` and some gems.
    static var forPictures: Wallet? {
        guard let names = UserDefaults.standard.string(forKey: "wear")?.split(separator: ",").map(String.init), names.count == 2 else { return nil }
        var wallet = Wallet()
        wallet.gems = 1250
        wallet.bought = ["outfit.\(names[0])", "blade.\(names[1])"]
        wallet.wear(.outfit, names[0])
        wallet.wear(.blade, names[1])
        return wallet
    }
}
#endif

/// Keeps the wallet on this device.
struct WalletStore {
    private static let key = "wallet"
    var defaults = UserDefaults.standard

    /// Data that cannot be read counts as a new wallet.
    func load() -> Wallet {
        #if DEBUG
        if let wallet = Wallet.forPictures { return wallet }
        #endif
        guard let data = defaults.data(forKey: Self.key), var wallet = try? JSONDecoder().decode(Wallet.self, from: data) else { return Wallet() }
        wallet.setOwned(wallet.owned)
        return wallet
    }

    func save(_ wallet: Wallet) {
        guard let data = try? JSONEncoder().encode(wallet) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
