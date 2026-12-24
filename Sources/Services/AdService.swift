import UIKit

/// Where ads come from: Google, pretend ads for tests, or nowhere.
/// Every `completion` runs exactly once, whatever goes wrong.
@MainActor
protocol AdProvider: AnyObject {
    var isVideoReady: Bool { get }
    var isBreakReady: Bool { get }
    /// True where players must be able to change their privacy choice later.
    var needsPrivacyEntry: Bool { get }
    /// Call only while the game waits in a menu.
    func askForConsent(from presenter: UIViewController)
    func start()
    /// `completion` gets true only when the player watched long enough.
    func showVideo(from presenter: UIViewController, completion: @escaping (Bool) -> Void)
    func showBreak(from presenter: UIViewController, completion: @escaping () -> Void)
    func showPrivacyOptions(from presenter: UIViewController)
}

/// All ads of the game. Without a connection, or without unit IDs in a release build, everything here steps aside.
@MainActor
final class AdService {
    /// After Remove Ads. Videos that the player chooses stay available.
    var hasNoAds: () -> Bool = { false }
    /// Runs before an ad covers the game and after it is gone.
    var onCover: (Bool) -> Void = { _ in }
    /// Where ads appear. Tests replace it.
    var presenter: @MainActor () -> UIViewController? = { AdService.topController() }
    var now: () -> Double = { ProcessInfo.processInfo.systemUptime }

    private let provider: AdProvider?
    private var pace: AdPace
    /// What is waiting for an ad to close.
    private var waiting: ((Bool) -> Void)?

    init(provider: AdProvider?) {
        self.provider = provider
        pace = AdPace(now: ProcessInfo.processInfo.systemUptime)
    }

    /// Google where unit IDs are set, pretend ads in debug builds, otherwise none.
    static func standard(_ config: MonetizationConfig = .current) -> AdService {
        #if DEBUG
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "offline") { return AdService(provider: nil) }
        // `-googleAds YES` tries Google's public test ads. They earn nothing.
        if defaults.bool(forKey: "googleAds") {
            return AdService(provider: GoogleAds(
                interstitial: "ca-app-pub-3940256099942544/4411468910", rewarded: "ca-app-pub-3940256099942544/1712485313"
            ))
        }
        if !config.hasAdUnits { return AdService(provider: PretendAds()) }
        #endif
        guard config.hasAdUnits else { return AdService(provider: nil) }
        return AdService(provider: GoogleAds(interstitial: config.interstitialUnitID, rewarded: config.rewardedUnitID))
    }

    func start() { provider?.start() }

    /// In the main menu, where nothing is interrupted.
    func menuAppeared() {
        if let presenter = presenter() { provider?.askForConsent(from: presenter) }
    }

    var needsPrivacyEntry: Bool { provider?.needsPrivacyEntry ?? false }
    func showPrivacyOptions() {
        if let presenter = presenter() { provider?.showPrivacyOptions(from: presenter) }
    }

    // MARK: Videos the player chooses

    var isVideoReady: Bool { waiting == nil && provider?.isVideoReady ?? false }

    func showVideo(_ completion: @escaping (Bool) -> Void) {
        guard isVideoReady, let provider, let presenter = presenter() else { return completion(false) }
        cover(completion)
        provider.showVideo(from: presenter) { [weak self] in self?.uncover($0) }
    }

    // MARK: Ads between stages

    func stageCleared() { pace.stageCleared() }

    var isBreakDue: Bool { !hasNoAds() && pace.isDue(at: now()) && provider?.isBreakReady ?? false }

    /// On the way from a result to the next stage or the menu, and nowhere else. `then` always runs.
    func between(_ then: @escaping () -> Void) {
        // An ad that never answered does not hold the game: the next press goes on without it.
        if waiting != nil { onCover(false) }
        waiting = nil
        guard isBreakDue, let provider, let presenter = presenter() else { return then() }
        cover { _ in then() }
        provider.showBreak(from: presenter) { [weak self] in self?.uncover(true) }
    }

    private func cover(_ completion: @escaping (Bool) -> Void) {
        waiting = completion
        onCover(true)
    }

    private func uncover(_ isEarned: Bool) {
        pace.adShown(at: now())
        onCover(false)
        let completion = waiting
        waiting = nil
        completion?(isEarned)
    }

    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.flatMap(\.windows).first
        guard let root = window?.rootViewController, root.presentedViewController == nil else { return nil }
        return root
    }
}
