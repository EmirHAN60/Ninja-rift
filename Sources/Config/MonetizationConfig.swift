import Foundation

/// Ad units and product identifiers. Do not edit them here: they all live in `Config/Info.plist`.
struct MonetizationConfig {
    /// Without unit IDs, debug builds show pretend ads and release builds show none.
    let interstitialUnitID: String
    let rewardedUnitID: String
    /// The first part of every product ID in App Store Connect, such as `com.example.ninjarift.`
    let productPrefix: String

    static let current = MonetizationConfig(info: Bundle.main.infoDictionary ?? [:])

    init(info: [String: Any]) {
        let section = info["NinjaRiftMonetization"] as? [String: Any] ?? [:]
        interstitialUnitID = section["InterstitialAdUnitID"] as? String ?? ""
        rewardedUnitID = section["RewardedAdUnitID"] as? String ?? ""
        productPrefix = section["ProductPrefix"] as? String ?? ""
    }

    var hasAdUnits: Bool { !interstitialUnitID.isEmpty || !rewardedUnitID.isEmpty }
}
