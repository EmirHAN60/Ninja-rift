import Foundation
import OSLog

/// Keeps one ad of any kind loaded and fresh. Failures are retried with growing pauses.
@MainActor
final class AdSlot<Ad> {
    private let name: String
    private let fetch: @MainActor () async throws -> Ad
    private var loaded: (ad: Ad, date: Date)?
    private var isAllowed = false
    private var isLoading = false
    private var failures = 0
    private let log = Logger(subsystem: "NinjaRift", category: "ads")
    /// Google discards ads that waited longer than an hour.
    private let shelfLife: TimeInterval = 55 * 60

    init(name: String, fetch: @escaping @MainActor () async throws -> Ad) {
        self.name = name
        self.fetch = fetch
    }

    /// Call once consent allows ads. Nothing loads before that.
    func start() {
        isAllowed = true
        load()
    }

    /// The loaded ad, or nil. An expired one is replaced in the background.
    var ad: Ad? {
        if let loaded, Date().timeIntervalSince(loaded.date) >= shelfLife {
            self.loaded = nil
            load()
        }
        return loaded?.ad
    }

    /// Call after the ad was shown: every ad works only once.
    func reload() {
        loaded = nil
        load()
    }

    private func load() {
        guard isAllowed, loaded == nil, !isLoading else { return }
        isLoading = true
        Task {
            do {
                let ad = try await fetch()
                loaded = (ad, Date())
                failures = 0
                log.info("\(self.name, privacy: .public) ready")
            } catch {
                failures += 1
                log.error("\(self.name, privacy: .public) did not load: \(error.localizedDescription)")
            }
            isLoading = false
            if loaded == nil { retryLater() }
        }
    }

    /// Waits 30 s, then 60 s, and so on up to about 8 minutes, so an offline phone is not kept busy.
    private func retryLater() {
        let delay = 30 * pow(2, Double(min(failures - 1, 4)))
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            self?.load()
        }
    }
}
