import Foundation

/// The best result of one stage. Score, time and stars are kept each on its own.
struct StageBest: Codable, Equatable {
    var score: Int
    var time: Double
    var stars: Int
}

/// The best of Endless mode, each on its own.
struct RiftBest: Codable, Equatable {
    /// In metres.
    var distance, kills, score: Int
}

/// The best results by stage number. A stage opens once the one before it is done, or once it was won in practice.
struct Progress: Codable, Equatable {
    private(set) var best: [Int: StageBest] = [:]
    private(set) var rift: RiftBest?

    func isOpen(_ stage: Int) -> Bool { stage == 1 || best[stage - 1] != nil || best[stage] != nil }

    /// Returns whether the score is a new best.
    mutating func record(stage: Int, _ result: StageBest) -> Bool {
        guard let old = best[stage] else {
            best[stage] = result
            return true
        }
        best[stage] = StageBest(
            score: max(old.score, result.score), time: min(old.time, result.time), stars: max(old.stars, result.stars)
        )
        return result.score > old.score
    }

    mutating func record(_ result: RiftBest) -> Bool {
        let old = rift ?? RiftBest(distance: 0, kills: 0, score: -1)
        rift = RiftBest(
            distance: max(old.distance, result.distance), kills: max(old.kills, result.kills), score: max(old.score, result.score)
        )
        return result.score > old.score
    }
}

/// Keeps the progress on this device.
struct ProgressStore {
    private static let key = "progress", soundKey = "isSoundOn"
    var defaults = UserDefaults.standard

    /// Data that cannot be read counts as a new game.
    func load() -> Progress {
        defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Progress.self, from: $0) } ?? Progress()
    }

    var isSoundOn: Bool { defaults.object(forKey: Self.soundKey) as? Bool ?? true }
    func saveSound(_ isOn: Bool) { defaults.set(isOn, forKey: Self.soundKey) }

    func save(_ progress: Progress) {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
