import GoogleMobileAds
import OSLog
import UIKit
import UserMessagingPlatform

/// Privacy consent for all ads. Starts the ads SDK once consent allows it.
@MainActor
final class AdConsent {
    /// Runs when a consent question is ready to be shown.
    var onQuestionReady: (() -> Void)?

    private var form: ConsentForm?
    private var whenAllowed: (() -> Void)?
    private var isSDKStarted = false
    private let log = Logger(subsystem: "NinjaRift", category: "ads")

    /// Checks consent and calls `whenAllowed` when ads may load, now or later. It can run more than once.
    /// Never shows anything.
    func start(whenAllowed: @escaping () -> Void) {
        self.whenAllowed = whenAllowed
        ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { [weak self] error in
            let reason = error?.localizedDescription
            Task { @MainActor in await self?.infoArrived(failure: reason) }
        }
        // Consent from an earlier launch is available right away.
        continueIfAllowed()
    }

    /// True where the law requires an answer and the question has loaded.
    var hasQuestion: Bool {
        form != nil && ConsentInformation.shared.consentStatus == .required
    }

    /// Call only while the game is waiting for the player.
    func ask(from presenter: UIViewController) {
        guard hasQuestion, let form else { return }
        self.form = nil
        Task {
            do {
                try await form.present(from: presenter)
            } catch {
                log.error("Consent form failed: \(error.localizedDescription)")
            }
            continueIfAllowed()
        }
    }

    /// True where players must be able to change their privacy choice later.
    var needsPrivacyEntry: Bool {
        whenAllowed != nil && ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    func showPrivacyOptions(from presenter: UIViewController) {
        Task {
            do {
                try await ConsentForm.presentPrivacyOptionsForm(from: presenter)
            } catch {
                log.error("Privacy options failed: \(error.localizedDescription)")
            }
        }
    }

    private func infoArrived(failure: String?) async {
        if let failure { log.error("Consent info did not load: \(failure)") }
        continueIfAllowed()
        guard ConsentInformation.shared.consentStatus == .required else { return }
        do {
            form = try await ConsentForm.load()
            onQuestionReady?()
        } catch {
            log.error("Consent form did not load: \(error.localizedDescription)")
        }
    }

    private func continueIfAllowed() {
        guard ConsentInformation.shared.canRequestAds else { return }
        if !isSDKStarted {
            isSDKStarted = true
            MobileAds.shared.start(completionHandler: nil)
        }
        whenAllowed?()
    }
}
