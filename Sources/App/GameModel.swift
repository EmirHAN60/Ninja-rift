import SwiftUI

/// Connects the menus with the running level: which level is open, what lies over it, and what has been reached so far.
@MainActor
final class GameModel: ObservableObject {
    enum Screen {
        case menu, pause, result
    }

    /// What the gate shows after a level.
    struct Result {
        let stage: LevelLayout.Stage?
        let cuts, enemies: Int
        let time: Double
        let points, timeBonus, unhurtBonus, fallCost, score, stars: Int
        let isNewBest: Bool
    }

    /// Nothing while the level is being played.
    @Published private(set) var screen: Screen? = .menu
    @Published private(set) var progress: Progress
    @Published private(set) var result: Result?
    private(set) var level: LevelLayout
    /// The view that shows the level.
    weak var view: GameSKView?

    private let store: ProgressStore

    init(store: ProgressStore = ProgressStore()) {
        self.store = store
        let progress = store.load()
        self.progress = progress
        level = Self.currentStage(progress)
    }

    /// The first stage that is not done yet.
    private static func currentStage(_ progress: Progress) -> LevelLayout {
        LevelLayout.stages.first { $0.stage.map { progress.best[$0.number] == nil } ?? false } ?? .oniStage
    }

    var currentStage: LevelLayout { Self.currentStage(progress) }

    var nextStage: LevelLayout? {
        guard let number = level.stage?.number, number < LevelLayout.stages.count else { return nil }
        return LevelLayout.stages[number]
    }

    // MARK: What the buttons do

    func open(_ level: LevelLayout) {
        self.level = level
        screen = nil
        view?.present(level)
        view?.levelScene?.startRun()
    }

    func restart() {
        screen = nil
        view?.levelScene?.startRun()
    }

    func pause() {
        guard screen == nil, let scene = view?.levelScene, scene.isPlaying else { return }
        scene.isHeld = true
        screen = .pause
    }

    func resume() {
        guard screen == .pause else { return }
        screen = nil
        view?.levelScene?.isHeld = false
    }

    func showMenu() {
        view?.levelScene?.stopRun()
        screen = .menu
    }

    /// What Return and Space do in a menu: the same as its red button.
    func pressMain() {
        switch screen {
        case .menu: open(currentStage)
        case .pause: resume()
        case .result:
            if let nextStage { open(nextStage) } else { restart() }
        case nil: break
        }
    }

    // MARK: At the gate

    func finish(_ player: PlayerController) {
        guard screen == nil else { return }
        let time = player.time - player.clearedTime
        var isNewBest = false
        if let stage = level.stage {
            isNewBest = progress.record(
                stage: stage.number, StageBest(score: player.score, time: time, stars: player.stars)
            )
            store.save(progress)
        }
        result = Result(
            stage: level.stage, cuts: player.cuts, enemies: player.cuts + player.skipped, time: time,
            points: player.points, timeBonus: player.timeBonus, unhurtBonus: player.unhurtBonus,
            fallCost: player.fallCost, score: player.score, stars: player.stars, isNewBest: isNewBest
        )
        screen = .result
    }
}
