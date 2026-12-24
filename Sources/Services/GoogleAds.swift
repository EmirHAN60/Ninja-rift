import GoogleMobileAds
import OSLog
import UIKit

/// AdMob: one interstitial and one rewarded video, always loaded ahead. A failure ends in "no ad", never in a blocked game.
@MainActor
final class GoogleAds: NSObject, AdProvider {
    private let consent = AdConsent()
    private let breaks: AdSlot<InterstitialAd>?
    private let videos: AdSlot<RewardedAd>?
    private var completion: ((Bool) -> Void)?
    private var isEarned = false
    private let log = Logger(subsystem: "NinjaRift", category: "ads")

    init(interstitial: String, rewarded: String) {
        breaks = interstitial.isEmpty ? nil : AdSlot(name: "Interstitial") {
            try await InterstitialAd.load(with: interstitial, request: Request())
        }
        videos = rewarded.isEmpty ? nil : AdSlot(name: "Rewarded video") {
            try await RewardedAd.load(with: rewarded, request: Request())
        }
    }

    func start() {
        consent.start { [breaks, videos] in
            breaks?.start()
            videos?.start()
        }
    }

    var isVideoReady: Bool { completion == nil && videos?.ad != nil }
    var isBreakReady: Bool { completion == nil && breaks?.ad != nil }

    func showVideo(from presenter: UIViewController, completion: @escaping (Bool) -> Void) {
        guard let ad = videos?.ad else { return completion(false) }
        self.completion = completion
        isEarned = false
        ad.fullScreenContentDelegate = self
        ad.present(from: presenter) { [weak self] in self?.isEarned = true }
    }

    func showBreak(from presenter: UIViewController, completion: @escaping () -> Void) {
        guard let ad = breaks?.ad else { return completion() }
        self.completion = { _ in completion() }
        ad.fullScreenContentDelegate = self
        ad.present(from: presenter)
    }

    var needsPrivacyEntry: Bool { consent.needsPrivacyEntry }
    func askForConsent(from presenter: UIViewController) { consent.ask(from: presenter) }
    func showPrivacyOptions(from presenter: UIViewController) { consent.showPrivacyOptions(from: presenter) }

    private func finish(_ ad: FullScreenPresentingAd) {
        if ad is RewardedAd { videos?.reload() } else { breaks?.reload() }
        let finished = completion
        completion = nil
        finished?(isEarned)
        isEarned = false
    }
}

extension GoogleAds: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { finish(ad) }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        log.error("An ad did not show: \(error.localizedDescription)")
        finish(ad)
    }
}
